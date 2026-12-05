import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _orderChannel = AndroidNotificationChannel(
    'choobban_orders_high',
    'سفارش‌های جدید (صدای آلارم)',
    description: 'اعلان سفارش‌های جدید چوب‌بان',
    importance: Importance.max,
   // priority: Priority.max,
    // پارامتر playSound از اینجا حذف شد تا خطا ندهد
  );

  static Future<void> initialize() async {
    final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_orderChannel);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _localNotifications.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    await androidPlugin?.requestNotificationsPermission();
  }

  static Future<void> showOrderNotification({
    required String title,
    required String body,
    String? orderId,
  }) async {
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _orderChannel.id,
          _orderChannel.name,
          channelDescription: _orderChannel.description,
          importance: Importance.max,
         // priority: Priority.max,
          playSound: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          fullScreenIntent: true,
          category: AndroidNotificationCategory.alarm,
          ongoing: true,
          autoCancel: false,
        ),
        iOS: const DarwinNotificationDetails(
          presentSound: true,
          presentAlert: true,
        ),
      ),
      payload: orderId,
    );
  }

  static Future<String?> getFcmToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      
      final token = await messaging.getToken(); 
      debugPrint('FCM Token: $token');
      return token;
    } catch (e) {
      debugPrint('Error: $e');
      return null;
    }
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await NotificationService.initialize();
  await NotificationService.showOrderNotification(
    title: message.notification?.title ?? 'سفارش جدید چوب‌بان',
    body: message.notification?.body ?? 'یک سفارش جدید در انتظار شماست',
    orderId: message.data['orderId'],
  );
}