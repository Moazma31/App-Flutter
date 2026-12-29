import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:career_pipeline/database/local_database.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final LocalDatabase _database = LocalDatabase.instance;

  String get _currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    return user.uid;
  }

  Future<void> _addToQueue({
    required String collection,
    required String documentId,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    await _database.addToSyncQueue({
      'collection_name': collection,
      'document_id': documentId,
      'operation': operation,
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // PUBLISH INTERNSHIP

  Future<void> publishInternship(Map<String, dynamic> internship) async {
    final data = {
      ...internship,
      'recruiter_id': _currentUserId,
    };

    final internshipId = data['id']?.toString();

    if (internshipId == null || internshipId.isEmpty) {
      throw Exception('Internship ID is missing.');
    }

    try {
      await _firestore.collection('internships').doc(internshipId).set(data);
    } catch (_) {
      await _addToQueue(
        collection: 'internships',
        documentId: internshipId,
        operation: 'set',
        payload: data,
      );
    }
  }

  // GET ONLINE INTERNSHIPS

  Future<List<Map<String, dynamic>>> getOnlineInternships() async {
    final snapshot = await _firestore
        .collection('internships')
        .where('is_active', isEqualTo: true)
        .get();

    return snapshot.docs.map((doc) {
      return {...doc.data(), 'id': doc.id};
    }).toList();
  }

  // SUBMIT APPLICATION

  Future<void> submitApplication({
    required String applicationId,
    required String internshipId,
    required double matchPercentage,
  }) async {
    final data = {
      'id': applicationId,
      'student_id': _currentUserId,
      'student_name': _auth.currentUser?.displayName,
      'internship_id': internshipId,
      'status': 'pending',
      'match_percentage': matchPercentage,
      'applied_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      await _firestore.collection('applications').doc(applicationId).set(data);
    } catch (_) {
      await _addToQueue(
        collection: 'applications',
        documentId: applicationId,
        operation: 'set',
        payload: data,
      );
      return;
    }

    await _notifyRecruiter(applicationId, internshipId);
  }

  // GET STUDENT APPLICATIONS

  Future<List<Map<String, dynamic>>> getStudentApplications() async {
    final snapshot = await _firestore
        .collection('applications')
        .where('student_id', isEqualTo: _currentUserId)
        .get();

    return snapshot.docs.map((doc) {
      return {...doc.data(), 'id': doc.id}..remove('student_name');
    }).toList();
  }

  // GET RECRUITER APPLICATIONS

  Future<List<Map<String, dynamic>>> getRecruiterApplications() async {
    final internships = await _firestore
        .collection('internships')
        .where('recruiter_id', isEqualTo: _currentUserId)
        .get();

    final List<Map<String, dynamic>> results = [];

    for (final internship in internships.docs) {
      final applications = await _firestore
          .collection('applications')
          .where('internship_id', isEqualTo: internship.id)
          .get();

      for (final application in applications.docs) {
        results.add({
          ...application.data(),
          'id': application.id,
          'internship_title': internship.data()['title'] ?? '',
          'internship_company': internship.data()['company'] ?? '',
        });
      }
    }

    return results;
  }

  // UPDATE APPLICATION STATUS

  Future<void> updateApplicationStatus({
    required String applicationId,
    required String status,
  }) async {
    final recruiterId = _currentUserId;

    const allowedStatuses = [
      'pending',
      'shortlisted',
      'accepted',
      'rejected',
    ];

    if (!allowedStatuses.contains(status)) {
      throw Exception('Invalid application status.');
    }

    try {
      final applicationRef =
      _firestore.collection('applications').doc(applicationId);

      final application = await applicationRef.get();

      if (!application.exists) {
        throw Exception('Application not found.');
      }

      final applicationData = application.data()!;

      final internship = await _firestore
          .collection('internships')
          .doc(applicationData['internship_id'])
          .get();

      if (!internship.exists ||
          internship.data()?['recruiter_id'] != recruiterId) {
        throw Exception('You are not authorized to update this application.');
      }

      await applicationRef.update({
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      });

      await _sendStatusNotification(
        applicationId: applicationId,
        studentId: applicationData['student_id'],
        internshipId: applicationData['internship_id'],
        status: status,
      );
    } catch (error) {
      final db = await _database.database;

      final localApplication = await db.rawQuery('''
        SELECT applications.id
        FROM applications
        INNER JOIN internships
        ON applications.internship_id = internships.id
        WHERE applications.id = ?
        AND internships.recruiter_id = ?
      ''', [applicationId, recruiterId]);

      if (localApplication.isEmpty) {
        rethrow;
      }

      await _database.updateApplicationStatus(applicationId, status);

      await _addToQueue(
        collection: 'applications',
        documentId: applicationId,
        operation: 'update_status',
        payload: {'status': status, 'recruiter_id': recruiterId},
      );
    }
  }

  // NOTIFICATIONS: SEND

  Future<void> _saveOnlineNotification({
    required String id,
    required String receiverId,
    required String title,
    required String message,
    required String applicationId,
    required String internshipId,
  }) async {
    try {
      await _firestore.collection('notifications').doc(id).set({
        'id': id,
        'user_id': receiverId,
        'title': title,
        'message': message,
        'is_read': false,
        'created_at': DateTime.now().toIso8601String(),
        'created_by': _currentUserId,
        'application_id': applicationId,
        'internship_id': internshipId,
      });
    } catch (e) {
      // Notification fail ho to application ka kaam na ruke
      debugPrint('NOTIFICATION SEND ERROR: $e');
    }
  }

  Future<void> _notifyRecruiter(
      String applicationId,
      String internshipId,
      ) async {
    try {
      final internship =
      await _firestore.collection('internships').doc(internshipId).get();

      final recruiterId = internship.data()?['recruiter_id']?.toString();
      if (recruiterId == null) return;

      await _saveOnlineNotification(
        id: '${applicationId}_new',
        receiverId: recruiterId,
        title: 'New Application',
        message:
        'A student applied for ${internship.data()?['title'] ?? 'your internship'}.',
        applicationId: applicationId,
        internshipId: internshipId,
      );
    } catch (e) {
      debugPrint('NOTIFICATION SEND ERROR: $e');
    }
  }

  Future<void> _sendStatusNotification({
    required String applicationId,
    required String studentId,
    required String internshipId,
    required String status,
  }) async {
    await _saveOnlineNotification(
      id: '${applicationId}_${status}_${DateTime.now().millisecondsSinceEpoch}',
      receiverId: studentId,
      title: 'Application Update',
      message: 'Your application status has been updated to $status.',
      applicationId: applicationId,
      internshipId: internshipId,
    );
  }

  // OFFLINE SYNC

  Future<void> syncPendingOperations() async {
    final currentUserId = _currentUserId;
    final pendingItems = await _database.getPendingSyncItems();

    for (final item in pendingItems) {
      try {
        final collection = item['collection_name'] as String;
        final documentId = item['document_id'] as String;
        final operation = item['operation'] as String;
        final payload =
        jsonDecode(item['payload'] as String) as Map<String, dynamic>;

        if (collection == 'internships' && operation == 'set') {
          if (payload['recruiter_id'] != currentUserId) {
            throw Exception('Internship ownership verification failed.');
          }

          await _firestore
              .collection('internships')
              .doc(documentId)
              .set(payload);
        } else if (collection == 'internships' && operation == 'update') {
          final ref = _firestore.collection('internships').doc(documentId);
          final doc = await ref.get();

          if (!doc.exists || doc.data()?['recruiter_id'] != currentUserId) {
            throw Exception('Internship ownership verification failed.');
          }

          await ref.update(payload);
        } else if (collection == 'applications' && operation == 'set') {
          if (payload['student_id'] != currentUserId) {
            throw Exception('Application ownership verification failed.');
          }

          await _firestore
              .collection('applications')
              .doc(documentId)
              .set(payload);

          await _notifyRecruiter(
            documentId,
            payload['internship_id'].toString(),
          );
        } else if (collection == 'applications' &&
            operation == 'update_status') {
          if (payload['recruiter_id'] != currentUserId) {
            throw Exception('Recruiter verification failed.');
          }

          final applicationRef =
          _firestore.collection('applications').doc(documentId);

          final application = await applicationRef.get();

          if (!application.exists) {
            throw Exception('Application not found.');
          }

          final applicationData = application.data()!;

          final internship = await _firestore
              .collection('internships')
              .doc(applicationData['internship_id'])
              .get();

          if (!internship.exists ||
              internship.data()?['recruiter_id'] != currentUserId) {
            throw Exception('Application ownership verification failed.');
          }

          final status = payload['status'] as String;

          await applicationRef.update({
            'status': status,
            'updated_at': DateTime.now().toIso8601String(),
          });

          await _sendStatusNotification(
            applicationId: documentId,
            studentId: applicationData['student_id'],
            internshipId: applicationData['internship_id'],
            status: status,
          );
        } else if (collection == 'notifications' &&
            operation == 'update_read') {
          if (payload['user_id'] != currentUserId) {
            throw Exception('Notification ownership verification failed.');
          }

          final ref = _firestore.collection('notifications').doc(documentId);
          final doc = await ref.get();

          if (!doc.exists || doc.data()?['user_id'] != currentUserId) {
            throw Exception('Notification ownership verification failed.');
          }

          await ref.update({'is_read': true});
        } else {
          throw Exception('Unsupported sync operation.');
        }

        await _database.removeSyncItem(item['id'] as int);
      } catch (_) {
        // Failed operations remain in the queue for the next sync.
      }
    }
  }

  // GET NOTIFICATIONS

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final snapshot = await _firestore
        .collection('notifications')
        .where('user_id', isEqualTo: _currentUserId)
        .get();

    // Sirf wo fields jo local notification ke liye zaroori hain
    final notifications = snapshot.docs.map((doc) {
      final data = doc.data();

      return <String, dynamic>{
        'id': doc.id,
        'user_id': data['user_id'],
        'title': data['title'],
        'message': data['message'],
        'is_read': data['is_read'] == true ? 1 : 0,
        'created_at': data['created_at']?.toString(),
      };
    }).toList();

    // Naye notifications upar
    notifications.sort(
          (a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'),
    );

    for (final notification in notifications) {
      try {
        await _database.saveNotification(notification);
      } catch (e) {
        debugPrint('NOTIFICATION CACHE ERROR: $e');
      }
    }

    return notifications;
  }

  // MARK NOTIFICATION AS READ

  Future<void> markNotificationAsRead(String notificationId) async {
    final userId = _currentUserId;
    final db = await _database.database;

    final localRecords = await db.query(
      'notifications',
      columns: ['id'],
      where: 'id = ? AND user_id = ?',
      whereArgs: [notificationId, userId],
      limit: 1,
    );

    if (localRecords.isEmpty) {
      throw Exception('Notification not found locally.');
    }

    // Update local database first.
    await _database.markNotificationAsRead(notificationId);

    try {
      final ref =
      _firestore.collection('notifications').doc(notificationId);

      final doc = await ref.get();

      if (!doc.exists || doc.data()?['user_id'] != userId) {
        throw Exception('Notification ownership verification failed.');
      }

      await ref.update({'is_read': true});
    } catch (_) {
      // Queue the update for later synchronization.
      await _addToQueue(
        collection: 'notifications',
        documentId: notificationId,
        operation: 'update_read',
        payload: {'user_id': userId, 'is_read': true},
      );
    }
  }
}