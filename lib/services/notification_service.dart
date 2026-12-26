import 'package:flutter/material.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final ValueNotifier<int> notificationCount = ValueNotifier<int>(
    6,
  ); // Start with 6 notifications

  void decrementCount() {
    if (notificationCount.value > 0) {
      notificationCount.value--;
    }
  }

  void setCount(int count) {
    notificationCount.value = count;
  }

  bool hasNotifications() => notificationCount.value > 0;
}
