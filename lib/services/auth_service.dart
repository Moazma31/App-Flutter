
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _roleKey = 'saved_user_role';

  Future<void> _saveRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_roleKey, role);
  }

  Future<String?> getSavedRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_roleKey);
  }

  // Check previously authenticated offline session.
  Future<bool> hasOfflineSession(String role) async {
    final user = _auth.currentUser;
    if (user == null) return false;

    final savedRole = await getSavedRole();

    return savedRole == role;
  }

  // Signup
  Future<UserCredential> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      final credential =
      await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw Exception('Account could not be created.');
      }

      await user.updateDisplayName(name.trim());

      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'role': role,
        'createdAt': FieldValue.serverTimestamp(),
        'isActive': true,
      });

      await _saveRole(role);

      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Signup failed.');
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  // Online Login
  Future<UserCredential> login({
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      final credential =
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw Exception('User not found.');
      }

      final document =
      await _firestore.collection('users').doc(user.uid).get();

      if (!document.exists) {
        await _auth.signOut();
        throw Exception('User profile not found.');
      }

      final userData = document.data();

      if (userData == null || userData['role'] != role) {
        await _auth.signOut();
        throw Exception('You selected the wrong account role.');
      }

      await _saveRole(role);

      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Login failed.');
    } catch (e) {
      rethrow;
    }
  }

  // Logout
  Future<void> signOut() async {
    await _auth.signOut();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_roleKey);
  }

  // Current logged-in user
  User? get currentUser => _auth.currentUser;

  // Authentication state
  Stream<User?> get authStateChanges => _auth.authStateChanges();
}
