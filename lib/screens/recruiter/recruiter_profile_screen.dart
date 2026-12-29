
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/services/auth_service.dart';

class RecruiterProfileScreen extends StatelessWidget {
  const RecruiterProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    try {
      await AuthService().signOut();

      if (!context.mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/',
            (route) => false,
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recruiter Profile'),
      ),
      body: user == null
          ? const Center(
        child: Text('Please login to view your profile.'),
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),
            const CircleAvatar(
              radius: 55,
              backgroundColor: Color(0xFFDCEAFE),
              child: Icon(
                Icons.business_center_outlined,
                size: 55,
                color: Color(0xFF2563EB),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              user.displayName?.isNotEmpty == true
                  ? user.displayName!
                  : 'Recruiter',
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Recruiter Account',
              style: TextStyle(
                color: Colors.blueGrey,
              ),
            ),
            const SizedBox(height: 30),
            _profileItem(
              icon: Icons.person_outline,
              title: 'Full Name',
              value: user.displayName ?? 'Not available',
            ),
            _profileItem(
              icon: Icons.email_outlined,
              title: 'Email Address',
              value: user.email ?? 'Not available',
            ),
            _profileItem(
              icon: Icons.verified_user_outlined,
              title: 'Account Role',
              value: 'Recruiter',
            ),
            _profileItem(
              icon: Icons.calendar_today_outlined,
              title: 'Account Created',
              value: user.metadata.creationTime == null
                  ? 'Not available'
                  : '${user.metadata.creationTime!.day}/'
                  '${user.metadata.creationTime!.month}/'
                  '${user.metadata.creationTime!.year}',
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => _logout(context),
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileItem({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          icon,
          color: const Color(0xFF2563EB),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            color: Colors.blueGrey,
          ),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}
