import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'chat_screen.dart'; // Ensure this points to your Client Chat Screen

const Color primaryPurple = Color(0xFF673AB7);
const Color pageBackground = Color(0xFFF5F5F7);
const Color lightPurple = Color(0xFFF0E5F7);

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key});

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? get _currentUserId => _auth.currentUser?.uid;

  // Cache mapping therapistId -> Name & Image to prevent flickering
  final Map<String, String> _therapistNameCache = {};
  final Map<String, String?> _therapistImageCache = {};
  final Set<String> _fetchingIds = {};

  // --- ACTIONS ---

  // 1. Toggle Pin
  Future<void> _togglePin(String chatRoomId, bool isPinned) async {
    final uid = _currentUserId;
    if (uid == null) return;

    final docRef = _firestore.collection('chat_rooms').doc(chatRoomId);
    if (isPinned) {
      await docRef.update({'pinnedBy': FieldValue.arrayRemove([uid])});
    } else {
      await docRef.update({'pinnedBy': FieldValue.arrayUnion([uid])});
    }
  }

  // 2. Delete Chat (UI says Delete, Logic is Soft Delete)
  Future<void> _deleteChat(String chatRoomId) async {
    final uid = _currentUserId;
    if (uid == null) return;

    // Soft delete: Adds user ID to 'hiddenBy' array so query filters it out
    await _firestore.collection('chat_rooms').doc(chatRoomId).update({
      'hiddenBy': FieldValue.arrayUnion([uid])
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chat deleted')),
      );
    }
  }

  // --- DATA FETCHING ---

  Future<void> _resolveTherapistDetails(String therapistId) async {
    if (therapistId.isEmpty) return;
    if (_therapistNameCache.containsKey(therapistId) || _fetchingIds.contains(therapistId)) return;

    _fetchingIds.add(therapistId);

    try {
      String name = 'Therapist';
      String? image;

      // 1. Try 'therapists' collection first
      var doc = await _firestore.collection('therapists').doc(therapistId).get();

      if (!doc.exists) {
        // 2. Fallback to 'users' collection
        doc = await _firestore.collection('users').doc(therapistId).get();
      }

      if (doc.exists) {
        final data = doc.data();
        // Enhanced name resolution: use 'name', then 'fullName', then 'Therapist'
        name = (data?['name'] ?? data?['fullName'] ?? 'Therapist') as String;
        image = data?['imageUrl'] ?? data?['profileIcon'] as String?;
      }

      if (mounted) {
        setState(() {
          _therapistNameCache[therapistId] = name;
          _therapistImageCache[therapistId] = image;
        });
      }
    } catch (e) {
      debugPrint('Error resolving therapist details: $e');
      if (mounted) {
        setState(() {
          _therapistNameCache[therapistId] = 'Therapist (Error)';
        });
      }
    } finally {
      _fetchingIds.remove(therapistId);
    }
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    try {
      final date = timestamp.toDate().toLocal();
      final now = DateTime.now();
      if (date.year == now.year && date.month == now.month && date.day == now.day) {
        return DateFormat('h:mm a').format(date); // Today
      }
      return DateFormat('MMM d').format(date); // Older
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = _currentUserId;

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: const Text('Chats', style: TextStyle(color: primaryPurple, fontWeight: FontWeight.bold)),
        backgroundColor: pageBackground,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: primaryPurple),
      ),
      body: Builder(builder: (context) {
        if (userId == null) {
          return const Center(child: Text('Please log in to view chats.'));
        }

        // Stream chat rooms where current user is a participant
        return StreamBuilder<QuerySnapshot>(
          stream: _firestore
              .collection('chat_rooms')
              .where('participants', arrayContains: userId)
              .snapshots(),
          builder: (context, chatSnap) {
            if (chatSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: primaryPurple));
            }
            if (chatSnap.hasError) {
              return Center(child: Text('Error loading chats: ${chatSnap.error}'));
            }

            final allDocs = chatSnap.data?.docs ?? [];

            // 1. FILTER: Remove chats deleted by user
            final visibleDocs = allDocs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final hiddenBy = List<String>.from(data['hiddenBy'] ?? []);
              return !hiddenBy.contains(userId);
            }).toList();

            // 2. SORT: Pinned first, then Newest Timestamp
            visibleDocs.sort((a, b) {
              final dataA = a.data() as Map<String, dynamic>;
              final dataB = b.data() as Map<String, dynamic>;

              final pinnedA = (dataA['pinnedBy'] as List?)?.contains(userId) ?? false;
              final pinnedB = (dataB['pinnedBy'] as List?)?.contains(userId) ?? false;

              if (pinnedA && !pinnedB) return -1;
              if (!pinnedA && pinnedB) return 1;

              final tsA = dataA['lastMessageTimestamp'] as Timestamp? ?? Timestamp(0, 0);
              final tsB = dataB['lastMessageTimestamp'] as Timestamp? ?? Timestamp(0, 0);
              return tsB.compareTo(tsA);
            });

            if (visibleDocs.isEmpty) {
              return const Center(child: Text('No active chats found.'));
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: visibleDocs.length,
              itemBuilder: (context, index) {
                final chatDoc = visibleDocs[index];
                final chatData = chatDoc.data() as Map<String, dynamic>;

                final participants = List<String>.from(chatData['participants'] ?? []);
                final otherId = participants.firstWhere((id) => id != userId, orElse: () => '');

                if (otherId.isEmpty) return const SizedBox.shrink();

                // Ensure name is loaded
                if (!_therapistNameCache.containsKey(otherId) && !_fetchingIds.contains(otherId)) {
                  _resolveTherapistDetails(otherId);
                }

                final displayName = _therapistNameCache[otherId] ?? 'Loading...';
                final displayImage = _therapistImageCache[otherId];

                final lastMessage = (chatData['lastMessage'] as String?) ?? 'Start conversation';
                final lastTs = chatData['lastMessageTimestamp'] as Timestamp?;
                final timeString = _formatTime(lastTs);

                final isPinned = (chatData['pinnedBy'] as List?)?.contains(userId) ?? false;

                return Dismissible(
                  key: Key(chatDoc.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: Colors.red,
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (direction) async {
                    return await showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text("Delete Chat?"),
                        content: const Text("Are you sure you want to delete this chat?"),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text("Cancel"),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text("Delete", style: TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                    );
                  },
                  onDismissed: (direction) {
                    _deleteChat(chatDoc.id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Card(
                      color: isPinned ? const Color(0xFFE8EAF6) : lightPurple,
                      elevation: isPinned ? 3 : 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: isPinned ? const BorderSide(color: primaryPurple, width: 0.5) : BorderSide.none,
                      ),
                      child: ListTile(
                        onLongPress: () {
                          showModalBottomSheet(
                            context: context,
                            builder: (c) => Wrap(
                              children: [
                                ListTile(
                                  leading: const Icon(Icons.push_pin, color: primaryPurple),
                                  title: Text(isPinned ? 'Unpin Chat' : 'Pin Chat'),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _togglePin(chatDoc.id, isPinned);
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                        leading: Container(
                          width: 50,
                          height: 50,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                          child: ClipOval(
                            child: (displayImage != null && displayImage.isNotEmpty)
                                ? Image.network(
                                    displayImage,
                                    fit: BoxFit.cover,
                                    errorBuilder: (c, e, s) => Image.asset('assets/profile_icon.png', fit: BoxFit.cover),
                                  )
                                : Image.asset('assets/profile_icon.png', fit: BoxFit.cover),
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayName,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isPinned)
                              const Padding(
                                padding: EdgeInsets.only(left: 5),
                                child: Icon(Icons.push_pin, size: 16, color: primaryPurple),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.normal,
                            color: Colors.black54,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(timeString, style: const TextStyle(fontSize: 12)),
                            const SizedBox(height: 4),
                          ],
                        ),
                        onTap: () async {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                therapistId: otherId,
                                therapistName: displayName,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      }),
    );
  }
}
