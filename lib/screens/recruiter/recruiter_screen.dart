import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/services/auth_service.dart';
import 'package:career_pipeline/screens/recruiter/post_internship_screen.dart';
import 'package:career_pipeline/screens/recruiter/manage_internships_screen.dart';
import 'package:career_pipeline/screens/recruiter/view_applicants_screen.dart';
import 'package:career_pipeline/screens/recruiter/manage_applications_screen.dart';
import 'package:career_pipeline/screens/recruiter/recruiter_notifications_screen.dart';
import 'package:career_pipeline/screens/recruiter/recruiter_profile_screen.dart';
import 'package:career_pipeline/screens/recruiter/recruiter_statistics_screen.dart';

class RecruiterScreen extends StatelessWidget {
  const RecruiterScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await AuthService().signOut();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  Widget _card(BuildContext context, IconData icon, Color color, String title,
      String description, Widget screen) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 13),
      child: ListTile(
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => screen)),
        contentPadding: const EdgeInsets.all(15),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(description),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recruiter Dashboard'),
        actions: [
          IconButton(
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Welcome, ${user?.displayName ?? 'Recruiter'}!',
                style:
                const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
            Text(user?.email ?? '',
                style: const TextStyle(color: Colors.blueGrey)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF7C3AED)]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Find The Right Talent\nPost internships and meet students.',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  Image.asset('assets/images/recruiter.png', height: 110),
                ],
              ),
            ),
            const SizedBox(height: 25),
            const Text('Recruiter Tools',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            _card(context, Icons.add_business_rounded, Colors.blue, 'Post Internship',
                'Publish a new opportunity.', const PostInternshipScreen()),
            _card(context, Icons.work_rounded, Colors.teal, 'Manage Internships',
                'View and manage your internships.', const ManageInternshipsScreen()),
            _card(context, Icons.groups_rounded, Colors.purple, 'View Applicants',
                'Review students who applied.', const ViewApplicantsScreen()),
            _card(context, Icons.fact_check_rounded, Colors.green, 'Manage Applications',
                'Shortlist, accept or reject.', const ManageApplicationsScreen()),
            _card(context, Icons.notifications_active_rounded, Colors.red, 'Notifications',
                'View your notifications.', const RecruiterNotificationsScreen()),
            _card(context, Icons.bar_chart_rounded, Colors.orange, 'Statistics',
                'View internship statistics.', const RecruiterStatisticsScreen()),
            _card(context, Icons.person_rounded, Colors.indigo, 'My Profile',
                'View your account information.', const RecruiterProfileScreen()),
          ],
        ),
      ),
    );
  }
}