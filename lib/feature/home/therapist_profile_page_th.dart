import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TherapistProfilePage extends StatefulWidget {
  const TherapistProfilePage({super.key});

  @override
  State<TherapistProfilePage> createState() => _TherapistProfilePageState();
}

class _TherapistProfilePageState extends State<TherapistProfilePage> {
  DocumentSnapshot? _therapistProfile;
  bool _isLoading = true;

  static const Color primaryPurple = Color(0xFF673AB7);
  static const Color lightPurple = Color(0xFFC0A6F4);
  static const Color pageBackground = Color(0xFFF5F5F7);
  static const Color cardBackground = Color(0xFFF0E5F7);

  @override
  void initState() {
    super.initState();
    _fetchTherapistProfile();
  }

  Future<void> _fetchTherapistProfile() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // Fetch details from the 'therapists' collection
      final profile = await FirebaseFirestore.instance.collection('therapists').doc(userId).get();
      if (mounted) {
        setState(() {
          _therapistProfile = profile;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Failed to fetch therapist profile: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Helper function to safely convert List to String
  String _formatListToString(dynamic data) {
    if (data is List) {
      return data.map((e) => e.toString()).join(', ');
    } else if (data is String) {
      return data;
    }
    return 'N/A';
  }
  
  // Helper function to build bullet points from list data
  List<Widget> _buildBulletPoints(dynamic data) {
    if (data is List) {
      return data.cast<String>().map((item) => Padding(
        padding: const EdgeInsets.only(left: 8.0, bottom: 4.0),
        child: Text('• $item', style: const TextStyle(fontSize: 16, color: Colors.black87)),
      )).toList();
    } else if (data is String) {
      return [Padding(
        padding: const EdgeInsets.only(left: 8.0, bottom: 4.0),
        child: Text('• $data', style: const TextStyle(fontSize: 16, color: Colors.black87)),
      )];
    }
    return [const SizedBox.shrink()];
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 15.0, bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black),
      ),
    );
  }

  // NEW: Consolidates all professional data into one card
  Widget _buildProfessionalCard(Map<String, dynamic> data) {
    return Card(
      color: cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionDetail('Qualifications', data['qualifications']),
            _buildSectionDetail('Specializations', data['specializations']),
            _buildSectionDetail('Approach', data['approach']),
            _buildSectionDetail('Languages Spoken', data['languages']),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionDetail(String title, dynamic data) {
    final content = _buildBulletPoints(data);
    if (content.isEmpty || content.length == 1 && content[0] is SizedBox) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: primaryPurple),
          ),
          const SizedBox(height: 8),
          ...content,
        ],
      ),
    );
  }
  
  // UPDATED: Builds the visually attractive Contact Admin card
  Widget _buildAdminContactCard() {
    return Card(
      color: lightPurple.withOpacity(0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: primaryPurple, width: 1.5)),
      margin: const EdgeInsets.only(top: 30, bottom: 10),
      child: const Padding(
        padding: EdgeInsets.all(20.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_person, color: primaryPurple, size: 30),
            SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Updates Required? Contact Admin',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryPurple),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Your profile details are managed centrally. Please contact the system administrator to request any changes to your professional data.',
                    style: TextStyle(color: Colors.black87),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: primaryPurple)));
    }

    if (_therapistProfile == null || !_therapistProfile!.exists) {
      return const Scaffold(
        backgroundColor: pageBackground,
        body: Center(child: Text('Therapist profile not found in Firestore.')),
      );
    }

    final data = _therapistProfile!.data() as Map<String, dynamic>;
    final email = data['email'] ?? FirebaseAuth.instance.currentUser?.email ?? 'N/A';
    final fullName = data['fullName'] ?? data['name'] ?? 'Therapist';

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: const Text('My Profile (Read-Only)'),
        backgroundColor: pageBackground,
        elevation: 0,
        iconTheme: const IconThemeData(color: primaryPurple),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Personal Information Card (Consolidated Header)
              Card(
                color: lightPurple.withOpacity(0.8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Personal Information',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const Divider(color: Colors.white70, height: 20, thickness: 1),
                      Text(
                        fullName,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 5),
                      Text(email, style: const TextStyle(fontSize: 16, color: Colors.white70)),
                      const SizedBox(height: 5),
                      Text('Role: ${_formatListToString(data['role'])}', style: const TextStyle(fontSize: 16, color: Colors.white)),
                    ],
                  ),
                ),
              ),

              // 2. Professional Details Section Header
              _buildSectionHeader('Professional Details'),

              // 3. Consolidated Professional Data Card
              _buildProfessionalCard(data),
              
              const SizedBox(height: 10),
              
              // 4. Updated Contact Admin Message
              _buildAdminContactCard(),
            ],
          ),
        ),
      ),
    );
  }
}
