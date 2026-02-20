import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:serenityspace/feature/admin/edit_therapist_page.dart';

class AllTherapistsListPage extends StatelessWidget {
  const AllTherapistsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5F9), // Light purple-gray background
      appBar: AppBar(
        title: const Text('All Therapists', style: TextStyle(color: Colors.black87)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('therapists').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No therapists found.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var therapistDoc = snapshot.data!.docs[index];
              var therapistData = therapistDoc.data() as Map<String, dynamic>;

              String formatListOrString(dynamic data) {
                if (data == null) {
                  return 'N/A';
                }
                if (data is List) {
                  return data.cast<String>().join(', ');
                }
                if (data is String) {
                  return data;
                }
                return 'N/A';
              }
              
              final specializations = formatListOrString(therapistData['specializations']);
              final issues = formatListOrString(therapistData['issues']);
              final qualifications = formatListOrString(therapistData['qualifications']);
              final languages = formatListOrString(therapistData['languages']);

              String subtitleText = 'Specializations: $specializations\n';
              subtitleText += 'Issues: $issues\n';
              subtitleText += 'Qualifications: $qualifications\n';
              subtitleText += 'Languages: $languages';

              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    radius: 30,
                    backgroundColor: const Color(0xFFD3C5E5),
                    backgroundImage: NetworkImage(therapistData['imageUrl'] ?? ''),
                    onBackgroundImageError: (exception, stackTrace) {
                      print('Image loading error: $exception');
                    },
                  ),
                  title: Text(
                    therapistData['name'] ?? 'N/A',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      subtitleText,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => EditTherapistPage(
                          therapistUid: therapistDoc.id,
                          initialData: therapistData,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
