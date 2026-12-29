import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class ManageApplicationsScreen extends StatefulWidget {
  const ManageApplicationsScreen({super.key});
  @override
  State<ManageApplicationsScreen> createState() => _ApplicationsState();
}

class _ApplicationsState extends State<ManageApplicationsScreen> {
  final LocalDatabase _database = LocalDatabase.instance;
  final FirestoreService _service = FirestoreService();
  final List<String> _filters = [
    'all',
    'pending',
    'shortlisted',
    'accepted',
    'rejected',
  ];
  List<Map<String, dynamic>> _applications = [];
  String _filter = 'all';
  String _search = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first.');
      List<Map<String, dynamic>> list;
      try {
        list = await _service.getRecruiterApplications();
        for (final a in list) {
          await _database.saveApplication({
            for (final key in [
              'id',
              'student_id',
              'internship_id',
              'status',
              'match_percentage',
              'applied_at',
              'updated_at'
            ])
              key: a[key]
          });
        }
      } catch (e) {
        debugPrint('Online applications unavailable: $e');
        final db = await _database.database;
        list = await db.rawQuery('''
          SELECT a.*, i.title AS internship_title,
            i.company AS internship_company
          FROM applications a
          INNER JOIN internships i ON a.internship_id = i.id
          WHERE i.recruiter_id = ?
          ORDER BY a.applied_at DESC
        ''', [user.uid]);
      }
      if (!mounted) return;
      setState(() {
        _applications = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _message(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _changeStatus(String id, String status) async {
    try {
      await _service.updateApplicationStatus(
          applicationId: id, status: status);
      await _database.updateApplicationStatus(id, status);
      await _load();
      _message('Application status updated successfully.');
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  String _cap(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

  String _name(Map<String, dynamic> a) =>
      a['student_name']?.toString() ?? 'Student Applicant';

  String _date(dynamic value) {
    final d = DateTime.tryParse('$value');
    if (d == null) return 'Not available';
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget _card(Map<String, dynamic> a) {
    final status = _filters.contains(a['status']) ? '${a['status']}' : 'pending';
    final match = (a['match_percentage'] as num?)?.toDouble() ?? 0;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const CircleAvatar(child: Icon(Icons.person_outline)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_name(a),
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold)),
              ),
              Chip(label: Text(_cap(status))),
            ]),
            const Divider(height: 25),
            Text('${a['internship_title'] ?? 'Internship'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${a['internship_company'] ?? 'Company'}',
                style: const TextStyle(color: Colors.blueGrey)),
            const SizedBox(height: 14),
            Text('CV Match: ${match.toStringAsFixed(0)}%'),
            const SizedBox(height: 7),
            LinearProgressIndicator(
              value: (match / 100).clamp(0.0, 1.0),
              minHeight: 7,
              color: Colors.green,
            ),
            const SizedBox(height: 14),
            Text('Applied: ${_date(a['applied_at'])}'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: ValueKey('${a['id']}$status'),
              initialValue: status,
              decoration: const InputDecoration(
                labelText: 'Manage Status',
                border: OutlineInputBorder(),
              ),
              items: _filters
                  .skip(1)
                  .map((f) =>
                  DropdownMenuItem(value: f, child: Text(_cap(f))))
                  .toList(),
              onChanged: (value) {
                if (value != null && value != status) {
                  _changeStatus('${a['id']}', value);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _applications.where((a) {
      final text = '${_name(a)} ${a['internship_title']} '
          '${a['internship_company']}'
          .toLowerCase();
      return (_filter == 'all' || a['status'] == _filter) &&
          text.contains(_search);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Applications'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            onChanged: (v) =>
                setState(() => _search = v.toLowerCase().trim()),
            decoration: const InputDecoration(
              hintText: 'Search student or internship...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: _filters
                .map((f) => ChoiceChip(
              label: Text(_cap(f)),
              selected: _filter == f,
              onSelected: (_) => setState(() => _filter = f),
            ))
                .toList(),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            const Center(child: Text('No applications found.')),
          ...shown.map(_card),
        ],
      ),
    );
  }
}