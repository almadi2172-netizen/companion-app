import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'app_constants.dart';

/// Wrapper around [FlutterLocalNotificationsPlugin].
/// Call [init] once in main.dart before any notification is shown.
class NotificationHelper {
  NotificationHelper._();

  static final NotificationHelper _instance = NotificationHelper._();
  factory NotificationHelper() => _instance;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(initSettings);
  }

  Future<void> showNotification(String title, String body) async {
    final androidDetails = AndroidNotificationDetails(
      AppConstants.notifChannelId,
      AppConstants.notifChannelName,
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );
    final details = NotificationDetails(android: androidDetails);
    await _plugin.show(0, title, body, details);
  }
}
