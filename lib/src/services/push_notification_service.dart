import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:convert';
import 'notification_service.dart';

/// Top-level function for handling background messages
/// This must be a top-level function, not a class method
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('📱 Background message received: ${message.messageId}');
  debugPrint('   Title: ${message.notification?.title}');
  debugPrint('   Body: ${message.notification?.body}');
  
  // Show local notification when app is in background
  await PushNotificationService.showLocalNotification(
    title: message.notification?.title ?? 'Notification',
    body: message.notification?.body ?? '',
    payload: message.data.toString(),
  );
}

class PushNotificationService {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = 
      FlutterLocalNotificationsPlugin();
  
  static bool _initialized = false;

  /// Initialize push notifications
  static Future<void> initialize() async {
    if (_initialized) {
      debugPrint('⚠️ Push notifications already initialized');
      return;
    }

    try {
      // Request permission for iOS
      NotificationSettings settings = await _firebaseMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('✅ User granted notification permission');
      } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
        debugPrint('⚠️ User granted provisional notification permission');
      } else {
        debugPrint('❌ User declined or has not accepted notification permission');
        return;
      }

      // Initialize local notifications
      await _initializeLocalNotifications();

      // Get FCM token
      String? token = await _firebaseMessaging.getToken();
      debugPrint('📱 FCM Token: $token');
      
      // Save token to database for server-side notifications
      if (token != null) {
        await _saveFCMToken(token);
      }

      // Listen for token refresh
      _firebaseMessaging.onTokenRefresh.listen((newToken) {
        debugPrint('🔄 FCM Token refreshed: $newToken');
        _saveFCMToken(newToken);
      });

      // Set up foreground message handler
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // Set up background message handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Handle notification when app is opened from terminated state
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

      // Check if app was opened from a notification
      RemoteMessage? initialMessage = await _firebaseMessaging.getInitialMessage();
      if (initialMessage != null) {
        _handleMessageOpenedApp(initialMessage);
      }

      _initialized = true;
      debugPrint('✅ Push notifications initialized successfully');
    } catch (e) {
      debugPrint('❌ Error initializing push notifications: $e');
    }
  }

  /// Initialize local notifications
  static Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create notification channel for Android
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'loan_status_channel',
      'Loan Status Notifications',
      description: 'Notifications for loan application status updates',
      importance: Importance.high,
      playSound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  /// Handle notification tap
  static void _onNotificationTapped(NotificationResponse response) {
    debugPrint('📱 Notification tapped: ${response.payload}');
    // You can navigate to a specific screen based on the payload
  }

  /// Handle foreground messages
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    debugPrint('📱 Foreground message received: ${message.messageId}');
    debugPrint('   Title: ${message.notification?.title}');
    debugPrint('   Body: ${message.notification?.body}');
    debugPrint('   Data: ${message.data}');

    // Show local notification when app is in foreground
    await showLocalNotification(
      title: message.notification?.title ?? 'Notification',
      body: message.notification?.body ?? '',
      payload: message.data.toString(),
    );

    // Also add to notification service for in-app display
    if (message.data['type'] != null) {
      await _addNotificationFromMessage(message);
    }
  }

  /// Handle message when app is opened from notification
  static void _handleMessageOpenedApp(RemoteMessage message) {
    debugPrint('📱 App opened from notification: ${message.messageId}');
    debugPrint('   Data: ${message.data}');
    // Navigate to appropriate screen based on message data
  }

  /// Show local notification
  static Future<void> showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'loan_status_channel',
      'Loan Status Notifications',
      channelDescription: 'Notifications for loan application status updates',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      playSound: true,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Add notification to NotificationService from FCM message
  static Future<void> _addNotificationFromMessage(RemoteMessage message) async {
    try {
      final data = message.data;
      final type = data['type'] as String?;
      
      if (type == null) return;

      String title = message.notification?.title ?? 'Notification';
      String body = message.notification?.body ?? '';

      // Create notification model based on type
      NotificationType notificationType = NotificationType.general;
      switch (type) {
        case 'loan_accepted':
          notificationType = NotificationType.loanAccepted;
          break;
        case 'loan_verified':
          notificationType = NotificationType.loanVerified;
          break;
        case 'loan_disbursed':
          notificationType = NotificationType.loanDisbursed;
          break;
        case 'product_delivered':
        case 'delivered':
        case 'completed':
          notificationType = NotificationType.productDelivered;
          break;
        case 'loan_approved':
          notificationType = NotificationType.loanApproved;
          break;
        case 'loan_rejected':
          notificationType = NotificationType.loanRejected;
          break;
        default:
          notificationType = NotificationType.general;
      }

      final notification = NotificationModel(
        id: message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        message: body,
        type: notificationType,
        createdAt: DateTime.now(),
        data: data,
      );

      await NotificationService.addNotification(notification);
    } catch (e) {
      debugPrint('❌ Error adding notification from message: $e');
    }
  }

  /// Save FCM token to database
  static Future<void> _saveFCMToken(String token) async {
    try {
      // Get current user ID from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      var userId = prefs.getString('current_user_id');
      
      if (userId == null) {
        final userJson = prefs.getString('current_user');
        if (userJson != null) {
          final userData = jsonDecode(userJson);
          userId = userData['id'] as String?;
        }
      }

      if (userId == null) {
        debugPrint('⚠️ Cannot save FCM token: no user ID');
        return;
      }

      // Get Supabase client
      try {
        final supabase = Supabase.instance.client;
        
        // Save or update FCM token in users table
        await supabase.from('users').update({
          'fcm_token': token,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', userId);

        debugPrint('✅ FCM token saved to database');
      } catch (e) {
        debugPrint('⚠️ Error saving FCM token to database: $e');
      }
    } catch (e) {
      debugPrint('⚠️ Error saving FCM token: $e');
    }
  }

  /// Get FCM token
  static Future<String?> getToken() async {
    try {
      return await _firebaseMessaging.getToken();
    } catch (e) {
      debugPrint('❌ Error getting FCM token: $e');
      return null;
    }
  }
}

