// lib/feature/chat/chat_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Consistent chat room id: alphabetical order of two uids joined by underscore
  String getChatRoomId(String userA, String userB) {
    final ids = [userA, userB]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  /// Ensure the chat room doc exists. This is idempotent and uses merge to avoid overwrites.
  Future<void> ensureChatRoomExists({required String therapistId, required String clientId}) async {
    final chatRoomId = getChatRoomId(therapistId, clientId);
    final ref = _firestore.collection('chat_rooms').doc(chatRoomId);

    // Use merge to avoid overwriting if it already exists.
    await ref.set({
      'participants': FieldValue.arrayUnion([therapistId, clientId]),
      'therapistId': therapistId,
      'clientId': clientId,
      // createdAt only set if not exist (merge makes this safe)
      'createdAt': FieldValue.serverTimestamp(),
      // Add a sensible default so queries ordering by lastMessageTimestamp don't fail:
      'lastMessage': null,
      'lastMessageTimestamp': FieldValue.serverTimestamp(),
      // default: visible to both
      'hiddenBy': FieldValue.arrayRemove([]),
    }, SetOptions(merge: true));
  }

  /// Activate chat room after booking so it appears in both lists (no actual message required).
  Future<void> activateChatRoomOnBooking({required String therapistId, required String clientId, String? preview}) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    final chatRoomId = getChatRoomId(therapistId, clientId);
    final ref = _firestore.collection('chat_rooms').doc(chatRoomId);

    // set metadata atomically (merge)
    await ref.set({
      'participants': FieldValue.arrayUnion([therapistId, clientId]),
      'hiddenBy': FieldValue.arrayRemove([therapistId, clientId]),
      'lastMessage': preview ?? 'Session Booked',
      'lastMessageTimestamp': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Stream of messages (newest first)
  Stream<QuerySnapshot<Map<String, dynamic>>> getMessages(String currentUserId, String receiverId) {
    final chatRoomId = getChatRoomId(currentUserId, receiverId);
    return _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  /// Send a message (batched update for messages + metadata)
  Future<void> sendMessage(String receiverId, String messageText, {String? linkType, bool isSystem = false}) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;

    final senderId = currentUser.uid;
    final chatRoomId = getChatRoomId(senderId, receiverId);
    final chatRoomRef = _firestore.collection('chat_rooms').doc(chatRoomId);

    final batch = _firestore.batch();

    final newMsgRef = chatRoomRef.collection('messages').doc();
    batch.set(newMsgRef, {
      'message': messageText,
      'senderId': senderId,
      'receiverId': receiverId,
      'timestamp': FieldValue.serverTimestamp(),
      'isSystem': isSystem,
      'isEdited': false,
      if (linkType != null) 'linkType': linkType,
    });

    batch.set(chatRoomRef, {
      'lastMessage': messageText,
      'lastMessageTimestamp': FieldValue.serverTimestamp(),
      'participants': FieldValue.arrayUnion([senderId, receiverId]),
      // ensure receiver sees it (unhide)
      'hiddenBy': FieldValue.arrayRemove([receiverId]),
    }, SetOptions(merge: true));

    await batch.commit();
  }

  /// Send a system message (convenience)
  Future<void> sendSystemMessage(String receiverId, String message) async {
    await sendMessage(receiverId, message, isSystem: true);
  }

  /// Delete a message
  Future<void> deleteMessage(String currentUserId, String receiverId, String messageId) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId);
    await _firestore.collection('chat_rooms').doc(chatRoomId).collection('messages').doc(messageId).delete();
  }

  /// Edit a message
  Future<void> editMessage(String currentUserId, String receiverId, String messageId, String newText) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId);
    await _firestore.collection('chat_rooms').doc(chatRoomId).collection('messages').doc(messageId).update({
      'message': newText,
      'isEdited': true,
    });
  }

  /// Typing status stored under user doc
  Future<void> setTypingStatus(String userId, bool isTyping) async {
    await _firestore.collection('users').doc(userId).set({
      'isTyping': isTyping,
      'typingTimestamp': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> getTypingStatusStream(String userId) {
    return _firestore.collection('users').doc(userId).snapshots();
  }

  /// No-op compatibility method (UI might be calling this)
  Future<void> markMessagesAsRead(String receiverId) async {
    // intentionally left empty to avoid buggy unread-count writes
  }
}
