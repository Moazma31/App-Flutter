import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class RecruiterStatisticsScreen extends StatefulWidget {
  const RecruiterStatisticsScreen({super.key});
  @override
  State<RecruiterStatisticsScreen> createState() => _StatsState();
}

class _StatsState extends State<RecruiterStatisticsScreen> {
  final FirestoreService _service = FirestoreService();
  bool _isLoading = true;
  int _internships = 0;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first.');
      final internships = await _service.getOnlineInternships();
      final applications = await _service.getRecruiterApplications();
      if (!mounted) return;
      setState(() {
        _internships =
            internships.where((i) => i['recruiter_id'] == user.uid).length;
        _applications = applications;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  int _count(String status) => _applications
      .where((a) => a['status']?.toString().toLowerCase() == status)
      .length;

  Widget _card(String title, int count, IconData icon, Color color) {
    return Card(
      color: Colors.white,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 8),
            Text('$count',
                style:
                const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.blueGrey, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recruiter Statistics'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : GridView.count(
        padding: const EdgeInsets.all(16),
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.95,
        children: [
          _card('Active Internships', _internships, Icons.work_outline,
              Colors.blue),
          _card('Total Applicants', _applications.length,
              Icons.people_outline, Colors.purple),
          _card('Pending', _count('pending'), Icons.hourglass_empty,
              Colors.orange),
          _card('Shortlisted', _count('shortlisted'),
              Icons.check_circle_outline, Colors.green),
          _card('Accepted', _count('accepted'), Icons.verified_outlined,
              Colors.teal),
          _card('Rejected', _count('rejected'), Icons.cancel_outlined,
              Colors.red),
        ],
      ),
    );
  }
}