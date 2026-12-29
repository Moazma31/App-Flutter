
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class PostInternshipScreen extends StatefulWidget {
  const PostInternshipScreen({super.key});

  @override
  State<PostInternshipScreen> createState() =>
      _PostInternshipScreenState();
}

class _PostInternshipScreenState extends State<PostInternshipScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _companyController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _skillsController = TextEditingController();
  final _locationController = TextEditingController();

  final LocalDatabase _database = LocalDatabase.instance;
  final FirestoreService _firestoreService = FirestoreService();

  DateTime? _deadline;
  bool _isLoading = false;

  Future<void> _selectDeadline() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (selectedDate != null) {
      setState(() {
        _deadline = selectedDate;
      });
    }
  }

  Future<void> _postInternship() async {
    if (!_formKey.currentState!.validate()) return;

    if (_deadline == null) {
      _showMessage('Please select an application deadline.');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please login first.');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final internshipId =
        '${user.uid}_${DateTime.now().millisecondsSinceEpoch}';

    final now = DateTime.now().toIso8601String();

    final skills = _skillsController.text
        .split(',')
        .map((skill) => skill.trim())
        .where((skill) => skill.isNotEmpty)
        .toSet()
        .toList();

    final internship = {
      'id': internshipId,
      'recruiter_id': user.uid,
      'title': _titleController.text.trim(),
      'company': _companyController.text.trim(),
      'description': _descriptionController.text.trim(),
      'required_skills': jsonEncode(skills),
      'location': _locationController.text.trim(),
      'deadline': _deadline!.toIso8601String(),
      'is_active': 1,
      'created_at': now,
    };

    try {
      // Save internship locally first.
      await _database.saveInternship(internship);

      try {
        // Publish the same internship to Firestore.
        await _firestoreService.publishInternship(internship);

        if (!mounted) return;

        _showMessage('Internship posted successfully online!');

        Navigator.pop(context);
      } catch (e) {
        if (!mounted) return;

        _showMessage(
          'Saved locally, but online publishing failed. '
              'Please check your internet and try again.',
        );
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Could not save internship: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _companyController.dispose();
    _descriptionController.dispose();
    _skillsController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Post Internship'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Internship Details',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 22),

                _buildField(
                  controller: _titleController,
                  label: 'Internship Title',
                  icon: Icons.work_outline,
                ),

                _buildField(
                  controller: _companyController,
                  label: 'Company Name',
                  icon: Icons.business,
                ),

                _buildField(
                  controller: _descriptionController,
                  label: 'Description',
                  icon: Icons.description_outlined,
                  maxLines: 4,
                ),

                _buildField(
                  controller: _skillsController,
                  label: 'Required Skills',
                  icon: Icons.code,
                  hint: 'Flutter, Dart, Firebase',
                ),

                _buildField(
                  controller: _locationController,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                ),

                const SizedBox(height: 12),

                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _selectDeadline,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    _deadline == null
                        ? 'Select Application Deadline'
                        : 'Deadline: ${_deadline!.day}/${_deadline!.month}/${_deadline!.year}',
                  ),
                ),

                const SizedBox(height: 25),

                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _postInternship,
                    child: _isLoading
                        ? const CircularProgressIndicator()
                        : const Text('Post Internship'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon),
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Please enter $label.';
          }
          return null;
        },
      ),
    );
  }
}
