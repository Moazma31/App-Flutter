import 'package:flutter/material.dart';

import 'package:career_pipeline/services/auth_service.dart';
import 'package:career_pipeline/services/firestore_service.dart';
import 'package:career_pipeline/screens/student/home_screen.dart';
import 'package:career_pipeline/screens/recruiter/recruiter_screen.dart';

class LoginScreen extends StatefulWidget {
  final String role;
  const LoginScreen({super.key, required this.role});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _showPassword = false;

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showMessage('Please enter email and password.');
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.login(
          email: email, password: password, role: widget.role);
      // Synchronize pending offline operations after login.
      try {
        await FirestoreService().syncPendingOperations();
        debugPrint('Pending synchronization completed.');
      } catch (e) {
        debugPrint('Background sync attempt failed: $e');
      }
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => RoleHomeScreen(role: widget.role)),
            (route) => false,
      );
    } catch (e) {
      if (mounted) _showMessage(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  InputDecoration _field(String label, IconData icon, [Widget? suffix]) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFF2563EB)),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role =
        '${widget.role[0].toUpperCase()}${widget.role.substring(1)}';
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Image.asset('assets/images/login.png', height: 160),
              const SizedBox(height: 18),
              Text('$role Login',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.bold)),
              const Text('Welcome back to Career Pipeline',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.blueGrey)),
              const SizedBox(height: 30),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _field('Email Address', Icons.email_rounded),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _passwordController,
                obscureText: !_showPassword,
                decoration: _field(
                  'Password',
                  Icons.lock_rounded,
                  IconButton(
                    icon: Icon(_showPassword
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
              ),
              const SizedBox(height: 25),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Login'),
                ),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/signup',
                    arguments: widget.role),
                child: const Text("Don't have an account? Sign Up"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoleHomeScreen extends StatelessWidget {
  final String role;
  const RoleHomeScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    if (role == 'student') return const StudentHomeScreen();
    return const RecruiterScreen();
  }
}