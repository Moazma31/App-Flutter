
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class MyApplicationsScreen extends StatefulWidget {
  const MyApplicationsScreen({super.key});

  @override
  State<MyApplicationsScreen> createState() =>
      _MyApplicationsScreenState();
}

class _MyApplicationsScreenState extends State<MyApplicationsScreen> {
  final LocalDatabase _database = LocalDatabase.instance;
  final FirestoreService _firestoreService = FirestoreService();

  List<Map<String, dynamic>> _applications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  Future<void> _loadApplications() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login first.');
      }

      // Sync online applications to local database.
      try {
        final onlineApplications =
        await _firestoreService.getStudentApplications();

        for (final application in onlineApplications) {
          final localApplication =
          Map<String, dynamic>.from(application);

          localApplication['applied_at'] =
              _convertTimestamp(localApplication['applied_at']);

          localApplication['updated_at'] =
              _convertTimestamp(localApplication['updated_at']);

          await _database.saveApplication(localApplication);
        }
      } catch (e) {
        debugPrint('Online application sync unavailable: $e');
      }

      // Load applications from local database.
      final db = await _database.database;

      final results = await db.rawQuery(
        '''
        SELECT
          a.id AS application_id,
          a.status,
          a.match_percentage,
          a.applied_at,
          i.title AS internship_title,
          i.company AS company_name,
          i.location
        FROM applications a
        LEFT JOIN internships i
          ON a.internship_id = i.id
        WHERE a.student_id = ?
        ORDER BY a.applied_at DESC
        ''',
        [user.uid],
      );

      if (!mounted) return;

      setState(() {
        _applications = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _convertTimestamp(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }

    if (value is DateTime) {
      return value.toIso8601String();
    }

    return value?.toString() ??
        DateTime.now().toIso8601String();
  }

  String _formatStatus(String status) {
    if (status.isEmpty) return 'Pending';

    return '${status[0].toUpperCase()}${status.substring(1)}';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'shortlisted':
      case 'accepted':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Not available';

    try {
      final date = DateTime.parse(value.toString());
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _buildApplicationCard(
      Map<String, dynamic> application,
      ) {
    final status =
        application['status']?.toString() ?? 'pending';

    final percentage =
        (application['match_percentage'] as num?)?.toDouble() ??
            0.0;

    final progress = (percentage / 100).clamp(0.0, 1.0);

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.work_outline,
                  color: Color(0xFF2563EB),
                  size: 27,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    application['internship_title']?.toString() ??
                        'Internship',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              application['company_name']?.toString() ??
                  'Company',
              style: const TextStyle(
                color: Colors.blueGrey,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Location: ${application['location'] ?? 'Not specified'}',
            ),
            const Divider(height: 25),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'CV Match',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${percentage.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: Color(0xFF2563EB),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              color: Colors.green,
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: Colors.blueGrey,
                ),
                const SizedBox(width: 7),
                Text(
                  'Applied: ${_formatDate(application['applied_at'])}',
                ),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                const Text(
                  'Application Status: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _formatStatus(status),
                    style: TextStyle(
                      color: _statusColor(status),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Applications'),
        actions: [
          IconButton(
            onPressed: _loadApplications,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : _applications.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.description_outlined,
              size: 65,
              color: Colors.blueGrey,
            ),
            SizedBox(height: 12),
            Text(
              'You have not applied to any internships yet.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: _loadApplications,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Total Applications: ${_applications.length}',
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            ..._applications.map(_buildApplicationCard),
          ],
        ),
      ),
    );
  }
}
