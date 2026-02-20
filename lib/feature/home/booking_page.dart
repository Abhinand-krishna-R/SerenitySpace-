// lib/feature/home/booking_page.dart

import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/user_profile_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serenityspace/feature/chat/chat_service.dart'; // REQUIRED IMPORT

class BookingPage extends StatefulWidget {
  final String therapistId;
  final String? selectedService;
  final String? selectedPackage;

  const BookingPage({
    super.key,
    required this.therapistId,
    this.selectedService,
    this.selectedPackage,
  });

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  // --- Services ---
  final UserProfileService _userProfileService = UserProfileService();
  final ChatService _chatService = ChatService(); // Initialize ChatService

  // --- State Variables ---
  DateTime _selectedDate = DateTime.now();
  String? _selectedTimeSlot;
  DocumentSnapshot? _userProfile;
  DocumentSnapshot? _therapistProfile;
  bool _isLoading = true;
  
  // Key: Time Slot String (e.g., '10:00 AM'), Value: true (booked)
  Map<String, bool> _bookedSlots = {};

  late String _selectedService;
  String? _selectedPackage;
  int _totalPrice = 0;
  int _taxAmount = 0; 

  final List<String> _timeSlots = [
    '9:00 AM', '10:00 AM', '11:00 AM', '1:00 PM',
    '2:00 PM', '3:00 PM', '4:00 PM', '5:00 PM',
  ];

  String? _selectedPaymentMethod;

  @override
  void initState() {
    super.initState();
    _selectedService = widget.selectedService ?? 'Individual';
    _selectedPackage = widget.selectedPackage;
    _calculatePrice();
    _fetchPageData();
    _fetchBookedSlotsForDate(_selectedDate);
  }

  // --- NEW LOGIC: Ensure Chat Room Exists & Pop to Top (No Message) ---
  Future<void> _ensureChatRoomAndMessage(String therapistId, String therapistName) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      // 1. Initialize the room structure (if it's brand new)
      await _chatService.ensureChatRoomExists(
        therapistId: therapistId,
        clientId: currentUser.uid,
      );

      // 2. "Wake up" the chat room
      // We update the timestamp so it jumps to the top of the list, 
      // but we do NOT add a message to the 'messages' subcollection.
      final chatRoomId = _chat_service_safe_getChatRoomId(currentUser.uid, therapistId);
      
      await FirebaseFirestore.instance.collection('chat_rooms').doc(chatRoomId).set({
        'lastMessageTimestamp': FieldValue.serverTimestamp(), // Moves to top of list
        'participants': FieldValue.arrayUnion([currentUser.uid, therapistId]), // Ensures visibility
        // Remove both users from 'hiddenBy' so it appears in both lists
        'hiddenBy': FieldValue.arrayRemove([currentUser.uid, therapistId]), 
        // Optional: Set a placeholder for the list view preview (won't show inside chat)
        'lastMessage': 'Session Booked', 
      }, SetOptions(merge: true));
      
