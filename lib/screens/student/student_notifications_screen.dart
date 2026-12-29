
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class StudentNotificationsScreen extends StatefulWidget {
  const StudentNotificationsScreen({super.key});

  @override
  State<StudentNotificationsScreen> createState() =>
      _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState
    extends State<StudentNotificationsScreen> {
  final LocalDatabase _database = LocalDatabase.instance;
  final FirestoreService _firestoreService = FirestoreService();

  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login first.');
      }

      try {
        final onlineNotifications =
        await _firestoreService.getNotifications();

        final formattedNotifications =
        onlineNotifications.map((notification) {
          final item = Map<String, dynamic>.from(notification);

          item['created_at'] =
              _convertTimestamp(item['created_at']);

          item['is_read'] =
          item['is_read'] == true || item['is_read'] == 1
              ? 1
              : 0;

          return item;
        }).toList();

        for (final notification in formattedNotifications) {
          try {
            await _database.saveNotification(notification);
          } catch (e) {
            debugPrint('Local notification cache error: $e');
          }
        }

        if (!mounted) return;

        setState(() {
          _notifications = formattedNotifications;
          _isLoading = false;
        });
      } catch (e) {
        debugPrint('Firestore notification error: $e');

        final localNotifications =
        await _database.getUserNotifications(user.uid);

        if (!mounted) return;

        setState(() {
          _notifications = localNotifications;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _notifications = [];
        _isLoading = false;
      });

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _convertTimestamp(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }

    if (value is DateTime) {
      return value.toIso8601String();
    }

    return value?.toString() ??
        DateTime.now().toIso8601String();
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await _firestoreService.markNotificationAsRead(
        notificationId,
      );

      if (!mounted) return;

      setState(() {
        for (final notification in _notifications) {
          if (notification['id'].toString() == notificationId) {
            notification['is_read'] = 1;
          }
        }
      });

      _showMessage('Notification marked as read.');
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  int get _unreadCount {
    return _notifications.where((notification) {
      final value = notification['is_read'];
      return value == false || value == 0;
    }).length;
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    try {
      final date = DateTime.parse(value.toString());

      return '${date.day}/${date.month}/${date.year} '
          '${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return value.toString();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _buildNotificationCard(
      Map<String, dynamic> notification,
      ) {
    final isRead =
        notification['is_read'] == true ||
            notification['is_read'] == 1;

    return Card(
      color: isRead ? Colors.white : const Color(0xFFEFF6FF),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFDCEAFE),
          child: Icon(
            Icons.notifications_outlined,
            color: isRead
                ? Colors.blueGrey
                : const Color(0xFF2563EB),
          ),
        ),
        title: Text(
          notification['title']?.toString() ?? 'Notification',
          style: TextStyle(
            fontWeight:
            isRead ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 5),
            Text(notification['message']?.toString() ?? ''),
            const SizedBox(height: 8),
            Text(
              _formatDate(notification['created_at']),
              style: const TextStyle(
                fontSize: 12,
                color: Colors.blueGrey,
              ),
            ),
          ],
        ),
        trailing: isRead
            ? const Icon(
          Icons.check_circle,
          color: Colors.green,
        )
            : IconButton(
          icon: const Icon(
            Icons.mark_email_read_outlined,
            color: Color(0xFF2563EB),
          ),
          tooltip: 'Mark as read',
          onPressed: () {
            final id = notification['id']?.toString();

            if (id != null && id.isNotEmpty) {
              _markAsRead(id);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Notifications'),
        actions: [
          IconButton(
            onPressed: _loadNotifications,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: Color(0xFF2563EB),
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  '$_unreadCount Unread Notifications',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _notifications.isEmpty
                ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 65,
                    color: Colors.blueGrey,
                  ),
                  SizedBox(height: 12),
                  Text('No notifications yet.'),
                ],
              ),
            )
                : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                ),
                itemCount: _notifications.length,
                itemBuilder: (context, index) {
                  return _buildNotificationCard(
                    _notifications[index],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
