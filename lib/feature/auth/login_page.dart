import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';

// --- Theme Constants ---
const Color primaryPurple = Color(0xFF673AB7);
const Color accentLightPurple = Color(0xFFC0A6F4);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  // --- Role Logic (Therapist First) ---
  Future<String> _fetchRole(String userId) async {
    final firestore = FirebaseFirestore.instance;

    try {
      // 1. PRIORITY: Check /therapists/{uid}
      DocumentSnapshot therapistDoc = await firestore.collection('therapists').doc(userId).get();
      if (therapistDoc.exists) {
        return 'therapist'; 
      }

      // 2. SECONDARY: Check /users/{uid}
      DocumentSnapshot userDoc = await firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>?;
        final role = data?['role']?.toString().toLowerCase().trim() ?? 'user';
        
        if (role == 'admin') return 'admin';
        if (role == 'therapist') return 'therapist'; 
      }

      return 'user';
    } catch (e) {
      debugPrint("Error fetching role: $e");
      return 'user';
    }
  }

  void _signIn() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    
    RoutePredicate clearStack = (Route<dynamic> route) => false;
    
    try {
      // 1. Sign In
      await _authService.signInWithEmailAndPassword(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      final User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
         if (mounted) setState(() => _isLoading = false);
         return;
      }

      // 2. Check Role
      final role = await _fetchRole(currentUser.uid);

      if (!mounted) return;

      // 3. Navigate
      if (role == 'admin') {
        Navigator.of(context).pushNamedAndRemoveUntil('/admin', clearStack);
      } else if (role == 'therapist') {
        Navigator.of(context).pushNamedAndRemoveUntil('/therapistNav', clearStack); 
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil('/mainNav', clearStack); 
      }
      
    } on FirebaseAuthException catch (e) {
      String errorMessage = 'An error occurred';
      if (e.code == 'user-not-found' || e.code == 'invalid-credential' || e.code == 'wrong-password') {
        errorMessage = 'Invalid email or password.';
      } else {
        errorMessage = e.message ?? 'Auth Error';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFB39DDB), primaryPurple],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 40.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // --- APP LOGO ---
                Image.asset(
                  'assets/applogo.png', 
                  height: 200, 
                  fit: BoxFit.contain,
                ),
                
                const SizedBox(height: 16),
                const Text(
                  'Let\'s Begin Again',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: primaryPurple),
                ),
                const SizedBox(height: 32),
                
                // Email
                Container(
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(30)),
                  child: TextField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Email / Username',
                      hintStyle: TextStyle(color: Colors.white70),
                      prefixIcon: Icon(Icons.email, color: Colors.white),
                      contentPadding: EdgeInsets.symmetric(vertical: 16),
                    ),
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.emailAddress,
                  ),
                ),
                const SizedBox(height: 16),
                
                // Password
                Container(
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(30)),
                  child: TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Password',
                      hintStyle: TextStyle(color: Colors.white70),
                      prefixIcon: Icon(Icons.lock, color: Colors.white),
                      contentPadding: EdgeInsets.symmetric(vertical: 16),
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(height: 8),
                
                // Forgot Password
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pushNamed('/forgotPassword'),
                      child: const Text('Forgot Password?', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // Login Button
                _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _signIn,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accentLightPurple,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          ),
                          child: const Text('Login', style: TextStyle(fontSize: 18, color: primaryPurple, fontWeight: FontWeight.bold)),
                        ),
                      ),
                const SizedBox(height: 24),
                
                // Create Account
                TextButton(
                  onPressed: () => Navigator.of(context).pushReplacementNamed('/register'),
                  child: const Text.rich(
                    TextSpan(
                      text: "Not a Member? ",
                      style: TextStyle(color: Colors.white70),
                      children: [
                        TextSpan(text: "Create account", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}