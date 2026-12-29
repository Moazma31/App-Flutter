
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/database/local_database.dart';

class AtsHistoryScreen extends StatefulWidget {
  const AtsHistoryScreen({super.key});

  @override
  State<AtsHistoryScreen> createState() => _AtsHistoryScreenState();
}

class _AtsHistoryScreenState extends State<AtsHistoryScreen> {
  final LocalDatabase _database = LocalDatabase.instance;

  List<Map<String, dynamic>> _history = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() => _loading = false);
      return;
    }

    try {
      final records = await _database.getResumeHistory(user.uid);

      if (!mounted) return;

      setState(() {
        _history = records;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading history: $e')),
      );
    }
  }

  Map<String, dynamic> _getAnalysis(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return {};
    }

    try {
      final decoded = jsonDecode(value.toString());

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      return {};
    } catch (_) {
      return {};
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    try {
      return DateTime.parse(value.toString())
          .toLocal()
          .toString()
          .substring(0, 16);
    } catch (_) {
      return value.toString();
    }
  }

  Widget _section(String title, List<dynamic> items, IconData icon,
      Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 15),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('No information available.'),
          ),
        ...items.map(
              (item) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: color),
            title: Text(item.toString()),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ATS Analysis History'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _history.isEmpty
          ? const Center(
        child: Text('No ATS history available.'),
      )
          : RefreshIndicator(
        onRefresh: _loadHistory,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _history.length,
          itemBuilder: (context, index) {
            final resume = _history[index];
            final analysis =
            _getAnalysis(resume['analysis']);

            final score =
                (resume['ats_score'] as num?)?.toDouble() ?? 0;

            final skills =
            analysis['detectedSkills'] is Map
                ? (analysis['detectedSkills'] as Map)
                .entries
                .map((e) => '${e.key}: ${(e.value as List).join(', ')}')
                .toList()
                : <String>[];

            final strengths =
                (analysis['strengths'] as List?) ?? [];

            final mistakes =
                (analysis['mistakes'] as List?) ?? [];

            final suggestions =
                (analysis['suggestions'] as List?) ?? [];

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: ExpansionTile(
                leading: const Icon(
                  Icons.auto_awesome,
                  color: Colors.deepPurple,
                ),
                title: Text(
                  resume['file_name']?.toString() ??
                      'Resume',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'ATS Score: ${score.toStringAsFixed(1)}%  •  ${_formatDate(resume['uploaded_at'])}',
                ),
                childrenPadding:
                const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  _section(
                    'Detected Skills',
                    skills,
                    Icons.code,
                    Colors.blue,
                  ),
                  _section(
                    'Strengths',
                    strengths,
                    Icons.check_circle_outline,
                    Colors.green,
                  ),
                  _section(
                    'Mistakes',
                    mistakes,
                    Icons.error_outline,
                    Colors.red,
                  ),
                  _section(
                    'Suggestions',
                    suggestions,
                    Icons.lightbulb_outline,
                    Colors.orange,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
