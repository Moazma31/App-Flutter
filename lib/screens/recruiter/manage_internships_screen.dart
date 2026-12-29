import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class ManageInternshipsScreen extends StatefulWidget {
  const ManageInternshipsScreen({super.key});
  @override
  State<ManageInternshipsScreen> createState() => _ManageState();
}

class _ManageState extends State<ManageInternshipsScreen> {
  final LocalDatabase _database = LocalDatabase.instance;
  final FirestoreService _service = FirestoreService();
  List<Map<String, dynamic>> _internships = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _isActive(dynamic v) =>
      v == null || v == true || v == 1 || v.toString() == 'true';

  String _date(dynamic value) {
    final d = DateTime.tryParse('$value');
    if (d == null) return 'Not specified';
    return '${d.day}/${d.month}/${d.year}';
  }

  Future<void> _load() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('Please login first.');
      var list = <Map<String, dynamic>>[];
      try {
        for (final i in await _service.getOnlineInternships()) {
          if (i['recruiter_id'] != user.uid) continue;
          final item = Map<String, dynamic>.from(i);
          if (item['created_at'] is Timestamp) {
            item['created_at'] =
                (item['created_at'] as Timestamp).toDate().toIso8601String();
          }
          item['is_active'] = _isActive(item['is_active']) ? 1 : 0;
          await _database.saveInternship(item);
          list.add(item);
        }
      } catch (_) {
        // Offline: phone mein save data use karo
        list = (await _database.getAllInternships())
            .where((i) => i['recruiter_id'] == user.uid)
            .toList();
      }
      if (!mounted) return;
      setState(() {
        _internships = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _message(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deactivate(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate Internship'),
        content: const Text('Are you sure you want to deactivate it?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Deactivate')),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await _database.updateInternship(id, {'is_active': 0});
      try {
        await FirebaseFirestore.instance
            .collection('internships')
            .doc(id)
            .update({'is_active': false});
        _message('Internship deactivated successfully.');
      } catch (_) {
        await _database.addToSyncQueue({
          'collection_name': 'internships',
          'document_id': id,
          'operation': 'update',
          'payload': jsonEncode({'is_active': false}),
          'created_at': DateTime.now().toIso8601String(),
        });
        _message('Saved locally. It will sync when internet returns.');
      }
      await _load();
    } catch (e) {
      _message(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Widget _row(IconData icon, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [
      Icon(icon, size: 18, color: Colors.blueGrey),
      const SizedBox(width: 8),
      Expanded(child: Text(value)),
    ]),
  );

  Widget _card(Map<String, dynamic> i) {
    final skills = '${i['required_skills'] ?? ''}'
        .replaceAll(RegExp(r'[\[\]"]'), '');
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 15),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${i['title'] ?? 'Internship'}',
                style:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('${i['company'] ?? 'Company'}',
                style: const TextStyle(color: Colors.blueGrey)),
            const Divider(height: 25),
            _row(Icons.location_on_outlined,
                '${i['location'] ?? 'Not specified'}'),
            _row(Icons.code, skills.isEmpty ? 'No skills specified' : skills),
            _row(Icons.calendar_today_outlined,
                'Deadline: ${_date(i['deadline'])}'),
            Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 18),
                const Text(' Active', style: TextStyle(color: Colors.green)),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => _deactivate('${i['id']}'),
                  icon: const Icon(Icons.pause_circle_outline),
                  label: const Text('Deactivate'),
                  style:
                  OutlinedButton.styleFrom(foregroundColor: Colors.red),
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
    final active =
    _internships.where((i) => _isActive(i['is_active'])).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Internships'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : active.isEmpty
          ? const Center(child: Text('No active internships yet.'))
          : ListView(
        padding: const EdgeInsets.all(16),
        children: active.map(_card).toList(),
      ),
    );
  }
}