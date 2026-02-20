import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'chat_service.dart';
import 'dart:async';
import 'package:flutter/rendering.dart';

const Color primaryPurple = Color(0xFF673AB7);
const Color clientBubble = Color(0xFF7E57C2);
const Color therapistBubble = Color(0xFFF0E5F7);
const Color pageBackground = Color(0xFFF5F5F7);
const Color errorRed = Color(0xFFD32F2F);
const Color accentLightPurple = Color(0xFFC0A6F4);

class ChatScreen extends StatefulWidget {
  final String therapistId;
  final String therapistName;
  const ChatScreen({super.key, required this.therapistId, required this.therapistName});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ChatService _chatService = ChatService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ScrollController _scrollController = ScrollController();

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _messages = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _messagesSub;
  bool _userScrolledAway = false;

  String _fetchedTherapistName = 'Loading...';
  bool _showScrollToBottomButton = false;

  @override
  void initState() {
    super.initState();
    _fetchedTherapistName = widget.therapistName;
    _fetchTherapistName();
    _scrollController.addListener(_scrollListener);
    _subscribeToMessages();
  }

  @override
  void dispose() {
    _messagesSub?.cancel();
    _messageController.dispose();
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    super.dispose();
  }

  void _subscribeToMessages() {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    _messagesSub = _chatService.getMessages(currentUserId, widget.therapistId).listen((snap) {
      if (!mounted) return;
      setState(() => _messages = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(snap.docs));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_userScrolledAway) _scrollToBottomSafe(animated: true);
      });
    }, onError: (e) {
      debugPrint('Messages stream error: $e');
    });
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.offset > 200 && !_showScrollToBottomButton) {
      setState(() => _showScrollToBottomButton = true);
    } else if (_scrollController.offset <= 200 && _showScrollToBottomButton) {
      setState(() => _showScrollToBottomButton = false);
    }
  }

  void _scrollToBottomSafe({bool animated = false}) {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    try {
      if (animated) {
        _scrollController.animateTo(max, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        _scrollController.jumpTo(max);
      }
      _userScrolledAway = false;
    } catch (_) {}
  }

  Future<void> _fetchTherapistName() async {
    try {
      var doc = await FirebaseFirestore.instance.collection('therapists').doc(widget.therapistId).get();
      if (!doc.exists) {
        doc = await FirebaseFirestore.instance.collection('users').doc(widget.therapistId).get();
      }
      if (doc.exists) {
        final data = doc.data();
        if (mounted) {
          setState(() {
            _fetchedTherapistName = data?['name'] ?? data?['fullName'] ?? widget.therapistName;
          });
        }
      }
    } catch (e) {}
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    _messageController.clear();
    try {
      await _chatService.sendMessage(widget.therapistId, text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to send message.')));
      }
    }
  }

  void _showMessageOptions(DocumentSnapshot doc, bool isClient) {
    if (!isClient) return;
    FocusScope.of(context).unfocus();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20.0),
          child: Wrap(children: [
            ListTile(
              leading: const Icon(Icons.edit, color: primaryPurple),
              title: const Text('Edit Message'),
              onTap: () {
                Navigator.pop(context);
                _showEditDialog(doc);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.delete, color: errorRed),
              title: const Text('Delete Message', style: TextStyle(color: errorRed)),
              onTap: () {
                Navigator.pop(context);
                _chatService.deleteMessage(_auth.currentUser!.uid, widget.therapistId, doc.id);
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _showEditDialog(DocumentSnapshot doc) {
    final TextEditingController editController = TextEditingController(text: doc['message']);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Message'),
        content: TextField(
          controller: editController,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () {
              _chatService.editMessage(_auth.currentUser!.uid, widget.therapistId, doc.id, editController.text.trim());
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: primaryPurple),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  Future<void> _deleteChatHistory() async {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    final chatRoomId = _chatService.getChatRoomId(currentUserId, widget.therapistId);
    try {
      final messagesSnapshot = await FirebaseFirestore.instance.collection('chat_rooms').doc(chatRoomId).collection('messages').get();
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in messagesSnapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      await FirebaseFirestore.instance.collection('chat_rooms').doc(chatRoomId).set({
        'lastMessage': null,
        'lastMessageTimestamp': null,
      }, SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chat history deleted.')));
      }
    } catch (e) {}
  }

  void _showChatInfo() {
    final shortId = widget.therapistId.length >= 8 ? widget.therapistId.substring(0, 8) : widget.therapistId;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Chat Info: $_fetchedTherapistName'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Therapist ID: $shortId...'),
          const SizedBox(height: 10),
          const Text('You can only delete your view of the message history.'),
        ]),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
      ),
    );
  }

  bool _isLink(String text) {
    return text.startsWith(RegExp(r'https?://')) &&
        (text.contains('meet.google.com') ||
            text.contains('zoom.us') ||
            text.contains('youtube.com') ||
            text.contains('youtu.be'));
  }

  Widget _buildMessageBubble(DocumentSnapshot document) {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return const SizedBox.shrink();
    final Map<String, dynamic> data = document.data() as Map<String, dynamic>;
    final bool isClient = data['senderId'] == currentUserId;
    final String messageText = (data['message'] ?? '') as String;
    final bool isSystem = (data['isSystem'] ?? false) as bool;
    final bool isVideoLink = _isLink(messageText);
    final Timestamp? timestamp = data['timestamp'] as Timestamp?;
    final String timeString = timestamp != null ? DateFormat('h:mm a').format(timestamp.toDate().toLocal()) : '';
    final bool isEdited = (data['isEdited'] ?? false) as bool;
    final alignment = isClient ? Alignment.centerRight : Alignment.centerLeft;
    final bubbleColor = isSystem ? Colors.yellow.shade100 : (isClient ? clientBubble : therapistBubble);
    final textColor = isSystem ? Colors.brown.shade800 : (isClient ? Colors.white : Colors.black87);
    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(12),
      topRight: const Radius.circular(12),
      bottomLeft: isClient ? const Radius.circular(12) : const Radius.circular(4),
      bottomRight: isClient ? const Radius.circular(4) : const Radius.circular(12),
    );

    if (isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: bubbleColor, borderRadius: BorderRadius.circular(8)),
            child: Text(messageText, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: textColor)),
          ),
        ),
      );
    }

    return Align(
      alignment: alignment,
      child: GestureDetector(
        onLongPress: () => _showMessageOptions(document, isClient),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75, minWidth: 80),
          decoration: BoxDecoration(color: bubbleColor, borderRadius: borderRadius),
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (isVideoLink)
              GestureDetector(
                onTap: () => _launchUrl(messageText),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.video_call, color: isClient ? Colors.white : primaryPurple),
                  const SizedBox(width: 8),
                  Text('Tap to Join Session',
                      style: TextStyle(color: isClient ? Colors.white : primaryPurple, fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                ]),
              )
            else
              Text(messageText, style: TextStyle(fontSize: 15, color: textColor)),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (isEdited)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text('(edited)', style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: isClient ? Colors.white70 : Colors.black54)),
                ),
              Text(timeString, style: TextStyle(fontSize: 10, color: isClient ? Colors.white70 : Colors.black54)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return const Center(child: Text('Client not authenticated.'));
    if (_messagesSub == null && _messages.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: primaryPurple));
    }
    final docs = _messages;
    if (docs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text('Start your conversation with $_fetchedTherapistName!', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
        ),
      );
    }

    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        if (!_scrollController.hasClients) return false;
        final nearBottom = _scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 80;
        _userScrolledAway = !nearBottom;
        return false;
      },
      child: ListView.builder(
        controller: _scrollController,
        itemCount: docs.length,
        itemBuilder: (context, index) => _buildMessageBubble(docs[docs.length - 1 - index]),
        padding: const EdgeInsets.only(top: 10, bottom: 10),
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(color: pageBackground, border: Border(top: BorderSide(color: accentLightPurple))),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _messageController,
            decoration: InputDecoration(
              hintText: 'Message...',
              fillColor: Colors.white,
              filled: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onSubmitted: (_) => _sendMessage(),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          decoration: BoxDecoration(color: primaryPurple, borderRadius: BorderRadius.circular(30)),
          child: IconButton(onPressed: _sendMessage, icon: const Icon(Icons.send, color: Colors.white)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: Text('Chat with $_fetchedTherapistName'),
        backgroundColor: pageBackground,
        elevation: 0,
        iconTheme: const IconThemeData(color: primaryPurple),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') {
                _deleteChatHistory();
              } else if (value == 'info') {
                _showChatInfo();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'delete', child: Text('Delete Chat History')),
              PopupMenuItem(value: 'info', child: Text('Chat Info')),
            ],
            icon: const Icon(Icons.more_vert),
          ),
        ],
      ),
      resizeToAvoidBottomInset: true,
      body: Stack(children: [
        Column(children: [
          Expanded(child: _buildMessageList()),
          _buildMessageInput(),
        ]),
        if (_showScrollToBottomButton)
          Positioned(
            bottom: 80,
            right: 20,
            child: FloatingActionButton(
              mini: true,
              backgroundColor: primaryPurple,
              onPressed: () => _scrollToBottomSafe(animated: true),
              child: const Icon(Icons.arrow_downward, color: Colors.white),
            ),
          ),
      ]),
    );
  }
}
