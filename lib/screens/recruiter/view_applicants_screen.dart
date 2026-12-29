
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class ViewApplicantsScreen extends StatefulWidget {
  const ViewApplicantsScreen({super.key});

  @override
  State<ViewApplicantsScreen> createState() =>
      _ViewApplicantsScreenState();
}

class _ViewApplicantsScreenState extends State<ViewApplicantsScreen> {
  final LocalDatabase _database = LocalDatabase.instance;
  final FirestoreService _firestoreService = FirestoreService();

  List<Map<String, dynamic>> _applicants = [];
  bool _isLoading = true;

  final List<String> _statuses = [
    'pending',
    'shortlisted',
    'rejected',
    'accepted',
  ];

  @override
  void initState() {
    super.initState();
    _loadApplicants();
  }

  Future<void> _loadApplicants() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login first.');
      }

      try {
        final onlineApplicants =
        await _firestoreService.getRecruiterApplications();

        final results = <Map<String, dynamic>>[];

        for (final applicant in onlineApplicants) {
          final item = Map<String, dynamic>.from(applicant);

          item['application_id'] = item['id'];

          final appliedAt = item['applied_at'];
          if (appliedAt is Timestamp) {
            item['applied_at'] =
                appliedAt.toDate().toIso8601String();
          }

          final updatedAt = item['updated_at'];
          if (updatedAt is Timestamp) {
            item['updated_at'] =
                updatedAt.toDate().toIso8601String();
          }

          await _database.saveApplication({
            'id': item['id'],
            'student_id': item['student_id'],
            'internship_id': item['internship_id'],
            'status': item['status'] ?? 'pending',
            'match_percentage': item['match_percentage'] ?? 0,
            'applied_at': item['applied_at'],
            'updated_at': item['updated_at'] ??
                DateTime.now().toIso8601String(),
          });

          results.add(item);
        }

        if (!mounted) return;

        setState(() {
          _applicants = results;
          _isLoading = false;
        });

        return;
      } catch (_) {
        // Use local SQLite data if online loading fails.
      }

      final db = await _database.database;

      final results = await db.rawQuery(
        '''
        SELECT
          a.id AS application_id,
          a.student_id,
          a.status,
          a.match_percentage,
          a.applied_at,
          i.title AS internship_title,
          i.company AS company_name
        FROM applications a
        INNER JOIN internships i
          ON a.internship_id = i.id
        WHERE i.recruiter_id = ?
        ORDER BY a.applied_at DESC
        ''',
        [user.uid],
      );

      if (!mounted) return;

      setState(() {
        _applicants = results;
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

  Future<void> _updateStatus(
      String applicationId,
      String newStatus,
      ) async {
    try {
      await _firestoreService.updateApplicationStatus(
        applicationId: applicationId,
        status: newStatus,
      );

      final db = await _database.database;

      await db.update(
        'applications',
        {
          'status': newStatus,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [applicationId],
      );

      await _loadApplicants();

      if (!mounted) return;

      _showMessage(
        'Application status updated to ${_formatStatus(newStatus)}.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _formatStatus(String status) {
    if (status.isEmpty) return 'Pending';

    return status[0].toUpperCase() + status.substring(1);
  }

  String _formatDate(dynamic date) {
    if (date == null || date.toString().isEmpty) {
      return 'Not available';
    }

    try {
      final parsedDate = DateTime.parse(date.toString());

      return '${parsedDate.day}/${parsedDate.month}/${parsedDate.year}';
    } catch (_) {
      return date.toString();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('View Applicants'),
        actions: [
          IconButton(
            onPressed: _loadApplicants,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_applicants.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadApplicants,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 150),
            Icon(
              Icons.people_outline,
              size: 65,
              color: Colors.blueGrey,
            ),
            SizedBox(height: 15),
            Center(
              child: Text(
                'No applicants found yet.',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadApplicants,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${_applicants.length} Applicants',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          ..._applicants.map(_buildApplicantCard),
        ],
      ),
    );
  }

  Widget _buildApplicantCard(Map<String, dynamic> applicant) {
    final status = applicant['status']?.toString() ?? 'pending';

    final percentage =
        (applicant['match_percentage'] as num?)?.toDouble() ?? 0;

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFE8F0FF),
                  child: Icon(
                    Icons.person_outline,
                    color: Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Student Applicant',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'ID: ${applicant['student_id']}',
                        style: const TextStyle(
                          color: Colors.blueGrey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 25),
            Text(
              applicant['internship_title']?.toString() ?? 'Internship',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              applicant['internship_company']?.toString() ??
                  applicant['company_name']?.toString() ??
                  'Company',
              style: const TextStyle(color: Colors.blueGrey),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'CV Match Percentage',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${percentage.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2563EB),
                    fontSize: 17,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (percentage / 100).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              color: Colors.green,
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 17,
                  color: Colors.blueGrey,
                ),
                const SizedBox(width: 7),
                Text(
                  'Applied: ${_formatDate(applicant['applied_at'])}',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'Status: ',
                  style: TextStyle(fontWeight: FontWeight.w600),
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
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue:
              _statuses.contains(status) ? status : 'pending',
              decoration: const InputDecoration(
                labelText: 'Update Application Status',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: _statuses.map((item) {
                return DropdownMenuItem(
                  value: item,
                  child: Text(_formatStatus(item)),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null && value != status) {
                  _updateStatus(
                    applicant['application_id']?.toString() ??
                        applicant['id'].toString(),
                    value,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