      debugPrint('Chat room activated for booking.');
    } catch (e) {
      debugPrint('Warning: Failed to ensure chat room exists after booking: $e');
    }
  }
  // --- END NEW LOGIC ---

  // helper: use chat service method name safely (some users renamed variable elsewhere)
  String _chat_service_safe_getChatRoomId(String a, String b) {
    try {
      return _chat_service_getChatRoomId(a, b);
    } catch (_) {
      // fallback to using the ChatService instance (normal case)
      return _chatService.getChatRoomId(a, b);
    }
  }

  // In some of your iterations you had different method naming — keep a stable helper:
  String _chat_service_getChatRoomId(String a, String b) {
    return _chatService.getChatRoomId(a, b);
  }

  // --- NEW LOGIC: Fetch Booked Slots ---
  Future<void> _fetchBookedSlotsForDate(DateTime date) async {
    if (widget.therapistId.isEmpty || FirebaseAuth.instance.currentUser == null) return; // FIX: Ensure user is logged in
    
    // Check if the current user is anonymous (we should probably block booking for anonymous users)
    if (FirebaseAuth.instance.currentUser!.isAnonymous) return;

    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    
    try {
      // FIX: Rely on final rules allowing cross-read of appointments
      final appointmentsSnapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('therapistId', isEqualTo: widget.therapistId)
          .where('appointmentDateTime', isGreaterThanOrEqualTo: startOfDay)
          .where('appointmentDateTime', isLessThan: endOfDay)
          .get();

      final booked = <String, bool>{};
      final timeFormat = DateFormat('h:mm a');

      for (var doc in appointmentsSnapshot.docs) {
        final timestamp = doc['appointmentDateTime'] as Timestamp;
        final timeString = timeFormat.format(timestamp.toDate());
        // Only mark the slot as booked if the status is 'booked' (not cancelled, etc.)
        if (doc['status'] == 'booked') {
          booked[timeString] = true;
        }
      }

      if (mounted) {
        setState(() {
          _bookedSlots = booked;
        });
      }
    } catch (e) {
      debugPrint('Error fetching booked slots: $e');
    }
  }
  // --- END NEW LOGIC ---

  void _calculatePrice() {
    int basePrice = 0;
    
    if (_selectedPackage == null) {
      setState(() {
        _totalPrice = 0;
        _taxAmount = 0;
      });
      return;
    }

    if (_selectedService == 'Individual') {
      switch (_selectedPackage) {
        case 'single': basePrice = 1000; break;
        case '4 sessions': basePrice = 3600; break;
        case '8 sessions': basePrice = 6800; break;
        case '12 sessions': basePrice = 9600; break;
      }
    } else if (_selectedService == 'Couple') {
      switch (_selectedPackage) {
        case 'single': basePrice = 1500; break;
        case '5 sessions': basePrice = 6500; break;
        case '10 sessions': basePrice = 12000; break;
      }
    }

    // --- TAX CALCULATION LOGIC ---
    int calculatedTax = (basePrice * 0.18).floor(); 
    int finalPrice = basePrice + calculatedTax;
    // -----------------------------
    
    setState(() {
      _totalPrice = finalPrice;
      _taxAmount = calculatedTax;
    });
  }

  Future<void> _fetchPageData() async {
    try {
      final profile = await _userProfileService.getUserProfile();
      final therapist =
          await _userProfileService.getTherapistProfile(widget.therapistId);
      if (mounted) {
        setState(() {
          _userProfile = profile;
          _therapistProfile = therapist;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      debugPrint('Failed to fetch page data: $e');
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: const Color(0xFFC0A6F4),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFC0A6F4),
              onPrimary: Colors.white,
              surface: Color(0xFFF5F5F7),
              onSurface: Colors.black,
            ),
            dialogBackgroundColor: const Color(0xFFF5F5F7),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _selectedTimeSlot = null; // Reset time slot when date changes
      });
      _fetchBookedSlotsForDate(picked); // Fetch booked slots for the new date
    }
  }

  Future<void> _bookAppointment() async {
    final timeFormat = DateFormat('h:mm a');
    final currentUser = FirebaseAuth.instance.currentUser;

    if (_selectedTimeSlot == null || _selectedPaymentMethod == null || _selectedPackage == null || _totalPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all selection steps (Time, Payment, Package).')),
      );
      return;
    }

    // Check if the selected slot is already booked by ANY user (using the pre-fetched global list)
    if (_bookedSlots[_selectedTimeSlot!] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This time slot is already booked by another user. Please choose a different time.')),
        );
        return;
    }

    final time = timeFormat.parse(_selectedTimeSlot!);

    final appointmentDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      time.hour,
      time.minute,
    );
    
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: User not authenticated.')),
      );
      return;
    }

    try {
      // Security check: Ensure the current user hasn't double-booked themselves.
      final existingAppointments = await FirebaseFirestore.instance
          .collection('appointments')
          .where('therapistId', isEqualTo: widget.therapistId)
          .where('appointmentDateTime', isEqualTo: appointmentDateTime)
          .where('userId', isEqualTo: currentUser.uid) 
          .get();

      if (existingAppointments.docs.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'You already have an appointment at this exact time.')),
        );
        return;
      }

      // --- Payment Simulation (Realistic Step) ---
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Simulating payment of ₹$_totalPrice. Booking...')
        ),
      );
      
      // Write the booking. Service layer handles adding the correct 'userId'.
      await _userProfileService.bookAppointment(
        therapistId: widget.therapistId,
        appointmentDateTime: appointmentDateTime,
        serviceType: _selectedService,
        package: _selectedPackage!,
        totalPrice: _totalPrice,
        therapistName: _therapistProfile?['name'] ?? 'Therapist', // Pass name for appointment doc
        userName: _userProfile?['name'] ?? 'Client', // Pass client name
      );
      
      // --- NEW SUCCESS STEP: Create Chat Room and mark it to appear in lists ---
      await _ensureChatRoomAndMessage(
        widget.therapistId,
        _therapistProfile?['name'] ?? 'Therapist',
      );
      
      // Update local state after successful booking
      _bookedSlots[timeFormat.format(appointmentDateTime)] = true;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appointment booked and chat started successfully!')),
      );
      
      if (mounted) {
        Navigator.of(context).pop(); 
      }
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to book appointment: $e')),
      );
    }
  }

  // Helper method to build standard cards
  Widget _buildCard({required Widget child}) {
    return Card(
      color: const Color(0xFFF0E5F7),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Color(0xFF673AB7))),
      );
    }

    final therapistName = _therapistProfile?['name'] ?? 'Therapist';
    final userName = _userProfile?['name'] ?? 'User';
    final userEmail = _userProfile?['email'] ?? 'user@example.com';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: Text('Book with $therapistName'),
        backgroundColor: const Color(0xFFF5F5F7),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF673AB7)),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle('Select Service'),
              const SizedBox(height: 10),
              Row(
                children: [
                  _buildServiceButton('Individual'),
                  const SizedBox(width: 10),
                  _buildServiceButton('Couple'),
                ],
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Select Package'),
              const SizedBox(height: 10),
              _buildPackageOptions(),
              const SizedBox(height: 30),
              _buildSectionTitle('Select Date'),
              const SizedBox(height: 10),
              Card(
                color: const Color(0xFFF0E5F7),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: _buildDateTimePickerButton(
                    'Selected Date',
                    DateFormat.yMMMd().format(_selectedDate),
                    _selectDate,
                  ),
                ),
              ),
              const SizedBox(height: 30),
              _buildSectionTitle('Select Time Slot'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _timeSlots
                    .map((slot) => _buildTimeSlotButton(slot))
                    .toList(),
              ),
              const SizedBox(height: 30),
              
              // --- NEW: Total Cost Summary Section ---
              _buildSectionTitle('Appointment Cost'),
              const SizedBox(height: 10),
              _buildCostSummaryCard(),
              const SizedBox(height: 30),
              // ---------------------------------------

              _buildSectionTitle('Your Information'),
              const SizedBox(height: 10),
              Card(
                color: const Color(0xFFF0E5F7),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      _buildInfoDisplay('Name', userName),
                      const SizedBox(height: 10),
                      _buildInfoDisplay('Email', userEmail),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),
              _buildSectionTitle('Payment Method'),
              const SizedBox(height: 10),
              _buildPaymentOptions(),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _bookAppointment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF673AB7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text(
                    'Confirm Booking',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // --- MODIFIED WIDGET: Cost Summary ---
  Widget _buildCostSummaryCard() {
    final basePrice = _totalPrice - _taxAmount;
    return Card(
      color: const Color(0xFFF0E5F7), 
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Base Session Fee:', style: TextStyle(fontSize: 16)),
                Text('₹$basePrice', style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Taxes & Fees:', style: TextStyle(fontSize: 16)),
                Text('₹$_taxAmount', style: const TextStyle(fontSize: 16)),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Payable:', 
                  style: TextStyle(
                    fontSize: 18, 
                    fontWeight: FontWeight.bold, 
                    color: Colors.black), 
                ),
                Text(
                  '₹$_totalPrice',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF673AB7)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  // ----------------------------------

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: Colors.black,
      ),
    );
  }

  Widget _buildDateTimePickerButton(
      String label, String value, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFC0A6F4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoDisplay(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              color: Color(0xFF673AB7),
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.black,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeSlotButton(String slot) {
    final isSelected = _selectedTimeSlot == slot;
    // --- START: Dynamic disabling of past time slots ---
    final now = DateTime.now();
    final timeFormat = DateFormat('h:mm a');
    final time = timeFormat.parse(slot);
    final slotDateTime = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, time.hour, time.minute);

    final isDisabled = slotDateTime.isBefore(now);
    // --- END: Dynamic disabling of past time slots ---

    // --- START: Booked status check ---
    final isBookedByOthers = _bookedSlots[slot] == true;
    // --- END: Booked status check ---

    return GestureDetector(
      onTap: isDisabled || isBookedByOthers ? null : () { // Disable if passed or booked
        setState(() {
          _selectedTimeSlot = slot;
        });
        // Show message if booked by others
        if (isBookedByOthers && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This slot is already reserved. Please choose another time.')),
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected 
              ? const Color(0xFF673AB7) 
              : isDisabled || isBookedByOthers 
                ? Colors.grey.shade300 // Disabled/Booked color
                : const Color(0xFFF0E5F7),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF673AB7) : Colors.transparent,
            width: 2,
          ),
        ),
        child: Text(
          isBookedByOthers ? 'BOOKED' : slot, // Display BOOKED if reserved
          style: TextStyle(
            color: isSelected 
                ? Colors.white 
                : isDisabled || isBookedByOthers
                  ? Colors.grey // Disabled text color
                  : Colors.black,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentOptions() {
    return Card(
      color: const Color(0xFFF0E5F7),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          _buildPaymentMethodTile(
            'UPI / GPay',
            Icons.money, 
            'upi',
          ),
          const Divider(height: 1, color: Color(0xFFC0A6F4)),
          _buildPaymentMethodTile(
            'Credit / Debit Card',
            Icons.credit_card,
            'card',
          ),
          const Divider(height: 1, color: Color(0xFFC0A6F4)),
          _buildPaymentMethodTile(
            'Net Banking',
            Icons.account_balance_wallet,
            'net_banking',
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodTile(String title, IconData icon, String method) {
    final isSelected = _selectedPaymentMethod == method;
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF673AB7)),
      title: Text(title),
      trailing: Radio<String>(
        value: method,
        groupValue: _selectedPaymentMethod,
        onChanged: (String? value) {
          setState(() {
            _selectedPaymentMethod = value;
          });
        },
        activeColor: const Color(0xFF673AB7),
      ),
      onTap: () {
        setState(() {
          _selectedPaymentMethod = method;
        });
      },
    );
  }

  Widget _buildServiceButton(String service) {
    final isSelected = _selectedService == service;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedService = service;
            _selectedPackage = null;
            _calculatePrice(); // Recalculate price on service change
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color:
                isSelected ? const Color(0xFF673AB7) : const Color(0xFFF0E5F7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? const Color(0xFF673AB7) : Colors.transparent,
              width: 2,
            ),
          ),
          child: Text(
            service,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.black,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPackageOptions() {
    final packages = _selectedService == 'Individual'
        ? {
            'single': {'sessions': 'Single Session', 'price': 1000},
            '4 sessions': {
              'sessions': '4 Sessions',
              'price': 3600,
              'discount': 'Save 10%'
            },
            '8 sessions': {
              'sessions': '8 Sessions',
              'price': 6800,
              'discount': 'Save 15%'
            },
            '12 sessions': {
              'sessions': '12 Sessions',
              'price': 9600,
              'discount': 'Save 20%'
            },
          }
        : {
            'single': {'sessions': 'Single Session', 'price': 1500},
            '5 sessions': {
              'sessions': '5 Sessions',
              'price': 6500,
              'discount': 'Save 10%'
            },
            '10 sessions': {
              'sessions': '10 Sessions',
              'price': 12000,
              'discount': 'Save 15%'
            },
          };

    return Column(
      children: packages.entries.map((entry) {
        final package = entry.key;
        final details = entry.value;
        final isSelected = _selectedPackage == package;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedPackage = package;
                _calculatePrice();
              });
            },
            child: Card(
              color: isSelected
                  ? const Color(0xFFC0A6F4)
                  : const Color(0xFFF0E5F7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color:
                      isSelected ? const Color(0xFF673AB7) : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          details['sessions'].toString(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : Colors.black,
                          ),
                        ),
                        if (details['discount'] != null)
                          Text(
                            details['discount'].toString(),
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  isSelected ? Colors.white70 : Colors.black54,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '₹${details['price']}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
