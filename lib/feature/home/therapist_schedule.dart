import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:serenityspace/feature/chat/chat_service.dart';

// --- Constants ---
const Color seedPurple = Color(0xFF673AB7); // Primary Theme Color
const Color accentRed = Color(0xFF9C27B0); // Deep Magenta/Purple for Cancellation
const Color postponedOrange = Color(0xFFFFB300); // Dark Amber for Postpone
const Color lightAmber = Color(0xFFF3E5F5); // Light Purple for Postponed Card BG
const Color lightRed = Color(0xFFEDE7F6); // Very Light Lavender for Cancelled Card BG
const Color earningsGreen = Color(0xFF2E7D32); // Green for Money
const Color lightGreen = Color(0xFFE8F5E9); // Light Green BG

class TherapistScheduleScreen extends StatefulWidget {
  const TherapistScheduleScreen({super.key});

  @override
  State<TherapistScheduleScreen> createState() => _TherapistScheduleScreenState();
}

class _TherapistScheduleScreenState extends State<TherapistScheduleScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ChatService _chatService = ChatService(); 

  // --- Data Fetching ---
  
  // Fetches ALL appointments to split them locally into Upcoming vs History
  Stream<QuerySnapshot> _getAllAppointments() {
    final therapistId = _auth.currentUser?.uid;
    if (therapistId == null) {
      return const Stream.empty();
    }

    // Fetch all appointments ordered by Latest first
    return _firestore
        .collection('appointments')
        .where('therapistId', isEqualTo: therapistId)
        .orderBy('appointmentDateTime', descending: true) 
        .snapshots();
  }

  // --- Action Handlers ---
  
  Future<void> _updateAppointmentStatus(
      String appointmentId, String newStatus) async {
    const allowedStatuses = ['booked', 'postponed', 'cancelled', 'completed'];

    if (!allowedStatuses.contains(newStatus)) return;

    try {
      await _firestore.collection('appointments').doc(appointmentId).update({
        'status': newStatus,
        'updateTimestamp': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Appointment $newStatus successfully.')),
      );
    } catch (e) {
      debugPrint('Error updating appointment: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to update status.')),
      );
    }
  }

  Future<void> _handlePostpone(String appointmentId, String clientId) async {
    await _showConfirmationDialog(
      title: 'Postpone Appointment',
      content:
          'Are you sure you want to mark this appointment as postponed? You will need to contact the client to reschedule.',
      confirmButtonColor: postponedOrange,
      onConfirm: () async {
        await _updateAppointmentStatus(appointmentId, 'postponed');
        await _chatService.sendSystemMessage(
          clientId, 
          "SYSTEM NOTIFICATION: Your appointment has been marked as postponed. Please check your appointments tab and contact your therapist to reschedule."
        );
      },
    );
  }

  Future<void> _handleCancel(String appointmentId, String clientId) async {
    await _showConfirmationDialog(
      title: 'Cancel Appointment',
      content:
          'Are you sure you want to cancel this appointment? The client will be notified.',
      confirmButtonColor: accentRed,
      onConfirm: () async {
        await _updateAppointmentStatus(appointmentId, 'cancelled');
        await _chatService.sendSystemMessage(
          clientId, 
          "SYSTEM NOTIFICATION: Your appointment has been CANCELLED. We apologize for any inconvenience."
        );
      },
    );
  }

  Future<void> _handleSendLink(
      String appointmentId, String currentLink, String clientId) async {
    final linkController = TextEditingController(text: currentLink);
    final colorScheme = Theme.of(context).colorScheme;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Share Meeting Link'),
          content: TextField(
            controller: linkController,
            decoration: const InputDecoration(
              hintText: 'Enter Google Meet or video link',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.url,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: colorScheme.primary),
              onPressed: () async {
                final link = linkController.text.trim();
                if (link.isEmpty) return;

                try {
                  await _firestore
                      .collection('appointments')
                      .doc(appointmentId)
                      .update({'meetingLink': link});
                  
                  await _chatService.sendMessage(
                    clientId, 
                    "Your video session link is now available: $link",
                    linkType: 'meet'
                  );

                  if (!mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Meeting link shared successfully.')),
                  );
                } catch (e) {
                  debugPrint('Error sharing link: $e');
                }
              },
              child: const Text('SHARE', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showConfirmationDialog({
    required String title,
    required String content,
    required VoidCallback onConfirm,
    required Color confirmButtonColor,
  }) async {
    final colorScheme = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title, style: TextStyle(color: confirmButtonColor)),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('NO', style: TextStyle(color: colorScheme.primary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: confirmButtonColor),
              onPressed: () {
                Navigator.of(context).pop();
                onConfirm();
              },
              child: const Text('YES', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  // --- UI Helpers ---

  Color _cardColorByStatus(String status) {
    switch (status.toLowerCase()) {
      case 'postponed': return lightAmber;
      case 'cancelled': return lightRed;
      case 'completed': return lightGreen;
      default: return Colors.white;
    }
  }

  Widget _buildStatusChip(String status) {
    String label;
    Color color;
    Color textColor = Colors.white;
    final colorScheme = Theme.of(context).colorScheme;

    switch (status.toLowerCase()) {
      case 'booked': 
        label = 'Booked';
        color = colorScheme.primary; 
        break;
      case 'postponed':
        label = 'Postponed';
        color = postponedOrange;
        break;
      case 'cancelled':
        label = 'Cancelled';
        color = accentRed; 
        break;
      case 'completed':
        label = 'Completed';
        color = earningsGreen;
        break;
      default:
        label = status.toUpperCase();
        color = Colors.grey;
    }

    return Chip(
      label: Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 12)),
      backgroundColor: color,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
    );
  }

  Widget _detailRow(IconData icon, String label, String value, {Color? color, bool isBold = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color ?? colorScheme.primary.withOpacity(0.8)),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14, 
                color: color ?? Colors.black87, 
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return ActionChip(
      avatar: Icon(icon, color: Colors.white, size: 18),
      label: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
      backgroundColor: color,
      onPressed: onPressed,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
    );
  }

  // --- Card Builders ---

  Widget _buildAppointmentTile(DocumentSnapshot doc, {required bool isHistory}) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    final appointmentId = doc.id;
    final colorScheme = Theme.of(context).colorScheme;

    final status = (data['status'] as String? ?? 'booked').toLowerCase();
    final timestamp = data['appointmentDateTime'] as Timestamp?;
    final clientId = data['userId'] as String? ?? 'Unknown'; 
    
    final date = timestamp != null
        ? DateFormat('EEE, MMM d, yyyy').format(timestamp.toDate())
        : 'N/A';
    final time = timestamp != null
        ? DateFormat('h:mm a').format(timestamp.toDate())
        : 'N/A';
    final sessionType = data['sessionType'] as String? ?? 'Individual';
    final clientName = data['userName'] as String? ?? 'Client ID: $clientId';
    final meetingLink = data['meetingLink'] as String? ?? '';
    
    // --- PRICE FIX: Handle 'totalPrice' correctly ---
    // Checks totalPrice (your DB field), then price, then amount
    final rawPrice = data['totalPrice'] ?? data['price'] ?? data['amount'] ?? 0;
    double price = 0.0;
    if (rawPrice is num) {
      price = rawPrice.toDouble();
    } else if (rawPrice is String) {
      price = double.tryParse(rawPrice.replaceAll(RegExp(r'[^\d.]'), '')) ?? 0.0;
    }
    final formattedPrice = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(price);

    return Card(
      color: _cardColorByStatus(status),
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    clientName,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: colorScheme.primary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _buildStatusChip(status),
              ],
            ),
            const Divider(height: 16),
            _detailRow(Icons.event, 'Date:', date),
            _detailRow(Icons.access_time, 'Time:', time),
            _detailRow(Icons.group, 'Session Type:', sessionType),

            // --- Earnings Display (Only in History + Completed) ---
            if (isHistory && status == 'completed') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: earningsGreen.withOpacity(0.3))
                ),
                child: _detailRow(
                  Icons.attach_money, 
                  'Earnings:', 
                  formattedPrice, // Uses ₹ symbol
                  color: earningsGreen,
                  isBold: true
                ),
              ),
            ],

            // --- Actions (Only for Active Upcoming items) ---
            // We hide actions for history items OR if it's cancelled/completed
            if (!isHistory && status != 'cancelled' && status != 'completed') ...[
              const SizedBox(height: 15),
              Wrap(
                spacing: 8.0, 
                runSpacing: 8.0, 
                alignment: WrapAlignment.center, 
                children: [
                  _buildActionChip(
                    icon: Icons.videocam,
                    label: meetingLink.isNotEmpty ? 'Update Link' : 'Send Link',
                    color: seedPurple, 
                    onPressed: () => _handleSendLink(appointmentId, meetingLink, clientId),
                  ),
                  _buildActionChip(
                    icon: Icons.date_range,
                    label: 'Postpone',
                    color: postponedOrange,
                    onPressed: () => _handlePostpone(appointmentId, clientId),
                  ),
                  _buildActionChip(
                    icon: Icons.cancel,
                    label: 'Cancel',
                    color: accentRed, 
                    onPressed: () => _handleCancel(appointmentId, clientId),
                  ),
                  // --- NEW: Complete Button ---
                  _buildActionChip(
                    icon: Icons.check_circle,
                    label: 'Complete',
                    color: earningsGreen, 
                    onPressed: () => _updateAppointmentStatus(appointmentId, 'completed'),
                  ),
                ],
              )
            ]
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_auth.currentUser == null) {
      return const Scaffold(body: Center(child: Text('Please log in.')));
    }

    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Column(
          children: [
            // Tab Bar Container
            Container(
              color: Colors.white,
              child: TabBar(
                labelColor: colorScheme.primary,
                unselectedLabelColor: Colors.grey,
                indicatorColor: colorScheme.primary,
                tabs: const [
                  Tab(text: 'Upcoming'),
                  Tab(text: 'History'),
                ],
              ),
            ),
            // Tab View
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _getAllAppointments(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(child: CircularProgressIndicator(color: colorScheme.primary));
                  }
                  
                  final allDocs = snapshot.data?.docs ?? [];
                  final now = DateTime.now();

                  // --- FILTER LOGIC FIX ---
                  
                  // Upcoming: Future dates (Even if Cancelled/Postponed) AND Not Completed
                  final upcoming = allDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final ts = data['appointmentDateTime'] as Timestamp?;
                    final status = (data['status'] as String? ?? '').toLowerCase();
                    
                    if (ts == null) return false;
                    
                    // SHOW: If time is in future (allowing 30 min buffer) AND not 'completed'
                    // This ensures 'cancelled' future items are VISIBLE in Upcoming tab.
                    return ts.toDate().isAfter(now.subtract(const Duration(minutes: 30))) 
                           && status != 'completed'; 
                  }).toList().reversed.toList(); 

                  // History: Past dates OR Completed items
                  final history = allDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final ts = data['appointmentDateTime'] as Timestamp?;
                    final status = (data['status'] as String? ?? '').toLowerCase();

                    if (ts == null) return false;
                    
                    return ts.toDate().isBefore(now.subtract(const Duration(minutes: 30))) 
                           || status == 'completed';
                  }).toList();

                  return TabBarView(
                    children: [
                      // Tab 1: Upcoming
                      upcoming.isEmpty 
                        ? _buildEmptyState('No upcoming appointments.') 
                        : ListView.builder(
                            padding: const EdgeInsets.only(top: 8, bottom: 80),
                            itemCount: upcoming.length,
                            itemBuilder: (ctx, i) => _buildAppointmentTile(upcoming[i], isHistory: false),
                          ),

                      // Tab 2: History
                      history.isEmpty 
                        ? _buildEmptyState('No past session history.') 
                        : ListView.builder(
                            padding: const EdgeInsets.only(top: 8, bottom: 80),
                            itemCount: history.length,
                            itemBuilder: (ctx, i) => _buildAppointmentTile(history[i], isHistory: true),
                          ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.event_note, size: 60, color: Colors.grey),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, color: Colors.grey)),
        ],
      ),
    );
  }
}