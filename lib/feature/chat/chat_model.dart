import 'package:cloud_firestore/cloud_firestore.dart';

class Message {
  final String senderId;
  final String receiverId;
  final String message;
  final Timestamp timestamp;

  // Optional fields
  final String senderRole;    // 'user' or 'therapist'
  final bool isRead;          // For read receipts
  final String? linkType;     // 'youtube', 'vimeo', 'meet', etc.

  Message({
    required this.senderId,
    required this.receiverId,
    required this.message,
    required this.timestamp,
    this.senderRole = 'user',
    this.isRead = false,
    this.linkType,
  });

  // Create Message object from Firestore map
  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      senderId: map['senderId'] as String,
      receiverId: map['receiverId'] as String,
      message: map['message'] as String,
      timestamp: map['timestamp'] as Timestamp,
      senderRole: map['senderRole'] as String? ?? 'user',
      isRead: map['isRead'] as bool? ?? false,
      linkType: map['linkType'] as String?,
    );
  }

  // Convert Message object to Firestore map
  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'receiverId': receiverId,
      'message': message,
      'timestamp': timestamp,
      'senderRole': senderRole,
      'isRead': isRead,
      'linkType': linkType,
    };
  }
}
