
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class RecruiterNotificationsScreen extends StatefulWidget {
  const RecruiterNotificationsScreen({super.key});

  @override
  State<RecruiterNotificationsScreen> createState() =>
      _RecruiterNotificationsScreenState();
}

class _RecruiterNotificationsScreenState
    extends State<RecruiterNotificationsScreen> {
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
    setState(() {
      _isLoading = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please login first.');
      }

      try {
        final onlineNotifications =
        await _firestoreService.getNotifications();

        for (final notification in onlineNotifications) {
          final item = Map<String, dynamic>.from(notification);

          if (item['created_at'] is DateTime) {
            item['created_at'] =
                (item['created_at'] as DateTime).toIso8601String();
          }

          if (item['created_at'] != null &&
              item['created_at'] is! String) {
            item['created_at'] =
                item['created_at'].toString();
          }

          item['is_read'] = item['is_read'] == true ? 1 : 0;

          await _database.saveNotification(item);
        }
      } catch (_) {
        // Use locally cached notifications if online loading fails.
      }

      final results =
      await _database.getUserNotifications(user.uid);

      if (!mounted) return;

      setState(() {
        _notifications = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await _firestoreService.markNotificationAsRead(notificationId);

      await _database.markNotificationAsRead(notificationId);

      await _loadNotifications();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    try {
      final date = DateTime.parse(value.toString());
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  int get _unreadCount {
    return _notifications.where((notification) {
      return notification['is_read'] == 0;
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            onPressed: _loadNotifications,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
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
                Expanded(
                  child: Text(
                    '$_unreadCount unread notifications',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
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
                  Text(
                    'No notifications yet.',
                    style: TextStyle(fontSize: 16),
                  ),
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
                  final notification =
                  _notifications[index];

                  final isRead =
                      notification['is_read'] == 1;

                  return Card(
                    color: isRead
                        ? Colors.white
                        : const Color(0xFFEFF6FF),
                    margin: const EdgeInsets.only(
                      bottom: 12,
                    ),
                    child: ListTile(
                      contentPadding:
                      const EdgeInsets.all(12),
                      leading: CircleAvatar(
                        backgroundColor: isRead
                            ? Colors.grey.shade200
                            : const Color(0xFFDCEAFE),
                        child: Icon(
                          Icons.notifications_outlined,
                          color: isRead
                              ? Colors.blueGrey
                              : const Color(0xFF2563EB),
                        ),
                      ),
                      title: Text(
                        notification['title']
                            ?.toString() ??
                            'Notification',
                        style: TextStyle(
                          fontWeight: isRead
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 5),
                          Text(
                            notification['message']
                                ?.toString() ??
                                '',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatDate(
                              notification['created_at'],
                            ),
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
                        tooltip: 'Mark as read',
                        icon: const Icon(
                          Icons
                              .mark_email_read_outlined,
                          color: Color(0xFF2563EB),
                        ),
                        onPressed: () {
                          _markAsRead(
                            notification['id']
                                .toString(),
                          );
                        },
                      ),
                    ),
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
