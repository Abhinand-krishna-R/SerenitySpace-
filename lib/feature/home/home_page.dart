import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';
import 'package:serenityspace/feature/home/booking_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serenityspace/feature/auth/user_profile_service.dart';
import 'package:serenityspace/feature/home/therapist_profile_page.dart';
import 'package:serenityspace/feature/home/all_therapists_page.dart';

// --- CONSTANTS ---
const Color primaryPurple = Color(0xFF673AB7);
const Color lightBackground = Color(0xFFF5F5F7);
const Color cardBackground = Color(0xFFF0E5F7);
const double cardWidth = 250.0;
const double cardHeight = 340.0; // Standardized height for alignment

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final UserProfileService _userProfileService = UserProfileService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  DocumentSnapshot? _userProfile;
  bool _isLoading = true;
  String _selectedPlan = 'Individual';

  @override
  void initState() {
    super.initState();
    _fetchUserProfile();
  }

  Future<void> _fetchUserProfile() async {
    try {
      final profile = await _userProfileService.getUserProfile();
      if (mounted) {
        setState(() {
          _userProfile = profile;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      print('Failed to fetch user profile: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: primaryPurple));
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroSection(),
          _buildPlansSection(),
          _buildTherapistSection(),
        ],
      ),
    );
  }

  // --- Hero Section ---
  Widget _buildHeroSection() {
    return Container(
      decoration: const BoxDecoration(
        color: lightBackground,
      ),
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 20),
          const Text(
            'Why suffer alone when there\'s a listener?',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Color(0xFF263238),
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          const Text(
            'Connect with leading psychologists for online counselling & therapy anytime and anywhere on any device with utmost confidentiality guaranteed!',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF757575),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => const AllTherapistsPage()));
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC0A6F4),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: const Text(
              'View All Therapists',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // --- Plans Section ---
  Widget _buildPlansSection() {
    final individualPlans = [
      _buildPlanCard(
        'Explore Yourself', '4 Sessions', '₹900 per session', '3600', [
        {'icon': Icons.check_circle_outline, 'text': 'Establish rapport & vent out'},
        {'icon': Icons.check_circle_outline, 'text': 'Discuss your issues'},
        {'icon': Icons.check_circle_outline, 'text': 'Set goal with your therapist'},
      ]),
      _buildPlanCard('Taking Your First Step', '8 Sessions', '₹850 per session', '6800', [
        {'icon': Icons.check_circle_outline, 'text': 'Free coping resources & template'},
        {'icon': Icons.check_circle_outline, 'text': 'Identify your negative thoughts & coping mechanism'},
        {'icon': Icons.check_circle_outline, 'text': 'Introducing positive self talk'},
      ]),
      _buildPlanCard('Healing Journey', '12 Sessions', '₹800 per session', '9600', [
        {'icon': Icons.check_circle_outline, 'text': 'Free coping resources & template'},
        {'icon': Icons.check_circle_outline, 'text': 'Free registration to any of our event'},
        {'icon': Icons.check_circle_outline, 'text': 'Practice new skills to manage challenging situation'},
        {'icon': Icons.check_circle_outline, 'text': 'Improve self awareness & overall wellbeing'},
      ]),
    ];

    final couplePlans = [
      _buildPlanCard('Relationship Spark', '5 Sessions', '₹1500 per session', '6500', [
        {'icon': Icons.check_circle_outline, 'text': 'Improve communication skills'},
        {'icon': Icons.check_circle_outline, 'text': 'Resolve conflicts'},
        {'icon': Icons.check_circle_outline, 'text': 'Strengthen emotional bond'},
      ]),
      _buildPlanCard('Couple\'s Journey', '10 Sessions', '₹1400 per session', '12000', [
        {'icon': Icons.check_circle_outline, 'text': 'Explore core relationship issues'},
        {'icon': Icons.check_circle_outline, 'text': 'Develop collaborative problem-solving'},
        {'icon': Icons.check_circle_outline, 'text': 'Build long-term relationship health'},
      ]),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Online Counselling Plans & Prices',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildPlanButton('Individual'),
              _buildPlanButton('Couple'),
            ],
          ),
          const SizedBox(height: 20),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _selectedPlan == 'Individual' ? individualPlans : couplePlans,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanButton(String text) {
    final isSelected = _selectedPlan == text;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPlan = text;
        });
      },
      child: Container(
        constraints: const BoxConstraints(minWidth: 100),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        margin: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: isSelected ? primaryPurple : cardBackground,
          borderRadius: BorderRadius.circular(30),
          border: isSelected ? null : Border.all(color: primaryPurple.withOpacity(0.5)),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildPlanCard(String title, String sessions, String pricePerSession, String price, List<Map<String, dynamic>> features) {
    return Container(
      width: cardWidth,
      margin: const EdgeInsets.only(right: 16),
      child: Card(
        color: cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryPurple,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                sessions,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              Text(
                pricePerSession,
                style: const TextStyle(fontSize: 14, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              ...features.map((feature) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(feature['icon'], size: 16, color: primaryPurple),
                    const SizedBox(width: 8),
                    Expanded(child: Text(feature['text'], style: const TextStyle(color: Colors.black))),
                  ],
                ),
              )).toList(),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '₹$price',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: primaryPurple,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Therapist Section ---
  Widget _buildTherapistSection() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('therapists').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: primaryPurple));
        }

        if (snapshot.hasError) {
          return Center(child: Text('Failed to load therapists. Error: ${snapshot.error}'));
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No therapists found.'));
        }

        // Fetch ALL therapists (removed limits)
        final allTherapists = snapshot.data!.docs;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Meet Your Therapist',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 20),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: allTherapists.map((doc) {
                    return _buildTherapistCard(doc.data() as Map<String, dynamic>, doc.id);
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Individual Therapist Card ---
  Widget _buildTherapistCard(Map<String, dynamic> therapist, String therapistId) {
    final name = therapist['name'] as String? ?? 'N/A';
    final specialization = (therapist['specializations'] is List)
        ? (therapist['specializations'] as List).cast<String>().join(', ')
        : therapist['specializations'] as String? ?? 'N/A';
    
    // Get URL
    final String? networkUrl = therapist['imageUrl'];

    return Container(
      width: cardWidth,
      height: cardHeight, // Standardized height
      margin: const EdgeInsets.only(right: 16),
      child: Card(
        color: cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 4,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween, // Aligns top content and bottom buttons
            children: [
              // --- Image & Details ---
              Column(
                children: [
                  Container(
                    width: 90, 
                    height: 90,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFC0A6F4),
                    ),
                    child: ClipOval(
                      child: (networkUrl != null && networkUrl.isNotEmpty)
                          ? Image.network(
                              networkUrl,
                              fit: BoxFit.cover,
                              // If image fails (404/broken link), show Asset
                              errorBuilder: (context, error, stackTrace) {
                                return Image.asset(
                                  'assets/profile_icon.png', 
                                  fit: BoxFit.cover,
                                );
                              },
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return const Center(
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                );
                              },
                            )
                          : Image.asset(
                              'assets/profile_icon.png',
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    specialization,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              
              // --- Buttons ---
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => BookingPage(
                              therapistId: therapistId,
                              selectedService: _selectedPlan,
                              selectedPackage: null,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryPurple,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: const Text('Book Session', style: TextStyle(color: Colors.white)),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => TherapistProfilePage(therapistId: therapistId),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(50, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'View Profile',
                      style: TextStyle(color: primaryPurple, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}