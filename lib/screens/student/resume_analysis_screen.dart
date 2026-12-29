import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/services/ats_service.dart';

class ResumeAnalysisScreen extends StatefulWidget {
  const ResumeAnalysisScreen({super.key});

  @override
  State<ResumeAnalysisScreen> createState() => _ResumeAnalysisScreenState();
}

class _ResumeAnalysisScreenState extends State<ResumeAnalysisScreen> {
  final AtsService _atsService = AtsService();

  Map<String, dynamic>? _result;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _analyzeResume();
  }

  Future<void> _analyzeResume() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      setState(() {
        _error = 'Please login first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await _atsService.analyzeLatestResume(user.uid);

      if (!mounted) return;

      setState(() {
        _result = result;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = _result?['atsScore'] as int? ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resume Analysis'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _analyzeResume,
            icon: const Icon(Icons.refresh),
            tooltip: 'Analyze again',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.description_outlined,
                size: 60,
                color: Colors.blueGrey,
              ),
              const SizedBox(height: 15),
              Text(
                _error!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _analyzeResume,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      )
          : _result == null
          ? const Center(
        child: Text('No analysis available.'),
      )
          : _buildResults(score),
    );
  }

  Widget _buildResults(int score) {
    final skills = _result!['detectedSkills'] as Map<String, dynamic>;

    final sections = _result!['sections'] as Map<String, dynamic>;

    final mistakes = (_result!['mistakes'] as List<dynamic>?) ?? [];

    final strengths = _result!['strengths'] as List<dynamic>;

    final suggestions = _result!['suggestions'] as List<dynamic>;

    final wordCount = _result!['wordCount'];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Text(
                    'Your Estimated ATS Score',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 145,
                    width: 145,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: score / 100,
                          strokeWidth: 12,
                          backgroundColor: Colors.grey.shade200,
                          color: const Color(0xFF2563EB),
                        ),
                        Center(
                          child: Text(
                            '$score/100',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    score >= 75
                        ? 'Strong Resume'
                        : score >= 50
                        ? 'Good Starting Point'
                        : 'Needs Improvement',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Extracted words: $wordCount',
                    style: const TextStyle(
                      color: Colors.blueGrey,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'AI estimate by Gemini, not a score from an employer ATS.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blueGrey,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 25),
          _sectionTitle('Detected Skills'),

          if (skills.isEmpty)
            const Text('No supported technical skills detected.'),

          ...skills.entries.map((entry) {
            final items = (entry.value as List<dynamic>)
                .map((item) => item.toString())
                .join(', ');

            return Card(
              child: ListTile(
                leading: const Icon(
                  Icons.code,
                  color: Color(0xFF2563EB),
                ),
                title: Text(entry.key),
                subtitle: Text(items),
              ),
            );
          }),

          const SizedBox(height: 20),
          _sectionTitle('CV Sections'),

          ...sections.entries.map((entry) {
            final isPresent = entry.value == true;

            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                isPresent ? Icons.check_circle : Icons.cancel_outlined,
                color: isPresent ? Colors.green : Colors.red,
              ),
              title: Text(entry.key),
              subtitle: Text(
                isPresent ? 'Detected' : 'Not detected',
              ),
            );
          }),

          const SizedBox(height: 20),
          _sectionTitle('Mistakes in CV'),

          if (mistakes.isEmpty) const Text('No mistakes found.'),

          ...mistakes.map(
                (item) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.error_outline,
                color: Colors.red,
              ),
              title: Text(item.toString()),
            ),
          ),

          const SizedBox(height: 20),
          _sectionTitle('Resume Strengths'),

          ...strengths.map(
                (item) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.check_circle_outline,
                color: Colors.green,
              ),
              title: Text(item.toString()),
            ),
          ),

          const SizedBox(height: 20),
          _sectionTitle('Improvement Suggestions'),

          ...suggestions.map(
                (item) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.lightbulb_outline,
                color: Colors.orange,
              ),
              title: Text(item.toString()),
            ),
          ),
        ],
      ),
    );
  }
}