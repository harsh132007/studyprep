import 'package:flutter/services.dart';

class ReminderService {
  static const MethodChannel _channel =
      MethodChannel('com.example.studyprep/focus_guard');

  static Future<bool> isPermissionGranted() async {
    try {
      final result =
          await _channel.invokeMethod<dynamic>('getNotificationStatus');
      if (result is Map) {
        return result['granted'] == true;
      }
    } catch (_) {}
    return false;
  }

  static Future<bool> requestPermission() async {
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestNotificationPermission');
      return granted == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  static Future<void> syncReminders({
    required bool dailyEnabled,
    required int dailyHour,
    required int dailyMinute,
    required bool inactivityEnabled,
    required int inactivityHours,
    required String studentName,
    required String examName,
    required String ambition,
    required String buddyEmoji,
    required int daysLeft,
  }) async {
    try {
      await _channel.invokeMethod('syncReminders', {
        'dailyEnabled': dailyEnabled,
        'dailyHour': dailyHour,
        'dailyMinute': dailyMinute,
        'inactivityEnabled': inactivityEnabled,
        'inactivityHours': inactivityHours,
        'studentName': studentName,
        'examName': examName,
        'ambition': ambition,
        'buddyEmoji': buddyEmoji,
        'daysLeft': daysLeft,
      });
    } catch (_) {}
  }

  static Future<bool> sendTestNotification() async {
    try {
      final ok = await _channel.invokeMethod<bool>('sendTestNotification');
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
