import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';
import 'package:serenityspace/feature/admin/add_psychologist_form.dart';
import 'package:serenityspace/feature/admin/all_therapists_list_page.dart';
import 'package:serenityspace/feature/admin/add_multiple_psychologists_form.dart';

// --- Theme Constants ---
const Color primaryPurple = Color(0xFF673AB7);
const Color accentLightPurple = Color(0xFFE0E0F8); // Light background for cards

class AdminHomePage extends StatelessWidget {
  const AdminHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthService authService = AuthService();
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5F9), // Very light gray/purple background
      appBar: AppBar(
        title: const Text(
          'Admin Dashboard',
          style: TextStyle(color: primaryPurple, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: primaryPurple),
            onPressed: () async {
              await authService.signOut();
              // FIX: Navigate to login page and clear the entire navigation stack
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
              }
            },
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Therapist Management',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const Divider(color: primaryPurple, indent: 40, endIndent: 40, height: 30),
              
              _buildActionButton(
                context,
                icon: Icons.person_add_alt_1,
                label: 'Add Single Psychologist',
                subtitle: 'Manually create one user account.',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const AddPsychologistForm(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              
              _buildActionButton(
                context,
                icon: Icons.group_add_outlined,
                label: 'Bulk Add Psychologists',
                subtitle: 'Insert multiple records using a JSON array.',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const AddMultiplePsychologistsForm(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              _buildActionButton(
                context,
                icon: Icons.people_outline,
                label: 'View All Therapists',
                subtitle: 'View, edit, or approve existing therapist profiles.',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const AllTherapistsListPage(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(
      BuildContext context, {
        required IconData icon,
        required String label,
        required String subtitle,
        required VoidCallback onPressed,
      }) {
    return Card(
      elevation: 6,
      shadowColor: primaryPurple.withOpacity(0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Row(
            children: [
              Icon(icon, color: primaryPurple, size: 36),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
