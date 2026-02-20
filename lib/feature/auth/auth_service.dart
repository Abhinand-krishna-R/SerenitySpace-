import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // --------------------------------------------------
  // Client Sign Up
  // --------------------------------------------------
  Future<UserCredential> signUpWithEmailAndPassword(
      String email, String password) async {
    try {
      UserCredential userCredential =
          await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'uid': userCredential.user!.uid,
        'email': email,
        'role': 'user',
        'name': email.split('@')[0],
        'createdAt': FieldValue.serverTimestamp(),
      });

      return userCredential;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  // --------------------------------------------------
  // Sign In / Out
  // --------------------------------------------------
  Future<UserCredential> signInWithEmailAndPassword(
      String email, String password) async {
    try {
      UserCredential userCredential =
          await _auth.signInWithEmailAndPassword(email: email, password: password);
      return userCredential;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  Future<void> signOut() async => await _auth.signOut();

  // --------------------------------------------------
  // Forgot Password (Trigger Reset Email)
  // --------------------------------------------------
  /// Sends a password reset email to the specified email address.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException {
      rethrow; // Rethrow to let the UI handle specific error messages
    } catch (e) {
      // Catch any non-FirebaseAuth related errors (e.g., network issues)
      rethrow;
    }
  }

  // --------------------------------------------------
  // Force Token Refresh (Needed for Admin Permissions)
  // --------------------------------------------------
  Future<void> forceTokenRefresh() async {
    final user = _auth.currentUser;
    if (user != null) {
      await user.getIdToken(true); 
      print("Admin token refreshed successfully.");
    } else {
      throw Exception("Admin user is not logged in for token refresh.");
    }
  }

  // --------------------------------------------------
  // Create Single Psychologist
  // --------------------------------------------------
  Future<void> createPsychologist({
    required String email,
    required String password,
    required String fullName,
    required Map<String, dynamic> details,
  }) async {
    try {
      final UserCredential userCredential =
          await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;
      final dataToWrite = {
        ...details,
        'uid': uid,
        'email': email,
        'name': fullName,
        'role': 'therapist',
        'isApproved': true,
        'createdAt': FieldValue.serverTimestamp(),
      };

      // Writing to the 'therapists' collection
      await _firestore.collection('therapists').doc(uid).set(dataToWrite);
      print('Added therapist: $email');
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  // --------------------------------------------------
  // Update Therapist
  // --------------------------------------------------
  Future<void> updateTherapistDetails(String uid, Map<String, dynamic> data) async {
    try {
      await _firestore.collection('therapists').doc(uid).update(data);
    } on FirebaseException {
      rethrow;
    }
  }

  // --------------------------------------------------
  // Bulk Insert (Robust Sequential Write)
  // --------------------------------------------------
  Future<void> addPsychologistsInBulk(dynamic therapistsInput) async {
    List<Map<String, dynamic>> therapists = [];

    // --- 1. Data Parsing ---
    try {
      // Assuming therapistsInput is already a List<Map> or can be decoded from String
      if (therapistsInput is String) {
        final decoded = jsonDecode(therapistsInput);
        if (decoded is List) {
          therapists = List<Map<String, dynamic>>.from(decoded);
        } else {
          throw const FormatException("JSON must be an array of objects.");
        }
      } else if (therapistsInput is List) {
        therapists = List<Map<String, dynamic>>.from(therapistsInput);
      } else {
        throw const FormatException("Invalid data type. Expected JSON string or list.");
      }
    } catch (e) {
      print('JSON parsing failed: $e');
      return;
    }

    // --- 2. Sequential Processing ---
    int successCount = 0;
    int failureCount = 0;
    
    // Store Admin's current session credentials (email is required for re-signing)
    final adminEmail = _auth.currentUser?.email; 
    // WARNING: Admin password must be handled outside this service for security.
    // For functionality, we assume the Admin's password will be passed/known by the caller context.
    // This is a SECURITY RISK if the password is hardcoded or easily accessible.
    const String adminPasswordPlaceholder = 'YOUR_ADMIN_PASSWORD_HERE'; 
    
    print('Starting bulk upload of ${therapists.length} psychologists...');

    for (final therapist in therapists) {
      final email = therapist['email'];
      final password = therapist['password'];
      final name = therapist['name'] ?? 'Unnamed';

      if (email == null || password == null) {
        print('Skipping $name due to missing email/password.');
        failureCount++;
        continue;
      }

      String? uid;
      bool authCreated = false;

      try {
        // --- Create Firebase Auth user ---
        final UserCredential userCred =
            await _auth.createUserWithEmailAndPassword(email: email, password: password);

        uid = userCred.user!.uid;
        authCreated = true;

        final Map<String, dynamic> commonData = {
          ...Map.fromEntries(therapist.entries.where((e) => e.key != 'password')),
          'uid': uid, 'role': 'therapist', 'isApproved': true, 'createdAt': FieldValue.serverTimestamp(),
        };

        // --- Write to Firestore ---
        await _firestore.collection('therapists').doc(uid).set(commonData);
        print('SUCCESS: Added $email');
        successCount++;

      } on FirebaseAuthException catch (e) {
        print('AUTH FAILURE for $email: ${e.message}');
        failureCount++;
      } on FirebaseException catch (e) {
        print('FIRESTORE WRITE FAILURE for $email: ${e.message}');
        failureCount++;

        // Attempt cleanup (Only if Auth succeeded)
        if (uid != null && authCreated && adminEmail != null) {
          try {
            // Re-authenticate as the new user to delete them
            await _auth.signInWithEmailAndPassword(email: email, password: password);
            await _auth.currentUser?.delete();
            
            // Re-authenticate Admin user to continue loop
            await _auth.signInWithEmailAndPassword(email: adminEmail, password: adminPasswordPlaceholder); 
            print('Cleaned dangling Auth user for $email.');
          } catch (cleanupError) {
            print('CRITICAL CLEANUP FAILED for $email: $cleanupError');
            // Re-sign in as Admin regardless of cleanup success
            await _auth.signInWithEmailAndPassword(email: adminEmail, password: adminPasswordPlaceholder);
          }
        }
      } catch (e) {
        print('UNEXPECTED error for $email: $e');
        failureCount++;
      }
    }

    print('Bulk upload complete: $successCount succeeded, $failureCount failed.');
  }
}