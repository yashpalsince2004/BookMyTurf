import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bookmyturf/services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // List to hold notifications
  List<NotificationItem> notifications = [
    NotificationItem(
      id: '1',
      icon: Icons.check_circle,
      iconColor: Colors.green,
      title: 'Booking Confirmed',
      message:
          'Your booking at Green Valley Turf for Jan 15, 2026 at 6:00 PM has been confirmed.',
      time: '2 hours ago',
      isUnread: true,
    ),
    NotificationItem(
      id: '2',
      icon: Icons.local_offer,
      iconColor: Colors.orange,
      title: 'Special Offer!',
      message: 'Get 20% off on weekend bookings. Valid till Sunday!',
      time: '5 hours ago',
      isUnread: true,
    ),
    NotificationItem(
      id: '3',
      icon: Icons.star,
      iconColor: Colors.amber,
      title: 'Rate Your Experience',
      message:
          'How was your recent booking at Sports Arena? Share your feedback.',
      time: '1 day ago',
      isUnread: false,
    ),
    NotificationItem(
      id: '4',
      icon: Icons.cancel,
      iconColor: Colors.red,
      title: 'Booking Cancelled',
      message: 'Your booking at City Sports Complex has been cancelled.',
      time: '2 days ago',
      isUnread: false,
    ),
    NotificationItem(
      id: '5',
      icon: Icons.notifications_active,
      iconColor: Colors.blue,
      title: 'Reminder',
      message: 'You have a booking tomorrow at 5:00 PM at Stadium Turf.',
      time: '3 days ago',
      isUnread: false,
    ),
    NotificationItem(
      id: '6',
      icon: Icons.emoji_events,
      iconColor: Colors.greenAccent,
      title: 'New Achievement!',
      message: 'Congratulations! You\'ve completed 10 bookings. Keep playing!',
      time: '1 week ago',
      isUnread: false,
    ),
  ];

  void _deleteNotification(String id) {
    setState(() {
      notifications.removeWhere((notification) => notification.id == id);
    });
    NotificationService().decrementCount();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                for (var notification in notifications) {
                  notification.isUnread = false;
                }
              });
            },
            child: const Text(
              'Mark all read',
              style: TextStyle(color: Colors.greenAccent, fontSize: 14),
            ),
          ),
        ],
      ),
      body: notifications.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 80,
                    color: Colors.white.withOpacity(0.3),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No notifications',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Dismissible(
                    key: Key(notification.id),
                    direction: DismissDirection.horizontal,
                    confirmDismiss: (direction) async {
                      HapticFeedback.mediumImpact();
                      return true;
                    },
                    onDismissed: (direction) {
                      HapticFeedback.heavyImpact();
                      _deleteNotification(notification.id);
                    },
                    background: _buildDeleteBackground(Alignment.centerLeft),
                    secondaryBackground: _buildDeleteBackground(
                      Alignment.centerRight,
                    ),
                    child: _buildNotificationItem(notification),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildDeleteBackground(Alignment alignment) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Container(
        width: 50,
        height: 50,
        //decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle),
        child: const Icon(Icons.delete, color: Colors.red, size: 26),
      ),
    );
  }

  Widget _buildNotificationItem(NotificationItem notification) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: notification.isUnread
            ? Colors.grey.shade900.withOpacity(0.8)
            : Colors.grey.shade900.withOpacity(0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: notification.isUnread
              ? Colors.greenAccent.withOpacity(0.3)
              : Colors.grey.shade800,
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: notification.iconColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              notification.icon,
              color: notification.iconColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: notification.isUnread
                              ? FontWeight.bold
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (notification.isUnread)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.greenAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  notification.message,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 14,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  notification.time,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Notification Item Model
class NotificationItem {
  final String id;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String time;
  bool isUnread;

  NotificationItem({
    required this.id,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    required this.time,
    required this.isUnread,
  });
}
