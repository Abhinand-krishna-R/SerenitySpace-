import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serenityspace/feature/auth/user_profile_service.dart';
import 'package:serenityspace/feature/home/booking_page.dart';

class TherapistProfilePage extends StatefulWidget {
  final String therapistId;

  const TherapistProfilePage({super.key, required this.therapistId});

  @override
  State<TherapistProfilePage> createState() => _TherapistProfilePageState();
}

class _TherapistProfilePageState extends State<TherapistProfilePage> {
  final UserProfileService _userProfileService = UserProfileService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  DocumentSnapshot? _therapistProfile;
  bool _isLoading = true;
  bool _isCheckingBooking = false;

  @override
  void initState() {
    super.initState();
    _fetchTherapistProfile();
  }

  Future<void> _fetchTherapistProfile() async {
    try {
      final profile = await _userProfileService.getTherapistProfile(widget.therapistId);
      if (mounted) {
        setState(() {
          _therapistProfile = profile;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      print('Failed to fetch therapist profile: $e');
    }
  }

  // --- 1. VERIFY BOOKING ---
  Future<void> _handleReviewButtonPress() async {
    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You must be logged in to leave a review.')));
      return;
    }

    setState(() => _isCheckingBooking = true);

    try {
      final bookingQuery = await FirebaseFirestore.instance
          .collection('appointments')
          .where('userId', isEqualTo: user.uid)
          .where('therapistId', isEqualTo: widget.therapistId)
          .limit(1)
          .get();

      if (mounted) {
        setState(() => _isCheckingBooking = false);
        if (bookingQuery.docs.isNotEmpty) {
          _showReviewDialog();
        } else {
          _showNoBookingDialog();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCheckingBooking = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error verifying booking: $e')));
      }
    }
  }

  void _showNoBookingDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Access Restricted'),
        content: const Text('Only verified clients who have booked a session can leave a review.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  // --- 2. SUBMIT REVIEW (FIXED NAME FETCHING) ---
  Future<void> _submitReview(double rating, String comment) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // 💡 FIX: Fetch the REAL name from the 'users' collection
      String reviewerName = 'Anonymous User';
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      
      if (userDoc.exists && userDoc.data() != null) {
        reviewerName = userDoc.data()!['name'] ?? user.displayName ?? 'Verified User';
      }

      await _userProfileService.addReview(
        therapistId: widget.therapistId,
        reviewerName: reviewerName,
        rating: rating,
        comment: comment,
        clientId: user.uid,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review submitted successfully!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to submit review: $e')));
      }
    }
  }

  void _showReviewDialog() {
    double selectedRating = 0;
    final TextEditingController commentController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Rate this Therapist'),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('How was your experience?'),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      return IconButton(
                        icon: Icon(
                          index < selectedRating ? Icons.star : Icons.star_border,
                          color: const Color(0xFFFFD700),
                          size: 32,
                        ),
                        onPressed: () {
                          setDialogState(() {
                            selectedRating = index + 1.0;
                          });
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commentController,
                    decoration: const InputDecoration(
                      hintText: 'Write a comment...',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () {
                    if (selectedRating == 0) return;
                    _submitReview(selectedRating, commentController.text);
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF673AB7)),
                  child: const Text('Submit', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Helpers
  String _formatData(dynamic data) {
    if (data is List) return data.cast<String>().join(', ');
    if (data is String) return data;
    return 'N/A';
  }

  List<Widget> _buildBulletPoints(dynamic data) {
    if (data is List) {
      return data.cast<String>().map((item) => Text('- $item', style: const TextStyle(fontSize: 16, color: Color(0xFF673AB7)))).toList();
    } else if (data is String) {
      return [Text('- $data', style: const TextStyle(fontSize: 16, color: Color(0xFF673AB7)))];
    }
    return [const SizedBox.shrink()];
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_therapistProfile == null || !_therapistProfile!.exists) return const Scaffold(body: Center(child: Text('Therapist profile not found.')));

    final data = _therapistProfile!.data() as Map<String, dynamic>;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: Text(data['name'] ?? 'Therapist Profile'),
        backgroundColor: const Color(0xFFF5F5F7),
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF673AB7)),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProfileHeader(data), // Includes Image fix & Rating
              const SizedBox(height: 20),
              _buildSection('Specializations', _buildBulletPoints(data['specializations'])),
              _buildSection('Approach', _buildBulletPoints(data['approach'])),
              _buildSection('Issues I can help with', _buildBulletPoints(data['issues'])),
              _buildSection('Qualifications', _buildBulletPoints(data['qualifications'])),
              _buildSection('Languages', [Text(_formatData(data['languages']), style: const TextStyle(fontSize: 16, color: Color(0xFF673AB7)))]),
              const SizedBox(height: 20),
              _buildReviewsSection(widget.therapistId),
              const SizedBox(height: 40),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (context) => BookingPage(therapistId: widget.therapistId))),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF673AB7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text('Book Session', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- 3. HEADER WITH AVG RATING & FIXED IMAGE ---
  Widget _buildProfileHeader(Map<String, dynamic> data) {
    final String? networkUrl = data['imageUrl'];
    
    return Card(
      color: const Color(0xFFC0A6F4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // 💡 FIX: Image fallback logic
            Container(
              width: 120, height: 120,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white24),
              child: ClipOval(
                child: (networkUrl != null && networkUrl.isNotEmpty)
                    ? Image.network(
                        networkUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => Image.asset('assets/profile_icon.png', fit: BoxFit.cover),
                      )
                    : Image.asset('assets/profile_icon.png', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 20),
            Text(data['name'] ?? 'No Name', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
            
            // 💡 NEW: Live Average Rating Display
            StreamBuilder<QuerySnapshot>(
              stream: _userProfileService.getReviewsForTherapist(widget.therapistId),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Text('New Therapist', style: TextStyle(color: Colors.white70));
                }
                
                // Calculate Average
                final reviews = snapshot.data!.docs;
                double totalRating = 0;
                for (var doc in reviews) {
                  totalRating += (doc['rating'] as num).toDouble();
                }
                final double avgRating = totalRating / reviews.length;

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star, color: Colors.amber, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      '${avgRating.toStringAsFixed(1)} (${reviews.length} reviews)',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                );
              },
            ),
            
            const SizedBox(height: 10),
            Text(_formatData(data['specializations']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> content) {
    if (content.every((w) => w is SizedBox)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black)),
        const SizedBox(height: 10), ...content,
      ]),
    );
  }

  // --- 4. REVIEWS WITH "VERIFIED" BADGE ---
  Widget _buildReviewsSection(String therapistId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Reviews', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black)),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>(
          stream: _userProfileService.getReviewsForTherapist(therapistId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Text('No reviews yet. Be the first to leave one!');
            
            return Column(
              children: snapshot.data!.docs.map((doc) {
                final review = doc.data() as Map<String, dynamic>;
                final double rating = (review['rating'] as num?)?.toDouble() ?? 0.0;
                final String reviewerName = review['reviewerName'] ?? 'Anonymous';

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE1D4F3),
                        child: Text(reviewerName.isNotEmpty ? reviewerName[0].toUpperCase() : 'A', style: const TextStyle(color: Color(0xFF673AB7))),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              reviewerName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          // 💡 NEW: Verified Badge
                          const Icon(Icons.verified, color: Colors.blue, size: 16),
                          const SizedBox(width: 4),
                          const Text(
                            "Verified Client",
                            style: TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(height: 4),
                        Row(children: List.generate(5, (i) => Icon(i < rating ? Icons.star : Icons.star_border, size: 16, color: const Color(0xFFFFD700)))),
                        const SizedBox(height: 4),
                        if (review['comment'] != null && review['comment'].isNotEmpty) Text(review['comment']),
                      ]),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isCheckingBooking ? null : _handleReviewButtonPress,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF673AB7)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            child: _isCheckingBooking
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF673AB7)))
                : const Text('Leave a Review', style: TextStyle(color: Color(0xFF673AB7))),
          ),
        ),
      ],
    );
  }
}