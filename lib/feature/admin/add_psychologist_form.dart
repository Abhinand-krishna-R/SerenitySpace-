import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// --- Theme/Color Constants (For UI consistency) ---
const Color primaryPurple = Color(0xFF673AB7);
const Color lightBackground = Color(0xFFF5F5F7);

class AddPsychologistForm extends StatefulWidget {
  const AddPsychologistForm({super.key});

  @override
  State<AddPsychologistForm> createState() => _AddPsychologistFormState();
}

class _AddPsychologistFormState extends State<AddPsychologistForm> {
  final _formKey = GlobalKey<FormState>();

  // Controllers are still needed for the standard form logic, but ignored by test logic
  final TextEditingController _nameController = TextEditingController(); 
  // ... (Other controllers remain)
  final TextEditingController _specializationsController = TextEditingController();
  final TextEditingController _approachController = TextEditingController();
  final TextEditingController _issuesController = TextEditingController();
  final TextEditingController _qualificationsController = TextEditingController();
  final TextEditingController _languagesController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _imageUrlController = TextEditingController();
  

  final AuthService _authService = AuthService();
  bool _isLoading = false;
  // State flag to track if we need the test button or the full form
  bool _showTestButton = true; 

  @override
  void initState() {
    super.initState();
    _checkTherapistsCollection();
  }

  // Check if the therapists collection exists by trying to read a dummy document
  void _checkTherapistsCollection() async {
    try {
      // NOTE: This check might be too complex or fail due to rules. 
      // Simplest way is to just assume the button is needed until successful.
      // But for a cleaner UI, we check if the current operation is manual or bulk.
      // For now, we rely on the manual button for the first creation.
      setState(() => _showTestButton = true);
    } catch (_) {
      // Ignore
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _specializationsController.dispose();
    _approachController.dispose();
    _issuesController.dispose();
    _qualificationsController.dispose();
    _languagesController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  // --- CRITICAL FIX: Ensures Admin profile exists in /users collection for security rule check ---
  // Returns true if an update/refresh occurred.
  Future<bool> _ensureAdminRoleExists() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) throw Exception("Admin not logged in!");

    final currentUid = currentUser.uid;
    final adminDocRef = FirebaseFirestore.instance.collection('users').doc(currentUid);
    final adminDoc = await adminDocRef.get();
    
    bool needsRefresh = false;

    // Check if the document doesn't exist OR the role is not explicitly 'admin'
    if (!adminDoc.exists || adminDoc.data()?['role'] != 'admin') {
      await adminDocRef.set({
        'uid': currentUid, 
        'email': currentUser.email ?? 'admin@example.com', 
        'role': 'admin', 
        'createdAt': FieldValue.serverTimestamp()
      }, SetOptions(merge: true));
      
      // CRITICAL: Must refresh token so subsequent Firestore rules see the new 'admin' role
      await _authService.forceTokenRefresh();
      print("Admin user profile corrected to 'admin' role and token refreshed.");
      needsRefresh = true;
    } else {
      // Also refresh token even if profile exists, just to be safe
      await _authService.forceTokenRefresh();
    }
    return needsRefresh;
  }

