
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import 'package:career_pipeline/database/local_database.dart';

class ResumeHistoryScreen extends StatefulWidget {
  const ResumeHistoryScreen({super.key});

  @override
  State<ResumeHistoryScreen> createState() =>
      _ResumeHistoryScreenState();
}

class _ResumeHistoryScreenState
    extends State<ResumeHistoryScreen> {
  final LocalDatabase _database = LocalDatabase.instance;

  List<Map<String, dynamic>> _resumes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    try {
      final data = await _database.getResumeHistory(user.uid);

      if (mounted) {
        setState(() {
          _resumes = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load history: $e')),
        );
      }
    }
  }

  String _formatDate(dynamic date) {
    if (date == null || date.toString().isEmpty) {
      return 'Date unavailable';
    }

    try {
      return DateFormat('dd MMM yyyy, hh:mm a')
          .format(DateTime.parse(date.toString()).toLocal());
    } catch (_) {
      return date.toString();
    }
  }

  Future<void> _deleteResume(
      String resumeId,
      String fileName,
      ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Resume?'),
        content: Text('Delete "$fileName" from history?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _database.deleteResume(resumeId);
      await _loadHistory();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resume history deleted')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resume History'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _resumes.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.history,
              size: 65,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            const Text(
              'No Resume History Yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text('Your uploaded CVs will appear here.'),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              onPressed: _loadHistory,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: _loadHistory,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _resumes.length,
          itemBuilder: (context, index) {
            final resume = _resumes[index];

            final fileName =
                resume['file_name']?.toString() ?? 'Resume.pdf';

            final score =
                (resume['ats_score'] as num?)?.toDouble() ?? 0;

            final resumeId = resume['id']?.toString() ?? '';

            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.picture_as_pdf,
                          color: Colors.red,
                          size: 35,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            fileName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete from history',
                          onPressed: resumeId.isEmpty
                              ? null
                              : () => _deleteResume(
                            resumeId,
                            fileName,
                          ),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            _formatDate(resume['uploaded_at']),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'ATS Score',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${score.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: score >= 70
                                ? Colors.green
                                : Colors.orange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value: (score / 100).clamp(0.0, 1.0),
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
