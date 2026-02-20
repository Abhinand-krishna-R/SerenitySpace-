import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serenityspace/feature/home/booking_page.dart';
import 'package:serenityspace/feature/home/therapist_profile_page.dart';

// Define common colors
const Color primaryPurple = Color(0xFF673AB7);
const Color lightBackground = Color(0xFFF5F5F7);
const Color cardBackground = Color(0xFFF0E5F7);

class AllTherapistsPage extends StatefulWidget {
  const AllTherapistsPage({super.key});

  @override
  State<AllTherapistsPage> createState() => _AllTherapistsPageState();
}

class _AllTherapistsPageState extends State<AllTherapistsPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightBackground,
      appBar: AppBar(
        title: const Text('All Therapists',
            style: TextStyle(color: primaryPurple, fontWeight: FontWeight.bold)),
        backgroundColor: lightBackground,
        elevation: 0,
        iconTheme: const IconThemeData(color: primaryPurple),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextFormField(
              decoration: InputDecoration(
                hintText: 'Search by name or specialization...',
                prefixIcon: const Icon(Icons.search, color: primaryPurple),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 20.0),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
            ),
          ),
          
          // Therapist List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore.collection('therapists').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: primaryPurple));
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error loading therapists: ${snapshot.error}'));
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('No therapists found.'));
                }

                // Apply search filter
                final filteredTherapists = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] as String? ?? '').toLowerCase();
                  final specializations = (data['specializations'] is List
                      ? (data['specializations'] as List).cast<String>().join(' ')
                      : data['specializations'] as String? ?? '').toLowerCase();
                  
                  return name.contains(_searchQuery) || specializations.contains(_searchQuery);
                }).toList();

                if (filteredTherapists.isEmpty) {
                  return const Center(child: Text('No therapists match your search.'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  itemCount: filteredTherapists.length,
                  itemBuilder: (context, index) {
                    final therapist = filteredTherapists[index];
                    final data = therapist.data() as Map<String, dynamic>;
                    
                    return _buildTherapistListItem(data, therapist.id);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTherapistListItem(Map<String, dynamic> therapist, String therapistId) {
    final name = therapist['name'] as String? ?? 'N/A';
    final specialization = (therapist['specializations'] is List)
        ? (therapist['specializations'] as List).cast<String>().join(', ')
        : therapist['specializations'] as String? ?? 'N/A';
    
    final String? networkUrl = therapist['imageUrl'];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 💡 FIX: Standardized Image Fallback Logic
            Container(
              width: 70, height: 70,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: cardBackground),
              child: ClipOval(
                child: (networkUrl != null && networkUrl.isNotEmpty)
                    ? Image.network(
                        networkUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Image.asset(
                            'assets/profile_icon.png', 
                            fit: BoxFit.cover,
                          );
                        },
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const Padding(
                            padding: EdgeInsets.all(20.0),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          );
                        },
                      )
                    : Image.asset(
                        'assets/profile_icon.png',
                        fit: BoxFit.cover,
                      ),
              ),
            ),
            const SizedBox(width: 16),
            
            // Therapist Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: primaryPurple,
                    ),
                  ),
                  Text(
                    specialization,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  
                  // Action Buttons
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 4.0),
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => BookingPage(therapistId: therapistId, selectedService: 'Individual', selectedPackage: null),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryPurple,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              minimumSize: Size.zero,
                            ),
                            child: const Text('Book', style: TextStyle(color: Colors.white, fontSize: 14)),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4.0),
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => TherapistProfilePage(therapistId: therapistId),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryPurple,
                              side: const BorderSide(color: primaryPurple),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              minimumSize: Size.zero,
                            ),
                            child: const Text('Profile', style: TextStyle(fontSize: 14)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}