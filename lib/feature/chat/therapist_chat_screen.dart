import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'chat_service.dart'; // Fixed import path
import 'dart:async'; // Required for StreamSubscription
import 'package:flutter/rendering.dart'; // Required for ScrollDirection

// --- Constants ---
const Color primaryPurple = Color(0xFF673AB7);
const Color therapistBubble = primaryPurple; // Me (Therapist) -> Dark Purple
const Color clientBubble = Color(0xFFF0E5F7); // Them (Client) -> Light Purple
const Color pageBackground = Color(0xFFF5F5F7);
const Color errorRed = Color(0xFFD32F2F);
const Color accentLightPurple = Color(0xFFC0A6F4);

class TherapistChatScreen extends StatefulWidget {
  final String clientId;
  final String clientName;

  const TherapistChatScreen({
    super.key,
    required this.clientId,
    required this.clientName,
  });

  @override
  State<TherapistChatScreen> createState() => _TherapistChatScreenState();
}

class _TherapistChatScreenState extends State<TherapistChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ChatService _chatService = ChatService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ScrollController _scrollController = ScrollController();

  // --- Manual Subscription Fields for Stability ---
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _messages = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _messagesSub;
  bool _userScrolledAway = false;
  // -------------------------------------------------

  String _fetchedClientName = 'Loading...';
  bool _showScrollToBottomButton = false;

  @override
  void initState() {
    super.initState();
    _fetchedClientName = widget.clientName;
    _fetchClientName();
    // Setup scrolling listener for button visibility
    _scrollController.addListener(_scrollListener);
    // Initialize chat and start manual subscription
    _initChat();
    _subscribeToMessages();
  }

  Future<void> _initChat() async {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    // Ensure chat room exists for a stable environment
    try {
      await _chatService.ensureChatRoomExists(
        therapistId: currentUserId,
        clientId: widget.clientId,
      );
    } catch (e) {
      debugPrint('ensureChatRoomExists failed: $e');
    }
  }

  @override
  void dispose() {
    _messagesSub?.cancel(); // Critical: Cancel subscription
    _messageController.dispose();
    _scrollController.removeListener(_scrollListener); // Fixed listener removal
    _scrollController.dispose();
    super.dispose();
  }

  // --- Utility Methods ---
  void _subscribeToMessages() {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    _messagesSub = _chatService.getMessages(currentUserId, widget.clientId).listen((snap) {
      if (!mounted) return;
      setState(() {
        // Stream returns docs in descending order (newest first). Keep the List<dynamic> type.
        _messages = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(snap.docs);
      });
      // Scroll only after the new frame is built and if user is near the bottom
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_userScrolledAway) _scrollToBottomSafe(animated: true);
      });
    }, onError: (e) {
      debugPrint('Messages stream error: $e');
    });
  }

  void _scrollListener() {
    // Logic for Floating Action Button visibility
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
        // Use animateTo for smoother new message flow
        _scrollController.animateTo(max, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        // Use jumpTo for instant scroll (e.g., when opening keyboard or initial load)
        _scrollController.jumpTo(max);
      }
      _userScrolledAway = false; // Reset scroll flag
    } catch (_) {
      // Ignore invalid scroll operations during dynamic layout changes
    }
  }

  // Robust fetch to get latest client name
  Future<void> _fetchClientName() async {
    try {
      var doc = await FirebaseFirestore.instance.collection('users').doc(widget.clientId).get();
      if (doc.exists) {
        final data = doc.data();
        if (mounted) {
          setState(() {
            _fetchedClientName = data?['name'] ?? data?['fullName'] ?? widget.clientName;
          });
        }
      }
    } catch (e) {
      // Fail silently
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // --- ⚡️ OPTIMIZED SEND MESSAGE ---
  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return;
    // 1. Clear UI immediately
    _messageController.clear();
    // 2. Scroll immediately (will be handled by the subscription listener after postFrameCallback)
    // 3. Send to backend asynchronously
    try {
      await _chatService.sendMessage(
        widget.clientId,
        text,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to send message.')),
        );
      }
    }
  }

  // --- MESSAGE ACTIONS (Edit/Delete) ---
  void _showMessageOptions(DocumentSnapshot doc, bool isTherapist) {
    if (!isTherapist) return;
    FocusScope.of(context).unfocus();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20.0),
          child: Wrap(
            children: [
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
                  _chatService.deleteMessage(
                    _auth.currentUser!.uid,
                    widget.clientId,
                    doc.id,
                  );
                },
              ),
            ],
          ),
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
              _chatService.editMessage(
                _auth.currentUser!.uid,
                widget.clientId,
                doc.id,
                editController.text.trim(),
              );
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: primaryPurple),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }

  // --- UI Builders ---
  bool _isLink(String text) {
    return text.startsWith(RegExp(r'https?://')) &&
        (text.contains('meet.google.com') || text.contains('zoom.us') || text.contains('youtube.com') || text.contains('youtu.be'));
  }

  Widget _buildMessageBubble(DocumentSnapshot document) {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return const SizedBox.shrink();
    final Map<String, dynamic> data = document.data() as Map<String, dynamic>;
    // Logic: I am the Therapist. If senderId == me, it's my message (Right side).
    final bool isTherapist = data['senderId'] == currentUserId;
    final String messageText = (data['message'] ?? '') as String;
    final bool isSystem = (data['isSystem'] ?? false) as bool;
    final bool isVideoLink = _isLink(messageText);
    final Timestamp? timestamp = data['timestamp'] as Timestamp?;
    final String timeString = timestamp != null ? DateFormat('h:mm a').format(timestamp.toDate().toLocal()) : '';
    final bool isEdited = (data['isEdited'] ?? false) as bool;

    final alignment = isTherapist ? Alignment.centerRight : Alignment.centerLeft;
    final bubbleColor = isSystem ? Colors.yellow.shade100 : (isTherapist ? therapistBubble : clientBubble);
    final textColor = isSystem ? Colors.brown.shade800 : (isTherapist ? Colors.white : Colors.black87);

    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(12),
      topRight: const Radius.circular(12),
      bottomLeft: isTherapist ? const Radius.circular(12) : const Radius.circular(4),
      bottomRight: isTherapist ? const Radius.circular(4) : const Radius.circular(12),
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
        onLongPress: () => _showMessageOptions(document, isTherapist),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75, minWidth: 80),
          decoration: BoxDecoration(color: bubbleColor, borderRadius: borderRadius),
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isVideoLink)
                GestureDetector(
                  onTap: () => _launchUrl(messageText),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.video_call, color: isTherapist ? Colors.white : primaryPurple),
                      const SizedBox(width: 8),
                      Text(
                        'Tap to Join Session',
                        style: TextStyle(color: isTherapist ? Colors.white : primaryPurple, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                      ),
                    ],
                  ),
                )
              else
                Text(messageText, style: TextStyle(fontSize: 15, color: textColor)),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isEdited)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text('(edited)', style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: isTherapist ? Colors.white70 : Colors.black54)),
                    ),
                  Text(timeString, style: TextStyle(fontSize: 10, color: isTherapist ? Colors.white70 : Colors.black54)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    if (_auth.currentUser?.uid == null) return const Center(child: Text('Therapist not authenticated.'));
    // Show loading if messages haven't loaded yet
    if (_messagesSub == null && _messages.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: primaryPurple));
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            'Start your conversation with $_fetchedClientName!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
        ),
      );
    }
    // ListView is NOT reversed, showing oldest message at the top.
    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        if (!_scrollController.hasClients) return false;
        // Determine if the user has scrolled significantly away from the bottom
        final nearBottom = _scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 80;
        _userScrolledAway = !nearBottom;
        return false;
      },
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _messages.length,
        // Display messages oldest to newest (by reversing the pre-sorted list in the builder)
        itemBuilder: (context, index) {
          // The list is fetched newest-first, so we access it backward:
          return _buildMessageBubble(_messages[_messages.length - 1 - index]);
        },
        padding: const EdgeInsets.only(top: 10, bottom: 10),
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(color: pageBackground, border: Border(top: BorderSide(color: accentLightPurple))),
      child: Row(
        children: [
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
            child: IconButton(
              onPressed: _sendMessage,
              icon: const Icon(Icons.send, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: Text('Chat with $_fetchedClientName'),
        backgroundColor: pageBackground,
        elevation: 0,
        iconTheme: const IconThemeData(color: primaryPurple),
      ),
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(child: _buildMessageList()),
              _buildMessageInput(),
            ],
          ),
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
        ],
      ),
    );
  }
}
