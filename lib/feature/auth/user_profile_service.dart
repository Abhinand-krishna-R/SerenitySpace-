import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserProfileService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Adds a new user profile (sets role: 'user').
  Future<void> addUserProfile({
    required User user,
    required String name,
    required String gender,
    required DateTime dateOfBirth,
    String? profileIcon,
  }) async {
    try {
      await _firestore.collection('users').doc(user.uid).set({
        'name': name,
        'email': user.email,
        'gender': gender,
        'dateOfBirth': Timestamp.fromDate(dateOfBirth),
        'role': 'user',
        'profileIcon': profileIcon,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to add user profile: ${e.message}');
    }
  }

  // Updates an existing user's profile.
  Future<void> updateUserProfile(
    String userId, {
    required String name,
    required String gender,
    required DateTime dateOfBirth,
    String? profileIcon,
  }) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'name': name,
        'gender': gender,
        'dateOfBirth': Timestamp.fromDate(dateOfBirth),
        'profileIcon': profileIcon,
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to update user profile: ${e.message}');
    }
  }

  // Fetches the current user's profile.
  Future<DocumentSnapshot?> getUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User not authenticated.");
    }
    try {
      return await _firestore.collection('users').doc(user.uid).get();
    } on FirebaseException catch (e) {
      throw Exception('Failed to get user profile: ${e.message}');
    }
  }

  // Fetches a specific therapist's profile.
  Future<DocumentSnapshot> getTherapistProfile(String therapistId) async {
    try {
      return await _firestore.collection('therapists').doc(therapistId).get();
    } on FirebaseException catch (e) {
      throw Exception('Failed to get therapist profile: ${e.message}');
    }
  }

  // Books a new appointment.
  Future<void> bookAppointment({
    required String therapistId,
    required String therapistName,
    required String userName,
    required DateTime appointmentDateTime,
    required String serviceType,
    required String package,
    required int totalPrice,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User not authenticated.");
    }

    try {
      final appointmentData = {
        'userId': user.uid,
        'userName': userName,
        'therapistId': therapistId,
        'therapistName': therapistName,
        'appointmentDateTime': appointmentDateTime,
        'serviceType': serviceType,
        'package': package,
        'totalPrice': totalPrice,
        'status': 'booked',
        'paymentStatus': 'paid',
        'createdAt': FieldValue.serverTimestamp(),
      };

      await _firestore.collection('appointments').add(appointmentData);

      await _firestore.collection('users').doc(user.uid).set({
        'assignedTherapistId': therapistId,
      }, SetOptions(merge: true));

    } on FirebaseException catch (e) {
      throw Exception('Failed to book appointment: ${e.message}');
    }
  }

  // Updates appointment status.
  Future<void> updateAppointmentStatus({
    required String appointmentId,
    required String newStatus,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User not authenticated.");
    }

    if (!['cancelled', 'rescheduled', 'completed'].contains(newStatus)) {
      throw Exception('Invalid appointment status provided.');
    }

    try {
      await _firestore.collection('appointments').doc(appointmentId).update({
        'status': newStatus,
        'lastUpdatedBy': user.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to update appointment status: ${e.message}');
    }
  }

  // --- 💡 UPDATED: Now writes to Root 'reviews' collection ---
  Future<void> addReview({
    required String therapistId,
    required String reviewerName,
    required double rating,
    required String comment,
    required String clientId,
  }) async {
    try {
      await _firestore.collection('reviews').add({ // CHANGED to root 'reviews'
        'therapistId': therapistId, // Important: Must include this to filter later
        'reviewerId': clientId,
        'reviewerName': reviewerName,
        'rating': rating,
        'comment': comment,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw Exception('Failed to add review: ${e.message}');
    }
  }

  // --- 💡 UPDATED: Now queries Root 'reviews' collection ---
  Stream<QuerySnapshot> getReviewsForTherapist(String therapistId) {
    return _firestore
        .collection('reviews') // CHANGED to root 'reviews'
        .where('therapistId', isEqualTo: therapistId) // Filter by therapist
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Deletes the current user's account and data.
  Future<void> deleteUserAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("No authenticated user to delete.");
    }
    try {
      await _firestore.collection('users').doc(user.uid).delete();
      await user.delete();
    } on Exception catch (e) {
      throw Exception('Failed to delete user account: ${e.toString()}');
    }
  }
}