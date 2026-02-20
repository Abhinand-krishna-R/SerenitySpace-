import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const Color primaryPurple = Color(0xFF673AB7);
const Color accentLightPurple = Color(0xFFC0A6F4);
const Color linkBlue = Color(0xFF1E88E5);
const Color cardBackground = Color(0xFFF0E5F7);

class ResourcesPage extends StatelessWidget {
  const ResourcesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            const Text(
              'Therapy & Wellness Library',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: primaryPurple,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Explore core therapeutic approaches, find helpful guides, and watch educational videos.',
              style: TextStyle(fontSize: 16, color: Colors.black54),
            ),
            const SizedBox(height: 30),

            // --- Approach Categories ---
            _buildApproachCategory(
              title: 'Cognitive Behavioral Therapy (CBT)',
              icon: Icons.lightbulb_outline,
              content: _buildCBTContent(),
            ),
            _buildApproachCategory(
              title: 'Dialectical Behavior Therapy (DBT)',
              icon: Icons.filter_vintage,
              content: _buildDBTContent(),
            ),
            _buildApproachCategory(
              title: 'Mindfulness & Acceptance (MBCT/ACT)',
              icon: Icons.self_improvement,
              content: _buildMindfulnessContent(),
            ),
            _buildApproachCategory(
              title: 'Psychodynamic & Trauma',
              icon: Icons.psychology_outlined,
              content: _buildPsychodynamicContent(),
            ),
            const SizedBox(height: 40),
            
            // --- Wellness & Tools Section ---
            _buildWellnessTools(),
          ],
        ),
      ),
    );
  }
// --------------------------------------------------
// UI Builders
// --------------------------------------------------

  Widget _buildApproachCategory({
    required String title,
    required IconData icon,
    required Widget content,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
        backgroundColor: cardBackground,
        collapsedBackgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(icon, color: primaryPurple, size: 30),
            const SizedBox(width: 15),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: primaryPurple,
                ),
              ),
            ),
          ],
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: cardBackground,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
            ),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _buildWellnessTools() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Wellness Tools',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 10),
        _buildToolCard(
          icon: Icons.bedtime_outlined,
          title: 'Sleep Hygiene Guide',
          link: 'https://www.sleepfoundation.org/sleep-hygiene',
        ),
        _buildToolCard(
          icon: Icons.mic_external_on_outlined,
          title: 'Guided Meditations',
          link: 'https://www.youtube.com/watch?v=inpYn81o0_M',
        ),
      ],
    );
  }

  Widget _buildToolCard({required IconData icon, required String title, required String link}) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: Icon(icon, color: linkBlue),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: linkBlue),
        onTap: () => _launchURL(link),
      ),
    );
  }

  // --------------------------------------------------
  // Content Builders (The core data for each approach)
  // --------------------------------------------------

  Widget _buildCBTContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Core Idea:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text(
          'CBT focuses on changing the connections between thoughts, feelings, and behaviors. It’s highly structured and goal-oriented.',
          style: TextStyle(color: Colors.black87, height: 1.4),
        ),
        const SizedBox(height: 12),
        const Text(
          'Skills:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text('Cognitive Restructuring, Exposure Therapy, Behavioral Experiments.'),
        const SizedBox(height: 12),
        _buildVideoLink(
          label: 'CBT Explained (Video)',
          url: 'https://www.youtube.com/watch?v=P_Jm_WwM6x0',
        ),
      ],
    );
  }

  Widget _buildDBTContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Core Idea:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text(
          'DBT teaches skills for emotional regulation, distress tolerance, and interpersonal effectiveness. Often used for intense emotional dysregulation.',
          style: TextStyle(color: Colors.black87, height: 1.4),
        ),
        const SizedBox(height: 12),
        const Text(
          'Skills:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text('Mindfulness, Interpersonal Effectiveness (DEAR MAN), Distress Tolerance (TIPP).'),
        const SizedBox(height: 12),
        _buildVideoLink(
          label: '4 Core Modules of DBT (Video)',
          url: 'https://www.youtube.com/watch?v=xS5Qx81XyL0',
        ),
      ],
    );
  }

  Widget _buildMindfulnessContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Core Idea:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text(
          'Focuses on accepting difficult thoughts and feelings without judgment (ACT) and using mindfulness to prevent depressive relapse (MBCT).',
          style: TextStyle(color: Colors.black87, height: 1.4),
        ),
        const SizedBox(height: 12),
        const Text(
          'Skills:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text('Defusion (unhooking from thoughts), Expansion (making room for feelings), Body Scan Meditation.'),
        const SizedBox(height: 12),
        _buildVideoLink(
          label: 'The Power of Acceptance (ACT Video)',
          url: 'https://www.youtube.com/watch?v=F3v6-p6M324',
        ),
      ],
    );
  }
  
  Widget _buildPsychodynamicContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Core Idea:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text(
          'Explores how unconscious patterns, past experiences (especially childhood), and defense mechanisms affect present behavior.',
          style: TextStyle(color: Colors.black87, height: 1.4),
        ),
        const SizedBox(height: 12),
        const Text(
          'Skills:',
          style: TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        const Text('Insight, Transference Awareness, Processing emotions.'),
        const SizedBox(height: 12),
        _buildVideoLink(
          label: 'Psychodynamic Therapy Basics',
          url: 'https://www.youtube.com/watch?v=sK82M1s_9qQ',
        ),
      ],
    );
  }
  
  // --------------------------------------------------
  // Video Link Helper
  // --------------------------------------------------

  Widget _buildVideoLink({required String label, required String url}) {
    return TextButton.icon(
      icon: const Icon(Icons.play_circle_outline, color: linkBlue),
      label: Text(
        label,
        style: const TextStyle(
          color: linkBlue,
          decoration: TextDecoration.underline,
        ),
      ),
      onPressed: () => _launchURL(url),
    );
  }

  // --------------------------------------------------
  // External URL Launcher
  // --------------------------------------------------

  void _launchURL(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      // In a real app, show a SnackBar or AlertDialog
      print('Could not launch $url'); 
    }
  }
}