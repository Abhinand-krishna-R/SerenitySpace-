import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';

// Import actual page widgets
import 'package:serenityspace/feature/home/home_page.dart';
import 'package:serenityspace/feature/home/appointments_page.dart';
import 'package:serenityspace/feature/chat/chat_list_page.dart';
import 'package:serenityspace/feature/home/profile_page.dart'; 
import 'package:serenityspace/feature/home/resources_page.dart'; // <-- Import the new page
// NOTE: Assuming ResourcesPage would be implemented eventually.

class MainNavBar extends StatefulWidget {
  const MainNavBar({Key? key}) : super(key: key);

  @override
  State<MainNavBar> createState() => _MainNavBarState();
}

class _MainNavBarState extends State<MainNavBar> {
  int _selectedIndex = 0;
  final AuthService _authService = AuthService();

  // Primary app color
  static const Color primaryPurple = Color(0xFF673AB7);

  // 1. Pages list (REMOVED DUPLICATE RESOURCE ENTRY)
  final List<Widget> _pages = <Widget>[
    const HomePage(),
    const AppointmentsPage(),
    const ChatListPage(),
   
    const ResourcesPage(), 
  ];
  // 2. Titles for AppBar (Reverted the fourth title)
  final List<String> _pageTitles = [
    'SerenitySpace',
    'Sessions',
    'My Therapist', 
    'Resources', // Reinstated Resources title
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // 3. Re-defined method to navigate to the ProfilePage
  void _navigateToProfile() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => const ProfilePage(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // AppBar with dynamic title and global actions
      appBar: AppBar(
        title: Text(
          _pageTitles[_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.bold, color: primaryPurple),
        ),
        backgroundColor: const Color(0xFFF5F5F7),
        elevation: 0,
        iconTheme: const IconThemeData(color: primaryPurple),
        actions: [
          // Profile action (Reinstated in AppBar)
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: _navigateToProfile,
          ),
          // Logout action
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              // Show confirmation dialog before logging out
              final bool confirm = await showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Log Out'),
                  content: const Text('Are you sure you want to log out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Logout', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              ) ?? false; // Default to false if dialog dismissed

              if (confirm) {
                await _authService.signOut();
                if (mounted) {
                  // Navigate back to the login screen and clear history
                  Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
                }
              }
            },
          ),
        ],
      ),

      // Dynamic page body
      body: _pages[_selectedIndex],

      // Bottom navigation bar (Reverted the fourth item to Resources)
      bottomNavigationBar: BottomNavigationBar(
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_month), label: 'Sessions'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'Chat'),
          // Resources is the fourth tab again
          BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Resources'), 
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: primaryPurple,
        unselectedItemColor: Colors.grey,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
      ),
    );
  }
}
