import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Import your app pages
import 'package:serenityspace/feature/auth/login_page.dart';
import 'package:serenityspace/main_nav_bar.dart';
import 'package:serenityspace/feature/home/psychologist_home_page.dart';
import 'package:serenityspace/feature/admin/admin_home_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Show loading while auth state is being determined
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final user = snapshot.data;

        // Not signed in -> LoginPage
        if (user == null) {
          return const LoginPage();
        }

        // Signed in -> check role
        return RoleChecker(user: user);
      },
    );
  }
}

class RoleChecker extends StatelessWidget {
  final User user;
  const RoleChecker({super.key, required this.user});

  /// Fetch user role with PRIORITY logic:
  /// 1) Check /therapists/{uid} (Authoritative for Therapists)
  /// 2) Check /users/{uid}.role (Fallback/Standard)
  /// Default: 'user'
  Future<String> _fetchUserRole(String userId) async {
    final firestore = FirebaseFirestore.instance;

    try {
      // 1. PRIORITY: Check /therapists/{uid}
      // This ensures a therapist is NEVER blocked by a generic 'user' doc.
      final therapistDoc = await firestore.collection('therapists').doc(userId).get();
      if (therapistDoc.exists) {
        debugPrint('AUTH GATE: Found in /therapists -> Role: THERAPIST');
        return 'therapist';
      }

      // 2. SECONDARY: Check /users/{uid}.role
      final userDoc = await firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        final roleField = data?['role'];
        
        if (roleField is String && roleField.isNotEmpty) {
          final role = roleField.toLowerCase().trim();
          
          if (role == 'admin') return 'admin';
          // If the user doc says therapist but they weren't in the collection (step 1),
          // we still honor it as a fallback, but Step 1 is preferred.
          if (role == 'therapist') return 'therapist'; 
        }
      }

      // 3. FALLBACK
      debugPrint('AUTH GATE: no explicit role -> defaulting to user');
      return 'user';
      
    } catch (e) {
      debugPrint('AUTH GATE ERROR: Failed to fetch role for $userId: $e');
      // Default to user on error to prevent crashing
      return 'user';
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _fetchUserRole(user.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        if (snapshot.hasError) {
          debugPrint('AUTH GATE: error determining role: ${snapshot.error}');
          FirebaseAuth.instance.signOut();
          return const LoginPage();
        }

        final role = (snapshot.data ?? 'user').toLowerCase().trim();

        switch (role) {
          case 'therapist':
            return const PsychologistHomePage();

          case 'admin':
            return const AdminHomePage();

          case 'user':
          default:
            return const MainNavBar();
        }
      },
    );
  }
}