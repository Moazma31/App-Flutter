
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'firebase_options.dart';

import 'package:career_pipeline/screens/auth/login_screen.dart';
import 'package:career_pipeline/screens/auth/signup_screen.dart';
import 'package:career_pipeline/screens/student/home_screen.dart';
import 'package:career_pipeline/screens/recruiter/recruiter_screen.dart';
import 'package:career_pipeline/services/auth_service.dart';
import 'package:career_pipeline/services/firestore_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // App Check: Android debug provider only.
  // Web does not use the Android debug provider.
  if (!kIsWeb) {
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.debug,
    );
  }

  runApp(const CarrierPipelineApp());
}

class CarrierPipelineApp extends StatefulWidget {
  const CarrierPipelineApp({super.key});

  @override
  State<CarrierPipelineApp> createState() =>
      _CarrierPipelineAppState();
}

class _CarrierPipelineAppState extends State<CarrierPipelineApp> {
  StreamSubscription<List<ConnectivityResult>>?
  _connectivitySubscription;

  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _startConnectivityMonitoring();
  }

  void _startConnectivityMonitoring() {
    final connectivity = Connectivity();

    _connectivitySubscription =
        connectivity.onConnectivityChanged.listen(
          _handleConnectivityChange,
          onError: (error) {
            debugPrint('Connectivity monitoring error: $error');
          },
        );

    connectivity.checkConnectivity().then(
      _handleConnectivityChange,
    ).catchError((error) {
      debugPrint('Connectivity check failed: $error');
    });
  }

  Future<void> _handleConnectivityChange(
      List<ConnectivityResult> results,
      ) async {
    final hasConnection = results.any(
          (result) => result != ConnectivityResult.none,
    );

    if (!hasConnection) return;

    await _syncPendingData();
  }

  Future<void> _syncPendingData() async {
    if (_isSyncing) return;
    if (FirebaseAuth.instance.currentUser == null) return;

    _isSyncing = true;

    try {
      final firestoreService = FirestoreService();
      await firestoreService.syncPendingOperations();

      debugPrint('Pending synchronization completed.');
    } catch (e) {
      debugPrint('Automatic sync failed: $e');
    } finally {
      _isSyncing = false;
    }
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Career Pipeline',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      home: const SplashScreen(),
      onGenerateRoute: (settings) {
        if (settings.name == '/signup') {
          final role = settings.arguments as String;

          return MaterialPageRoute(
            builder: (_) => SignupScreen(role: role),
          );
        }

        return null;
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static bool _shown = false;

  @override
  void initState() {
    super.initState();

    if (_shown) return;

    Future.delayed(const Duration(seconds: 3), () {
      _shown = true;

      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_shown) return const StartupScreen();

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF2563EB),
              Color(0xFF7C3AED),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/splash.png',
                  height: 230,
                ),
                const SizedBox(height: 35),
                const Text(
                  'AI Resume Analysis\n& Internship Matcher',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Career Pipeline',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 45),
                const CircularProgressIndicator(
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StartupScreen extends StatelessWidget {
  const StartupScreen({super.key});

  Future<String?> _getInitialRole() async {
    if (FirebaseAuth.instance.currentUser == null) {
      return null;
    }

    return AuthService().getSavedRole();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _getInitialRole(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (FirebaseAuth.instance.currentUser != null) {
          if (snapshot.data == 'student') {
            return const StudentHomeScreen();
          }

          if (snapshot.data == 'recruiter') {
            return const RecruiterScreen();
          }
        }

        return const WelcomeScreen();
      },
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _openLogin(BuildContext context, String role) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LoginScreen(role: role),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/splash.png',
                  height: 160,
                ),
                const SizedBox(height: 25),
                const Text(
                  'Career Pipeline',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Connect your skills with career opportunities',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.blueGrey,
                  ),
                ),
                const SizedBox(height: 40),
                const Text(
                  'Choose Your Role',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 20),
                RoleCard(
                  title: 'Student',
                  description:
                  'Analyze your CV, find internships and apply for opportunities.',
                  icon: Icons.school_outlined,
                  buttonText: 'Continue as Student',
                  onTap: () => _openLogin(context, 'student'),
                ),
                const SizedBox(height: 20),
                RoleCard(
                  title: 'Recruiter',
                  description:
                  'Post internships, view applicants and manage applications.',
                  icon: Icons.business_center_outlined,
                  buttonText: 'Continue as Recruiter',
                  onTap: () => _openLogin(context, 'recruiter'),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Your Career Journey Starts Here!',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.blueGrey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RoleCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final String buttonText;
  final VoidCallback onTap;

  const RoleCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.buttonText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 45,
            color: const Color(0xFF2563EB),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.blueGrey,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(buttonText),
            ),
          ),
        ],
      ),
    );
  }
}
