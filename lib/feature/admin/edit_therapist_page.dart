import 'package:flutter/material.dart';
import 'package:serenityspace/feature/auth/auth_service.dart';

class EditTherapistPage extends StatefulWidget {
  final String therapistUid;
  final Map<String, dynamic> initialData;

  const EditTherapistPage({
    super.key,
    required this.therapistUid,
    required this.initialData,
  });

  @override
  State<EditTherapistPage> createState() => _EditTherapistPageState();
}

class _EditTherapistPageState extends State<EditTherapistPage> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  late final TextEditingController _nameController;
  late final TextEditingController _specializationsController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _approachController;
  late final TextEditingController _issuesController;
  late final TextEditingController _qualificationsController;
  late final TextEditingController _languagesController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialData['name'] ?? '');
    _imageUrlController = TextEditingController(text: widget.initialData['imageUrl'] ?? '');
    _specializationsController = TextEditingController(
      text: _formatInitialData(widget.initialData['specializations']),
    );
    _approachController = TextEditingController(text: widget.initialData['approach'] ?? '');
    _issuesController = TextEditingController(
      text: _formatInitialData(widget.initialData['issues']),
    );
    _qualificationsController = TextEditingController(
      text: _formatInitialData(widget.initialData['qualifications']),
    );
    _languagesController = TextEditingController(
      text: _formatInitialData(widget.initialData['languages']),
    );
  }

  String _formatInitialData(dynamic data) {
    if (data is List) {
      return data.cast<String>().join(', ');
    } else if (data is String) {
      return data;
    }
    return '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _imageUrlController.dispose();
    _specializationsController.dispose();
    _approachController.dispose();
    _issuesController.dispose();
    _qualificationsController.dispose();
    _languagesController.dispose();
    super.dispose();
  }

  Future<void> _updateTherapist() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });
      try {
        final Map<String, dynamic> updatedData = {
          'name': _nameController.text.trim(),
          'imageUrl': _imageUrlController.text.trim(),
          'specializations': _specializationsController.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList(),
          'approach': _approachController.text.trim(),
          'issues': _issuesController.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList(),
          'qualifications': _qualificationsController.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList(),
          'languages': _languagesController.text
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList(),
        };

        await _authService.updateTherapistDetails(
          widget.therapistUid,
          updatedData,
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Therapist updated successfully!')),
        );
        Navigator.of(context).pop();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update therapist: $e')),
        );
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5F9), // Light purple-gray background
      appBar: AppBar(
        title: const Text('Edit Therapist'),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    _buildTextFormField(
                      controller: _nameController,
                      label: 'Name',
                      validator: (value) => value!.isEmpty ? 'Please enter a name' : null,
                    ),
                    _buildTextFormField(
                      controller: _imageUrlController,
                      label: 'Image URL',
                    ),
                    _buildTextFormField(
                      controller: _specializationsController,
                      label: 'Specializations (comma-separated)',
                    ),
                    _buildTextFormField(
                      controller: _approachController,
                      label: 'Approach',
                    ),
                    _buildTextFormField(
                      controller: _issuesController,
                      label: 'Issues (comma-separated)',
                    ),
                    _buildTextFormField(
                      controller: _qualificationsController,
                      label: 'Qualifications (comma-separated)',
                    ),
                    _buildTextFormField(
                      controller: _languagesController,
                      label: 'Languages (comma-separated)',
                    ),
                    const SizedBox(height: 24),
                    _isLoading
                        ? const CircularProgressIndicator()
                        : ElevatedButton(
                            onPressed: _updateTherapist,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF673AB7),
                              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                            ),
                            child: const Text('Save Changes', style: TextStyle(color: Colors.white)),
                          ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black54),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF673AB7), width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF673AB7), width: 2.5),
          ),
        ),
        validator: validator,
      ),
    );
  }
}
