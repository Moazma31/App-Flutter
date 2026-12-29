
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/services/auth_service.dart';
import 'package:career_pipeline/screens/student/cv_upload_screen.dart';
import 'package:career_pipeline/screens/student/resume_analysis_screen.dart';
import 'package:career_pipeline/screens/student/internships_screen.dart';
import 'package:career_pipeline/screens/student/my_applications_screen.dart';
import 'package:career_pipeline/screens/student/student_notifications_screen.dart';
import 'package:career_pipeline/screens/student/resume_history_screen.dart';
import 'package:career_pipeline/screens/student/ats_history_screen.dart';

class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await AuthService().signOut();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  Widget _card(
      BuildContext context,
      IconData icon,
      Color color,
      String title,
      String description,
      Widget screen,
      ) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 13),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => screen),
        ),
        contentPadding: const EdgeInsets.all(15),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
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
        title: const Text('Student Dashboard'),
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
            Text(
              'Welcome, ${user?.displayName ?? 'Student'}!',
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              user?.email ?? '',
              style: const TextStyle(color: Colors.blueGrey),
            ),
            const SizedBox(height: 20),

            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Build Your Career\nDiscover internships that fit you.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Image.asset(
                    'assets/images/student.png',
                    height: 110,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Your Career Tools',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 15),

            _card(
              context,
              Icons.upload_file_rounded,
              Colors.blue,
              'Upload CV',
              'Select and save your resume in PDF format.',
              const CvUploadScreen(),
            ),

            _card(
              context,
              Icons.history_rounded,
              Colors.indigo,
              'Resume History',
              'View all your previously uploaded resumes.',
              const ResumeHistoryScreen(),
            ),

            _card(
              context,
              Icons.auto_awesome_rounded,
              Colors.purple,
              'Resume Analysis',
              'Review your resume score and suggestions.',
              const ResumeAnalysisScreen(),
            ),

            _card(
              context,
              Icons.analytics_rounded,
              Colors.deepPurple,
              'ATS Analysis History',
              'View previous ATS scores and feedback.',
              const AtsHistoryScreen(),
            ),

            _card(
              context,
              Icons.work_rounded,
              Colors.teal,
              'Find Internships',
              'Explore internships matching your skills.',
              const InternshipsScreen(),
            ),

            _card(
              context,
              Icons.assignment_rounded,
              Colors.orange,
              'My Applications',
              'View your submitted applications.',
              const MyApplicationsScreen(),
            ),

            _card(
              context,
              Icons.notifications_active_rounded,
              Colors.red,
              'Notifications',
              'Check updates about your applications.',
              const StudentNotificationsScreen(),
            ),
          ],
        ),
      ),
    );
  }
}
