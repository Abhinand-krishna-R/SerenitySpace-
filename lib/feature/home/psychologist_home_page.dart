import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:serenityspace/feature/auth/auth_service.dart'; 

// Pages
import 'package:serenityspace/feature/chat/therapist_chat_list_page.dart';
import 'package:serenityspace/feature/home/therapist_profile_page_th.dart';
import 'package:serenityspace/feature/home/therapist_schedule.dart';

// Colors
const Color primaryPurple = Color(0xFF673AB7);
const Color lightBackground = Color(0xFFF5F5F7);
const Color cardBackground = Color(0xFFF0E5F7);

class TherapistDashboard extends StatefulWidget {
  final Function(int) onTabChange;

  const TherapistDashboard({super.key, required this.onTabChange});

  @override
  State<TherapistDashboard> createState() => _TherapistDashboardState();
}

class _TherapistDashboardState extends State<TherapistDashboard> {
  String _therapistName = 'Therapist';
  Map<String, dynamic>? _nextAppointment;
  int _activeClients = 0;
  double _totalEarnings = 0.0;
  double _defaultRate = 0.0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchDashboardData();
  }

  Future<void> _fetchDashboardData() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    String fetchedName = 'Therapist';
    Map<String, dynamic>? fetchedAppointment;
    int fetchedClientCount = 0;
    double fetchedEarnings = 0.0;
    double fetchedDefaultRate = 0.0;

    final now = DateTime.now();

    try {
      // 1. Fetch Profile
      final doc = await FirebaseFirestore.instance.collection('therapists').doc(userId).get();
      if (doc.exists) {
        final data = doc.data();
        fetchedName = data?['fullName']?.toString() ?? data?['name']?.toString() ?? 'Therapist';
        final rawRate = data?['hourlyRate'] ?? data?['sessionPrice'] ?? data?['price'] ?? 0;
        fetchedDefaultRate = _parsePrice(rawRate);
      }

      // 2. Fetch ALL Appointments
      final querySnapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('therapistId', isEqualTo: userId)
          .get();

      final allDocs = querySnapshot.docs;

      // --- PROCESS DATA LOCALLY ---
      
      // A. Find Next Active Appointment
      final futureAppointments = allDocs.where((doc) {
        final data = doc.data();
        final ts = data['appointmentDateTime'] as Timestamp?;
        final status = (data['status'] ?? '').toString().toLowerCase();
        
        if (ts == null) return false;
        // Must be in future AND active (Booked/Scheduled)
        return ts.toDate().isAfter(now) && 
               (status == 'booked' || status == 'scheduled');
      }).toList();

      // Sort by nearest date
      futureAppointments.sort((a, b) {
        final tA = (a['appointmentDateTime'] as Timestamp).toDate();
        final tB = (b['appointmentDateTime'] as Timestamp).toDate();
        return tA.compareTo(tB);
      });

      if (futureAppointments.isNotEmpty) {
        fetchedAppointment = futureAppointments.first.data();
      }

      // B. Count Clients
      final uniqueClientIds = allDocs.map((doc) => doc['userId']).whereType<String>().toSet();
      fetchedClientCount = uniqueClientIds.length;

      // C. Calculate Earnings (UPDATED LOGIC)
      // Logic: Paid if NOT Cancelled AND NOT Postponed
      for (var doc in allDocs) {
        final data = doc.data();
        final status = (data['status'] ?? '').toString().toLowerCase();
        
        if (status != 'cancelled' && status != 'postponed') {
          final rawPrice = data['totalPrice'] ?? data['price'] ?? data['amount'] ?? 0;
          final fullPrice = _parsePrice(rawPrice);
          
          // Therapist gets 70%
          fetchedEarnings += (fullPrice * 0.70);
        }
      }

    } catch (e) {
      debugPrint('Dashboard Data Error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _therapistName = fetchedName;
          _nextAppointment = fetchedAppointment;
          _activeClients = fetchedClientCount;
          _totalEarnings = fetchedEarnings;
          _defaultRate = fetchedDefaultRate;
          _isLoading = false;
        });
      }
    }
  }

  double _parsePrice(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) {
      String cleaned = value.replaceAll(RegExp(r'[^\d.]'), '');
      return double.tryParse(cleaned) ?? 0.0;
    }
    return 0.0;
  }

  // --- FIXED WIDGET ---
  Widget _buildInfoCard(String title, Widget content, IconData icon) {
    return Card(
      color: cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: primaryPurple),
              const SizedBox(width: 8),
              // FIX: Expanded ensures title doesn't overflow horizontally
              Expanded(
                child: Text(
                  title, 
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryPurple),
                  maxLines: 1, 
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ]),
            const Divider(color: primaryPurple, height: 20, thickness: 1),
            // FIX: FittedBox ensures the number/content scales down if it's too big
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: content,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, String title, IconData icon, VoidCallback onTap) {
    return Card(
      color: primaryPurple,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.white)),
              const Spacer(),
              const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNextAppointmentContent() {
    if (_nextAppointment == null) {
      return const Text('No upcoming appointments booked.', style: TextStyle(fontSize: 16, color: Colors.black54));
    }

    final Timestamp? timestamp = _nextAppointment!['appointmentDateTime'] as Timestamp?;
    if (timestamp == null) return const Text('Time data missing.', style: TextStyle(fontSize: 16, color: Colors.red));

    final dateTime = timestamp.toDate();
    final date = DateFormat('EEE, MMM d').format(dateTime);
    final time = DateFormat('h:mm a').format(dateTime);
    final clientName = _nextAppointment!['userName'] as String? ?? 'Unknown Client';
    final sessionType = _nextAppointment!['sessionType'] as String? ?? 'Session';
    
    final rawPrice = _nextAppointment!['totalPrice'] ?? _nextAppointment!['price'] ?? 0;
    double price = _parsePrice(rawPrice);
    if (price == 0) price = _defaultRate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Client: $clientName', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Row(children: [
          Icon(Icons.calendar_today, size: 14, color: Colors.grey[700]),
          const SizedBox(width: 4),
          Text('$date at $time', style: const TextStyle(fontSize: 15)),
        ]),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
           Text('Service: $sessionType', style: const TextStyle(fontSize: 15)),
           Container(
             padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
             decoration: BoxDecoration(color: primaryPurple.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
             child: Text('₹${price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, color: primaryPurple)),
           )
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator(color: primaryPurple))
        : SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome back, $_therapistName', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 20),
                _buildInfoCard('Next Appointment', _buildNextAppointmentContent(), Icons.schedule),
                const SizedBox(height: 15),
                Row(children: [
                  Expanded(
                    child: _buildInfoCard(
                      'Earnings (70%)',
                      Text('₹${_totalEarnings.toStringAsFixed(0)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green)),
                      Icons.attach_money,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildInfoCard(
                      'Clients',
                      Text('$_activeClients Active', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                      Icons.people_alt,
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                _buildActionCard(context, 'View All Sessions', Icons.calendar_month, () => widget.onTabChange(1)),
                const SizedBox(height: 10),
                _buildActionCard(context, 'Check Client Messages', Icons.chat_bubble_outline, () => widget.onTabChange(2)),
              ],
            ),
          );
  }
}

class PsychologistHomePage extends StatefulWidget {
  const PsychologistHomePage({super.key});

  @override
  State<PsychologistHomePage> createState() => _PsychologistHomePageState();
}

class _PsychologistHomePageState extends State<PsychologistHomePage> {
  int _selectedIndex = 0;
  final AuthService _authService = AuthService();

  List<Widget> _buildScreens() {
    return [
      TherapistDashboard(onTabChange: _onItemTapped),
      const TherapistScheduleScreen(),
      const TherapistChatListPage(),
      const TherapistProfilePage(),
    ];
  }

  final List<String> _pageTitles = ['Therapist Dashboard', 'Sessions Schedule', 'Client Messages', 'My Profile'];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }
  
  Future<void> _signOut() async {
    try {
      await _authService.signOut();
      if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to log out.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentScreen = _buildScreens()[_selectedIndex];
    return Scaffold(
      appBar: AppBar(
        title: Text(_pageTitles[_selectedIndex], style: const TextStyle(color: primaryPurple, fontWeight: FontWeight.bold)),
        backgroundColor: lightBackground,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [IconButton(icon: const Icon(Icons.logout, color: primaryPurple), onPressed: _signOut)],
      ),
      body: currentScreen, 
      bottomNavigationBar: BottomNavigationBar(
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_today), label: 'Sessions'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'Clients'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: primaryPurple,
        unselectedItemColor: Colors.grey,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
      ),
    );
  }
}