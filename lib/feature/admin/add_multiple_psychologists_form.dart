import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';

// --- Theme/Color Constants (For UI consistency) ---
const Color primaryPurple = Color(0xFF673AB7);

class AddMultiplePsychologistsForm extends StatefulWidget {
  const AddMultiplePsychologistsForm({super.key});

  @override
  State<AddMultiplePsychologistsForm> createState() => _AddMultiplePsychologistsFormState();
}

class _AddMultiplePsychologistsFormState extends State<AddMultiplePsychologistsForm> {
  final TextEditingController _jsonController = TextEditingController();
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  // Helper to ensure critical fields needed by AuthService are present
  List<Map<String, dynamic>> _prepareDataForBulk(List<Map<String, dynamic>> rawList) {
    // NOTE: In a real app, the admin should provide email and password for each user.
    // We auto-inject a placeholder password if one isn't found for demonstration.
    return rawList.map((data) {
      // Ensure password exists for Firebase Auth creation
      if (!data.containsKey('password')) {
        data['password'] = 'defaultpassword123'; 
      }
      // Ensure email exists for Firebase Auth
      if (!data.containsKey('email') || (data['email'] as String).isEmpty) {
         throw Exception("All entries must contain a valid 'email' field.");
      }
      // Ensure name exists
      if (!data.containsKey('name')) {
        data['name'] = 'Dr. Placeholder';
      }
      return data;
    }).toList();
  }

  Future<void> _addPsychologistsInBulk() async {
    if (_jsonController.text.trim().isEmpty) {
       ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please paste the therapist JSON data.')),
      );
      return;
    }
    
    setState(() {
      _isLoading = true;
    });

    try {
      // 1. Decode and Cast
      final List<dynamic> rawData = json.decode(_jsonController.text);
      final List<Map<String, dynamic>> rawTherapistsData = rawData.cast<Map<String, dynamic>>();
      
      // 2. Prepare data (auto-inject password/check mandatory fields)
      final List<Map<String, dynamic>> preparedData = _prepareDataForBulk(rawTherapistsData);

      // 3. Call Service (This uses the dual-write logic in AuthService)
      await _authService.addPsychologistsInBulk(preparedData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${preparedData.length} psychologists added successfully!')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      // Catch JSON parsing errors or service errors
      if (mounted) {
        String message = e is FormatException ? 'Invalid JSON format. Check brackets and commas.' : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add psychologists: $message')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Multiple Psychologists', style: TextStyle(color: primaryPurple)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: primaryPurple),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text(
              'Paste a JSON array of therapist data below (must include email and password for each entry):',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TextFormField(
                controller: _jsonController,
                maxLines: null,
                expands: true,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: 'e.g., [{"name": "Jane Doe", "email": "jdoe@app.com", "password": "temp123", "specializations": ["CBT"]}]',
                  alignLabelWithHint: true,
                ),
                textAlignVertical: TextAlignVertical.top,
              ),
            ),
            const SizedBox(height: 24),
            _isLoading
                ? const CircularProgressIndicator(color: primaryPurple)
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _addPsychologistsInBulk,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryPurple,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: const Text('Add Psychologists', style: TextStyle(color: Colors.white, fontSize: 18)),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}