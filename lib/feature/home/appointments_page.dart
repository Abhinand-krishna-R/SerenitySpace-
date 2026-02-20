import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

// --- Theme & Status Colors ---
const Color primaryPurple = Color(0xFF673AB7);
const Color lightPurple = Color(0xFFF0E5F7);
const Color pageBackground = Color(0xFFF5F5F7);

const Color statusBooked = Color(0xFF673AB7);
const Color statusCancelled = Color(0xFFD32F2F); // Red
const Color statusPostponed = Color(0xFFFFB300); // Amber/Orange
const Color statusCompleted = Color(0xFF4CAF50); // Green

class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({Key? key}) : super(key: key);

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // --- Core Firestore Stream ---
  Stream<QuerySnapshot> _getAppointmentsStream(String userId) {
    return _firestore
        .collection('appointments')
        .where('userId', isEqualTo: userId)
        .orderBy('appointmentDateTime', descending: true)
        .snapshots();
  }

  // --- Action Handlers ---

  Future<void> _handleCancelAppointment(
      String appointmentId, String therapistName) async {
    final confirmed = await _showConfirmationDialog(
      title: 'Cancel Appointment',
      content:
          'Are you sure you want to cancel your session with $therapistName? This cannot be undone.',
      confirmButtonColor: statusCancelled,
    );

    if (confirmed == true) {
      try {
        // Update status to 'cancelled'
        await _firestore.collection('appointments').doc(appointmentId).update({
          'status': 'cancelled',
          'cancellationTimestamp': FieldValue.serverTimestamp(),
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Appointment cancelled successfully.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to cancel appointment: $e')),
          );
        }
      }
    }
  }

  Future<bool?> _showConfirmationDialog({
    required String title,
    required String content,
    required Color confirmButtonColor,
  }) async {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title, style: TextStyle(color: confirmButtonColor)),
          content: Text(content),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('NO', style: TextStyle(color: Colors.black54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: confirmButtonColor),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('YES, CONFIRM', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  // FIX FOR URL LAUNCHING: Uses external app mode which works best for Meet/Zoom
  void _handleJoinMeeting(String link) async {
    final uri = Uri.parse(link);
    // Note: On Android 11+, you need to add <queries> to AndroidManifest.xml (See instructions below for the full fix)
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not open the meeting link: $link. Please ensure the Google Meet app is installed or try copying the link.')),
        );
      }
    }
  }

  // --- UI Helpers ---

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20.0, bottom: 10.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: primaryPurple,
        ),
      ),
    );
  }

  Widget _buildAppointmentList(List<QueryDocumentSnapshot> appointments, {required bool isUpcoming}) {
    // The combination of NeverScrollableScrollPhysics and shrinkWrap: true
    // correctly restricts the ListView's height to its contents within the SingleChildScrollView.
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        final doc = appointments[index];
        final appointmentData = doc.data() as Map<String, dynamic>;
        return AppointmentCard(
          docId: doc.id,
          data: appointmentData,
          isUpcoming: isUpcoming,
          onCancel: _handleCancelAppointment,
          onJoin: _handleJoinMeeting,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view your appointments.')),
      );
    }

    final userId = currentUser.uid;

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar( 
        title: const Text('My Appointments', style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple)),
        backgroundColor: pageBackground,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _getAppointmentsStream(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: primaryPurple));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error loading appointments: ${snapshot.error}'));
          }

          final appointments = snapshot.data?.docs ?? [];
          final now = DateTime.now();

          // Separate appointments into Upcoming and Past categories
          final upcomingAppointments = appointments
              .where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final timestamp = data['appointmentDateTime'] as Timestamp?;
                final status = (data['status'] as String? ?? 'booked').toLowerCase();
                
                final isFuture = timestamp != null && timestamp.toDate().isAfter(now);
                
                return isFuture && (status == 'booked' || status == 'postponed');
              })
              .toList();
              
          final pastAppointments = appointments
              .where((doc) {
                final timestamp = (doc.data() as Map<String, dynamic>)['appointmentDateTime'] as Timestamp?;
                return timestamp != null && timestamp.toDate().isBefore(now);
              })
              .toList();
              
          if (upcomingAppointments.isEmpty && pastAppointments.isEmpty) {
            // FIX: If no data, return Center directly to avoid SingleChildScrollView overhead
            return const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 50),
                child: Text('Time to book your first session!', style: TextStyle(fontSize: 16, color: Colors.black54)),
              ),
            );
          }


          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (upcomingAppointments.isNotEmpty) ...[
                    _buildSectionTitle('Upcoming Sessions'),
                    _buildAppointmentList(upcomingAppointments, isUpcoming: true),
                  ],
                  
                  if (upcomingAppointments.isEmpty && pastAppointments.isNotEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text('No active sessions scheduled.', style: TextStyle(color: Colors.black54)),
                      ),
                    ),

                  if (pastAppointments.isNotEmpty) ...[
                    _buildSectionTitle('Past Sessions'),
                    _buildAppointmentList(pastAppointments, isUpcoming: false),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// --- Appointment Card Component (Modernized) ---

class AppointmentCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final bool isUpcoming;
  final Function(String, String) onCancel;
  final Function(String) onJoin;

  const AppointmentCard({
    Key? key,
    required this.docId,
    required this.data,
    required this.isUpcoming,
    required this.onCancel,
    required this.onJoin,
  }) : super(key: key);

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'booked':
        return statusBooked;
      case 'cancelled':
        return statusCancelled;
      case 'postponed':
        return statusPostponed;
      case 'completed':
        return statusCompleted;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final timestamp = data['appointmentDateTime'] as Timestamp?;
    final date = timestamp != null ? timestamp.toDate() : DateTime.now();
    final therapistName = data['therapistName'] ?? 'Therapist';
    // NOTE: If the data shows "Inaiiviauai" (typo), that value is coming from Firestore, 
    // but the code correctly pulls the field:
    final service = data['serviceType'] ?? 'N/A'; 
    final meetingLink = data['meetingLink'] as String? ?? '';
    final status = (data['status'] as String? ?? 'booked').toLowerCase();

    final formattedDate = DateFormat('EEE, MMMM d, yyyy').format(date);
    final formattedTime = DateFormat('h:mm a').format(date);
    final statusColor = _getStatusColor(status);
    final isActionable = isUpcoming && (status == 'booked' || status == 'postponed');

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: lightPurple,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withOpacity(0.5), width: isUpcoming ? 1.5 : 0),
      ),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Header: Therapist Name & Status Chip (Horizontal Overflow Fix Applied) ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded( // Use Expanded to ensure Row inside is constrained
                  child: Row(
                    children: [
                      const Icon(Icons.person, color: primaryPurple, size: 28),
                      const SizedBox(width: 12),
                      Flexible( // Use Flexible to prevent the Text from pushing the Chip off-screen
                        child: Text(
                          'Session with $therapistName',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          overflow: TextOverflow.ellipsis, // Truncate long names
                          maxLines: 2, 
                        ),
                      ),
                    ],
                  ),
                ),
                // Status Chip remains outside Expanded to maintain size integrity
                Chip( 
                  label: Text(status.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  backgroundColor: statusColor,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
            const Divider(height: 20),

            // --- Details (Final Overflow Fix Applied) ---
            _buildDetailRow(Icons.calendar_today, formattedDate),
            _buildDetailRow(Icons.access_time, formattedTime),
            _buildDetailRow(Icons.medical_services_outlined, 'Type: $service'),
            
            // --- Meeting Link Status (Upcoming Only) ---
            if (isUpcoming && status == 'booked') ...[
              const SizedBox(height: 10),
              _buildDetailRow(
                meetingLink.isNotEmpty ? Icons.videocam : Icons.videocam_off,
                meetingLink.isNotEmpty ? 'Link Shared' : 'Link Pending (Check back later)',
                color: meetingLink.isNotEmpty ? statusBooked : statusPostponed,
              ),
              const SizedBox(height: 10),
            ],

            // --- Actions (Upcoming & Actionable) ---
            if (isActionable)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Join Button (Only if link is available)
                  if (meetingLink.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ElevatedButton.icon(
                        onPressed: () => onJoin(meetingLink),
                        icon: const Icon(Icons.link, size: 18),
                        label: const Text('Join'),
                        style: ElevatedButton.styleFrom(backgroundColor: statusCompleted),
                      ),
                    ),
                  
                  // Cancel Button
                  OutlinedButton.icon(
                    onPressed: () => onCancel(docId, therapistName),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Cancel'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: statusCancelled,
                      side: const BorderSide(color: statusCancelled),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // CRITICAL FIX: Ensures Text is constrained and prevents horizontal overflow
  Widget _buildDetailRow(IconData icon, String text, {Color color = Colors.black54}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start, // Align icon and text start
        children: [
          Icon(icon, color: primaryPurple, size: 20),
          const SizedBox(width: 10),
          Expanded( // <-- MUST use Expanded to contain the Text widget
            child: Text(
              text, 
              style: TextStyle(fontSize: 16, color: color),
              overflow: TextOverflow.ellipsis, // Ensure truncation if text is excessively long
              maxLines: 2, 
            ),
          ),
        ],
      ),
    );
  }
}