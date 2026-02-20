import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'chat_service.dart';
import 'therapist_chat_screen.dart';

const Color primaryPurple = Color(0xFF673AB7);
const Color pageBackground = Color(0xFFF5F5F7);
const Color lightPurple = Color(0xFFF0E5F7);

class TherapistChatListPage extends StatefulWidget {
  const TherapistChatListPage({super.key});
  @override
  State<TherapistChatListPage> createState() => _TherapistChatListPageState();
}

class _TherapistChatListPageState extends State<TherapistChatListPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ChatService _chatService = ChatService();

  String? get _currentUserId => _auth.currentUser?.uid;

  final Map<String, String> _clientNameCache = {};
  final Map<String, String?> _clientImageCache = {};
  final Set<String> _fetchingClientIds = {};

  Future<void> _togglePin(String docId, bool isPinned) async {
    final uid = _currentUserId;
    if (uid == null) return;
    final ref = _firestore.collection('chat_rooms').doc(docId);
    await ref.update({
      'pinnedBy': isPinned ? FieldValue.arrayRemove([uid]) : FieldValue.arrayUnion([uid])
    });
  }

  Future<void> _deleteChat(String docId) async {
    final uid = _currentUserId;
    if (uid == null) return;
    await _firestore.collection('chat_rooms').doc(docId).update({
      'hiddenBy': FieldValue.arrayUnion([uid])
    });
  }

  Future<void> _fetchClientInfo(String clientId) async {
    if (clientId.isEmpty || _clientNameCache.containsKey(clientId) || _fetchingClientIds.contains(clientId)) return;
    _fetchingClientIds.add(clientId);
    try {
      final doc = await _firestore.collection('users').doc(clientId).get();
      if (mounted) {
        setState(() {
          if (doc.exists) {
            _clientNameCache[clientId] = doc.data()?['name'] ?? doc.data()?['fullName'] ?? 'Client';
            _clientImageCache[clientId] = doc.data()?['profileIcon'];
          } else {
            _clientNameCache[clientId] = 'Deleted Client';
          }
        });
      }
    } catch (_) {} finally {
      _fetchingClientIds.remove(clientId);
    }
  }

  String _formatTime(Timestamp? ts) {
    if (ts == null) return '';
    try {
      final date = ts.toDate().toLocal();
      return DateFormat('MMM d, h:mm a').format(date);
    } catch (_) {
      return '';
    }
  }

  Widget _buildAvatar(String? url) {
    final ImageProvider image = (url != null && url.isNotEmpty) ? NetworkImage(url) : const AssetImage('assets/profile_icon.png') as ImageProvider;
    return CircleAvatar(backgroundColor: Colors.white, backgroundImage: image);
  }

  @override
  Widget build(BuildContext context) {
    final myId = _currentUserId;
    if (myId == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: const Text('Chats', style: TextStyle(color: primaryPurple, fontWeight: FontWeight.bold)),
        backgroundColor: pageBackground,
        elevation: 0,
        iconTheme: const IconThemeData(color: primaryPurple),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _firestore.collection('chat_rooms').where('participants', arrayContains: myId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: primaryPurple));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error loading chats: ${snapshot.error}'));
          }
          final allDocs = snapshot.data!.docs;
          final visibleDocs = allDocs.where((d) {
            final hidden = List.from(d.data()['hiddenBy'] ?? []);
            return !hidden.contains(myId);
          }).toList();
          visibleDocs.sort((a, b) {
            final pA = (a.data()['pinnedBy'] as List?)?.contains(myId) ?? false;
            final pB = (b.data()['pinnedBy'] as List?)?.contains(myId) ?? false;
            if (pA && !pB) return -1;
            if (!pA && pB) return 1;
            Timestamp tA = a.data()['lastMessageTimestamp'] as Timestamp? ?? a.data()['createdAt'] as Timestamp? ?? Timestamp(0, 0);
            Timestamp tB = b.data()['lastMessageTimestamp'] as Timestamp? ?? b.data()['createdAt'] as Timestamp? ?? Timestamp(0, 0);
            return tB.compareTo(tA);
          });
          if (visibleDocs.isEmpty) return const Center(child: Text("No chats yet."));
          return ListView.builder(
            itemCount: visibleDocs.length,
            itemBuilder: (ctx, i) {
              final doc = visibleDocs[i];
              final data = doc.data();
              final parts = List<String>.from(data['participants'] ?? []);
              final clientId = parts.firstWhere((id) => id != myId, orElse: () => '');
              if (clientId.isEmpty) return const SizedBox();
              _fetchClientInfo(clientId);
              final name = _clientNameCache[clientId] ?? 'Loading...';
              final msg = data['lastMessage'] ?? 'New Chat - A session was recently booked.';
              final time = _formatTime(data['lastMessageTimestamp'] ?? data['createdAt']);
              final isPinned = (data['pinnedBy'] as List?)?.contains(myId) ?? false;
              return Dismissible(
                key: Key(doc.id),
                direction: DismissDirection.endToStart,
                background: Container(color: Colors.red, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), child: const Icon(Icons.delete, color: Colors.white)),
                confirmDismiss: (_) async => await showDialog(
                  context: context,
                  builder: (c) => AlertDialog(title: const Text("Delete Chat?"), actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("Cancel")),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
                  ]),
                ),
                onDismissed: (_) => _deleteChat(doc.id),
                child: Card(
                  elevation: 0,
                  color: isPinned ? const Color(0xFFE8EAF6) : Colors.white,
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: ListTile(
                    leading: _buildAvatar(_clientImageCache[clientId]),
                    title: Row(children: [
                      Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold))),
                      if (isPinned) const Icon(Icons.push_pin, size: 14, color: primaryPurple)
                    ]),
                    subtitle: Text(msg, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(time, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    onTap: () {
                      _chatService.ensureChatRoomExists(therapistId: myId, clientId: clientId);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => TherapistChatScreen(clientId: clientId, clientName: name)));
                    },
                    onLongPress: () => _togglePin(doc.id, isPinned),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
