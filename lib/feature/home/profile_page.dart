import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serenityspace/feature/auth/user_profile_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final UserProfileService _userProfileService = UserProfileService();
  DocumentSnapshot? _userProfile;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dateOfBirthController = TextEditingController();
  String? _genderValue;
  bool _isEditing = false;
  bool _isLoading = true;
  final List<String> _profileIcons = ['😊', '🧘‍♀️', '✨', '🍃', '🌸', '🕊️'];
  String? _selectedProfileIcon;
  final List<String> _genderOptions = ['Male', 'Female', 'Non-binary', 'Prefer not to say'];

  @override
  void initState() {
    super.initState();
    _fetchUserProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dateOfBirthController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserProfile() async {
    try {
      final profile = await _userProfileService.getUserProfile();
      if (mounted) {
        setState(() {
          _userProfile = profile;
          final userData = profile?.data() as Map<String, dynamic>?;
          if (userData != null) {
            _nameController.text = userData['name'] ?? '';
            _genderValue = userData['gender'];
            _dateOfBirthController.text = userData['dateOfBirth'] != null
                ? DateFormat.yMMMd().format((userData['dateOfBirth'] as Timestamp).toDate())
                : '';
            _selectedProfileIcon = userData['profileIcon'];
          }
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load profile data.')),
      );
    }
  }

  Future<void> _updateProfile() async {
    if (_formKey.currentState!.validate()) {
      if (_genderValue == null || _genderValue!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select your gender')),
        );
        return;
      }
      setState(() {
        _isLoading = true;
      });
      final dateOfBirth = DateFormat.yMMMd().parse(_dateOfBirthController.text);
      try {
        await _userProfileService.updateUserProfile(
          FirebaseAuth.instance.currentUser!.uid,
          name: _nameController.text,
          dateOfBirth: dateOfBirth,
          gender: _genderValue!, // now safely asserted non-null
          profileIcon: _selectedProfileIcon,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated successfully!')),
          );
          setState(() {
            _isEditing = false;
            _isLoading = false;
          });
          _fetchUserProfile();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to update profile.')),
          );
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  Future<void> _selectDateOfBirth(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirthController.text.isNotEmpty
          ? DateFormat.yMMMd().parse(_dateOfBirthController.text)
          : DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF673AB7),
              onPrimary: Colors.white,
              onSurface: Colors.black87,
            ),
            dialogBackgroundColor: Colors.white,
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      _dateOfBirthController.text = DateFormat.yMMMd().format(picked);
    }
  }

  void _showIconSelectionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25.0)),
          ),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose a Profile Icon',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  childAspectRatio: 1.0,
                  crossAxisSpacing: 15.0,
                  mainAxisSpacing: 15.0,
                ),
                itemCount: _profileIcons.length,
                itemBuilder: (context, index) {
                  final icon = _profileIcons[index];
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedProfileIcon = icon;
                      });
                      Navigator.pop(context);
                      if (_isEditing) {
                        _updateProfile();
                      }
                    },
                    child: CircleAvatar(
                      backgroundColor: const Color(0xFFC0A6F4).withOpacity(0.5),
                      radius: 30,
                      child: Text(
                        icon,
                        style: const TextStyle(fontSize: 30),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoCard(String label, Widget child) {
    return Card(
      color: const Color(0xFFF0E5F7),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF673AB7),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            child,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F5F7),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF673AB7))),
      );
    }
    final userData = _userProfile?.data() as Map<String, dynamic>?;
    final userEmail = FirebaseAuth.instance.currentUser?.email ?? 'No email';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: const Color(0xFFF5F5F7),
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_isEditing ? Icons.close : Icons.edit),
            color: const Color(0xFF673AB7),
            onPressed: () {
              if (_isEditing) {
                _fetchUserProfile();
              }
              setState(() {
                _isEditing = !_isEditing;
              });
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: _isEditing ? _showIconSelectionSheet : null,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircleAvatar(
                        radius: 60,
                        backgroundColor: const Color(0xFFC0A6F4),
                        child: Text(
                          _selectedProfileIcon ??
                              userData?['name']?.substring(0, 1).toUpperCase() ??
                              '',
                          style: const TextStyle(fontSize: 40, color: Colors.white),
                        ),
                      ),
                      if (_isEditing)
                        const Positioned(
                          bottom: 0,
                          right: 0,
                          child: CircleAvatar(
                            backgroundColor: Color(0xFF673AB7),
                            radius: 18,
                            child: Icon(Icons.edit, color: Colors.white, size: 18),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  userEmail,
                  style: const TextStyle(fontSize: 18, color: Colors.black54),
                ),
                const SizedBox(height: 40),
                _buildInfoCard(
                  'Name',
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                    ),
                    readOnly: !_isEditing,
                    validator: (value) =>
                        _isEditing && (value == null || value.isEmpty) ? 'Please enter your name' : null,
                  ),
                ),
                const SizedBox(height: 20),
                _buildInfoCard(
                  'Date of Birth',
                  TextFormField(
                    controller: _dateOfBirthController,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                    ),
                    readOnly: true,
                    onTap: _isEditing ? () => _selectDateOfBirth(context) : null,
                    validator: (value) =>
                        _isEditing && (value == null || value.isEmpty) ? 'Please select your date of birth' : null,
                  ),
                ),
                const SizedBox(height: 20),
                _buildInfoCard(
                  'Gender',
                  DropdownButtonFormField<String>(
                    value: _genderValue,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                    ),
                    items: _genderOptions.map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: _isEditing
                        ? (String? newValue) {
                            setState(() {
                              _genderValue = newValue;
                            });
                          }
                        : null,
                    validator: (value) =>
                        _isEditing && (value == null || value.isEmpty) ? 'Please select your gender' : null,
                  ),
                ),
                const SizedBox(height: 40),
                if (_isEditing)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _updateProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF673AB7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: const Text(
                        'Save Changes',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
