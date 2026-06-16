import 'package:flutter/material.dart';

enum NotificationTarget { none, leave, payroll, employees, profile }

class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime time;
  final IconData icon;
  final Color color;
  final NotificationTarget target;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.time,
    required this.icon,
    required this.color,
    this.target = NotificationTarget.none,
    this.isRead = false,
  });

  AppNotification copyWith({
    String? id,
    String? title,
    String? body,
    DateTime? time,
    IconData? icon,
    Color? color,
    NotificationTarget? target,
    bool? isRead,
  }) {
    return AppNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      time: time ?? this.time,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      target: target ?? this.target,
      isRead: isRead ?? this.isRead,
    );
  }
}