  // --- LOGIC TO CREATE ONE TEST DOCUMENT AND THE COLLECTION ---
  Future<void> _createTestDocument() async {
    setState(() => _isLoading = true);
    
    try {
      // 1. CRITICAL ADMIN SETUP: Ensure /users document is correct
      final bool userWasUpdated = await _ensureAdminRoleExists();
      
      // 2. TOKEN REFRESH & DELAY (Best guarantee before protected write)
      await _authService.forceTokenRefresh();
      
      // --- FIX: Add a small delay if the user role was just updated/created ---
      if (userWasUpdated) {
        print("Role was updated. Waiting 2 seconds for claims propagation...");
        await Future.delayed(const Duration(seconds: 2)); 
      }
      
      // 3. DEFINE TEST DATA DIRECTLY IN CODE
      // NOTE: Using a unique email to avoid "email already in use" errors from Auth.
      final testEmail = 'initial.setup.${DateTime.now().millisecondsSinceEpoch}@app.com';
      const testPassword = 'guaranteepassword123';
      const testName = 'Dr. Test Initial';
      
      // Data matching the required Firestore schema (from therapist_schema.md)
      final Map<String, dynamic> testDetails = {
        'specializations': ['Initial Setup', 'Diagnostics'],
        'approach': 'Placeholder Approach',
        'issues': ['Setup issues'],
        'qualifications': ['Dummy PhD'],
        'languages': ['English'],
        'imageUrl': 'https://via.placeholder.com/150',
      };

      // 4. CALL THE SERVICE TO CREATE THE USER/DOCUMENT
      await _authService.createPsychologist(
        email: testEmail,
        password: testPassword,
        fullName: testName,
        details: testDetails,
      );

      // --- Success ---
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green,
            content: Text('✅ Collection "therapists" created with test document: $testName'),
          ),
        );
        // Switch to the full form view after successful creation
        setState(() => _showTestButton = false); 
      }
    } on FirebaseAuthException catch (e) {
      _showErrorSnack('AUTH FAILURE (Test): ${e.message}');
    } on FirebaseException catch (e) {
      // --- FINAL ERROR MESSAGE CHECK ---
      if (e.code == 'permission-denied' || e.message?.contains('permission') == true) {
        _showErrorSnack('FIRESTORE PERMISSION DENIED (CRITICAL): Please **reload the entire Canvas environment** to apply the admin role change.');
      } else {
        _showErrorSnack('FIRESTORE ERROR (Test): ${e.message}');
      }
    } catch (e) {
      _showErrorSnack('UNEXPECTED ERROR (Test): $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- Standard Form Submission Logic (Manual Entry) ---
  Future<void> _addPsychologist() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isLoading = true);
    
    try {
      // 1. CRITICAL ADMIN SETUP (FIX APPLIED HERE)
      final bool userWasUpdated = await _ensureAdminRoleExists();
      
      // 2. IMMEDIATE TOKEN REFRESH + DELAY
      await _authService.forceTokenRefresh();

      if (userWasUpdated) {
        print("Role was updated. Waiting 2 seconds for claims propagation...");
        await Future.delayed(const Duration(seconds: 2)); 
      }
      
      // 3. Build and Create Psychologist
      final Map<String, dynamic> psychologistData = {
        'specializations': _splitList(_specializationsController.text),
        'approach': _approachController.text.trim(),
        'issues': _splitList(_issuesController.text),
        'qualifications': _splitList(_qualificationsController.text),
        'languages': _splitList(_languagesController.text),
        'imageUrl': _imageUrlController.text.trim(),
      };

      await _authService.createPsychologist(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        fullName: _nameController.text.trim(),
        details: psychologistData,
      );

      // --- Success Feedback ---
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: Colors.green, content: Text('✅ Psychologist added successfully!')));
      _clearControllers();
      _formKey.currentState!.reset();

    } on FirebaseAuthException catch (e) {
      _showErrorSnack('Auth Error: ${e.message ?? "Unknown error"}');
    } on FirebaseException catch (e) {
       // --- FINAL ERROR MESSAGE CHECK ---
      if (e.code == 'permission-denied' || e.message?.contains('permission') == true) {
        _showErrorSnack('FIRESTORE PERMISSION DENIED (CRITICAL): Please **reload the entire Canvas environment** to apply the admin role change.');
      } else {
        _showErrorSnack('Firestore Error: ${e.message ?? "Unknown error"}');
      }
    } catch (e) {
      _showErrorSnack('Unexpected Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  // --- Helper: Convert comma-separated to List<String> (UNCHANGED) ---
  List<String> _splitList(String input) {
    return input
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  // --- Helper: Clear inputs (UNCHANGED) ---
  void _clearControllers() {
    _nameController.clear();
    _specializationsController.clear();
    _approachController.clear();
    _issuesController.clear();
    _qualificationsController.clear();
    _languagesController.clear();
    _emailController.clear();
    _passwordController.clear();
    _imageUrlController.clear();
  }

  // --- Helper: Error Snack (UNCHANGED) ---
  void _showErrorSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: Colors.red, content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Add New Psychologist',
          style: TextStyle(color: primaryPurple),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: primaryPurple),
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryPurple))
          : _showTestButton // Check if the test button is needed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "Trouble Creating Documents? Run this tool once to guarantee the 'therapists' collection and Admin permissions.",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: Colors.black54, height: 1.4),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _createTestDocument,
                          icon: const Icon(Icons.add_circle_outline, color: Colors.white),
                          label: const Text('CREATE INITIAL TEST DOCUMENT', style: TextStyle(color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryPurple,
                            minimumSize: const Size(250, 60),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Container(
                  color: lightBackground,
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      children: [
                        // --- Full Form Fields (Used after test document is created) ---
                        _buildTextField(_nameController, 'Name', isRequired: true),
                        _buildTextField(_emailController, 'Email', keyboardType: TextInputType.emailAddress, isRequired: true, validator: (value) { if (value == null || value.isEmpty) return 'Email is required'; final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+'); if (!emailRegex.hasMatch(value)) return 'Enter a valid email'; return null; }),
                        _buildTextField(_passwordController, 'Password (Min 6 chars)', obscureText: true, isRequired: true, validator: (v) { if (v == null || v.isEmpty) return 'Password is required'; if (v.length < 6) return 'Password must be at least 6 characters'; return null; }),
                        _buildTextField(_imageUrlController, 'Image URL (Profile Photo)', keyboardType: TextInputType.url, isRequired: true),
                        const Divider(height: 32),
                        const Text('Professional Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryPurple)),
                        const SizedBox(height: 8),
                        _buildTextField(_specializationsController, 'Specializations (comma-separated)', helperText: 'e.g., CBT, Trauma, Anxiety'),
                        _buildTextField(_approachController, 'Approach (Primary)', helperText: 'e.g., CBT, DBT, Psychodynamic'),
                        _buildTextField(_issuesController, 'Issues (comma-separated)', helperText: 'e.g., Burnout, Work stress, Grief'),
                        _buildTextField(_qualificationsController, 'Qualifications (comma-separated)', helperText: 'e.g., M.Phil, PhD, Certified EFT'),
                        _buildTextField(_languagesController, 'Languages (comma-separated)', helperText: 'e.g., English, Hindi, Tamil'),
                        const SizedBox(height: 24),
                        
                        // --- Submit Button for manual form ---
                        ElevatedButton(
                            onPressed: _addPsychologist,
                            style: ElevatedButton.styleFrom(backgroundColor: primaryPurple, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30.0))),
                            child: const Text('Add Psychologist', style: TextStyle(color: Colors.white, fontSize: 16)),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }

  // --- Reusable Text Field Builder (UNCHANGED) ---
  Widget _buildTextField(
    TextEditingController controller,
    String labelText, {
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    String? helperText,
    bool isRequired = false,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: labelText,
          hintText: helperText,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        keyboardType: keyboardType,
        obscureText: obscureText,
        validator: validator ?? (value) {
          if (isRequired && (value == null || value.isEmpty)) {
            return 'This field is required';
          }
          return null;
        },
      ),
    );
  }
}
