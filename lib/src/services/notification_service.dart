import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

enum NotificationType {
  productPurchase,
  loanApproved,
  loanRejected,
  loanPending,
  loanAccepted,
  loanVerified,
  loanDisbursed,
  productDelivered,
  paymentReminder,
  metalPricingChange,
  transaction,
  orderStatusUpdate,
  general,
}

class NotificationModel {
  final String id;
  final String title;
  final String message;
  final NotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final Map<String, dynamic>? data;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.data,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type.name,
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
      'data': data,
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'],
      title: json['title'],
      message: json['message'],
      type: NotificationType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => NotificationType.general,
      ),
      createdAt: DateTime.parse(json['createdAt']),
      isRead: json['isRead'] ?? false,
      data: json['data'],
    );
  }

  NotificationModel copyWith({
    String? id,
    String? title,
    String? message,
    NotificationType? type,
    DateTime? createdAt,
    bool? isRead,
    Map<String, dynamic>? data,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      data: data ?? this.data,
    );
  }
}

class NotificationService {
  static const String _notificationsKey = 'user_notifications';
  static const String _userIdKey = 'current_user_id';

  // Get current user ID
  static Future<String?> _getCurrentUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // First try the notification-specific key
      var userId = prefs.getString(_userIdKey);
      
      // If not found, try the main current_user key (same as SupabaseService uses)
      if (userId == null) {
        final userJson = prefs.getString('current_user');
        if (userJson != null) {
          final userData = jsonDecode(userJson);
          userId = userData['id'] as String?;
        }
      }
      
      return userId;
    } catch (e) {
      debugPrint('Error getting current user ID: $e');
      return null;
    }
  }

  // Set current user ID
  static Future<void> setCurrentUserId(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userIdKey, userId);
    } catch (e) {
      debugPrint('Error setting current user ID: $e');
    }
  }

  // Get all notifications for current user
  static Future<List<NotificationModel>> getNotifications() async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return [];

      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = prefs.getString('${_notificationsKey}_$userId');
      
      List<NotificationModel> localNotifications = [];
      if (notificationsJson != null) {
        final List<dynamic> notificationsList = jsonDecode(notificationsJson);
        localNotifications = notificationsList
            .map((json) => NotificationModel.fromJson(json))
            .toList();
      }
      
      // Try fetching from database and merge if available
      final dbNotifications = await _fetchNotificationsFromDatabase(userId);
      if (dbNotifications.isNotEmpty) {
        // Merge DB notifications with local (by id)
        final Map<String, NotificationModel> merged = {
          for (final n in localNotifications) n.id: n,
          for (final n in dbNotifications) n.id: n,
        };
        localNotifications = merged.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        // Persist merged result locally
        await _saveNotifications(localNotifications);
      }

      return localNotifications;
    } catch (e) {
      debugPrint('Error getting notifications: $e');
      return [];
    }
  }

  // Save notifications for current user
  static Future<void> _saveNotifications(List<NotificationModel> notifications) async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return;

      final prefs = await SharedPreferences.getInstance();
      final notificationsJson = jsonEncode(
        notifications.map((notification) => notification.toJson()).toList(),
      );
      await prefs.setString('${_notificationsKey}_$userId', notificationsJson);
    } catch (e) {
      debugPrint('Error saving notifications: $e');
    }
  }

  // Fetch notifications from Supabase for current user
  static Future<List<NotificationModel>> _fetchNotificationsFromDatabase(String userId) async {
    try {
      final supabase = _getSupabaseClient();
      if (supabase == null) return [];

      final response = await supabase
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      if (response is List) {
        return response.map((row) {
          return NotificationModel(
            id: (row['id'] ?? DateTime.now().millisecondsSinceEpoch.toString()).toString(),
            title: row['title']?.toString() ?? 'Notification',
            message: row['message']?.toString() ?? '',
            type: NotificationType.values.firstWhere(
              (e) => e.name == _mapDbTypeToEnum(row['type']?.toString()),
              orElse: () => NotificationType.general,
            ),
            createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime.now(),
            isRead: row['is_read'] == true,
            data: row['data'] is Map ? Map<String, dynamic>.from(row['data']) : null,
          );
        }).toList();
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching notifications from database: $e');
    }
    return [];
  }

  static String _mapDbTypeToEnum(String? dbType) {
    switch (dbType) {
      case 'success':
        return NotificationType.loanApproved.name;
      case 'warning':
        return NotificationType.paymentReminder.name;
      case 'error':
        return NotificationType.loanRejected.name;
      default:
        return NotificationType.general.name;
    }
  }

  // Add a new notification
  static Future<void> addNotification(NotificationModel notification) async {
    try {
      final notifications = await getNotifications();
      notifications.insert(0, notification); // Add to beginning
      
      // Keep only last 100 notifications to prevent storage bloat
      if (notifications.length > 100) {
        notifications.removeRange(100, notifications.length);
      }
      
      await _saveNotifications(notifications);
      
      // Also save to database for persistence across devices
      await _saveNotificationToDatabase(notification);
      
      debugPrint('✅ Notification added: ${notification.title}');
    } catch (e) {
      debugPrint('Error adding notification: $e');
    }
  }
  
  // Save notification to database
  static Future<void> _saveNotificationToDatabase(NotificationModel notification) async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) {
        debugPrint('⚠️ Cannot save notification to database: no user ID');
        return;
      }
      
      // Get Supabase client
      final supabase = _getSupabaseClient();
      if (supabase == null) {
        debugPrint('⚠️ Cannot save notification to database: Supabase client not available');
        return;
      }
      
      // Map notification type to database type
      String dbType = 'info';
      switch (notification.type) {
        case NotificationType.loanApproved:
          dbType = 'success';
          break;
        case NotificationType.loanRejected:
          dbType = 'error';
          break;
        case NotificationType.paymentReminder:
          dbType = 'warning';
          break;
        default:
          dbType = 'info';
      }
      
      await supabase.from('notifications').insert({
        'user_id': userId,
        'title': notification.title,
        'message': notification.message,
        'type': dbType,
        'is_read': notification.isRead,
        'created_at': notification.createdAt.toIso8601String(),
      });
      
      debugPrint('✅ Notification saved to database');
    } catch (e) {
      debugPrint('⚠️ Error saving notification to database: $e');
      // Don't fail if database save fails - local storage is still available
    }
  }
  
  // Get Supabase client
  static dynamic _getSupabaseClient() {
    try {
      return Supabase.instance.client;
    } catch (e) {
      debugPrint('Error getting Supabase client: $e');
      return null;
    }
  }

  // Mark notification as read
  static Future<void> markAsRead(String notificationId) async {
    try {
      final notifications = await getNotifications();
      final index = notifications.indexWhere((n) => n.id == notificationId);
      
      if (index != -1) {
        notifications[index] = notifications[index].copyWith(isRead: true);
        await _saveNotifications(notifications);
      }
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  // Mark all notifications as read
  static Future<void> markAllAsRead() async {
    try {
      final notifications = await getNotifications();
      final updatedNotifications = notifications
          .map((notification) => notification.copyWith(isRead: true))
          .toList();
      await _saveNotifications(updatedNotifications);
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }

  // Get unread notification count
  static Future<int> getUnreadCount() async {
    try {
      final notifications = await getNotifications();
      return notifications.where((n) => !n.isRead).length;
    } catch (e) {
      debugPrint('Error getting unread count: $e');
      return 0;
    }
  }

  // Clear all notifications
  static Future<void> clearAllNotifications() async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('${_notificationsKey}_$userId');
    } catch (e) {
      debugPrint('Error clearing notifications: $e');
    }
  }

  // Product Purchase Notification (to buyer)
  static Future<void> sendProductPurchaseNotification({
    required String productName,
    required double amount,
    required String orderId,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Purchase Confirmed! 🛍️',
      message: 'Your order for $productName (₹${amount.toStringAsFixed(2)}) has been confirmed. Order ID: $orderId',
      type: NotificationType.productPurchase,
      createdAt: DateTime.now(),
      data: {
        'productName': productName,
        'amount': amount,
        'orderId': orderId,
        'type': 'product_purchase',
      },
    );

    await addNotification(notification);
  }

  // Send notification to merchant about new order
  static Future<void> sendMerchantOrderNotification({
    required String merchantUserId,
    required String productName,
    required double amount,
    required String orderId,
    required String paymentMethod, // 'direct_payment' or 'finance'
    String? customerName,
  }) async {
    try {
      final supabase = _getSupabaseClient();
      if (supabase == null) {
        debugPrint('⚠️ Cannot send merchant notification: Supabase client not available');
        return;
      }

      final notificationTitle = paymentMethod == 'finance' 
          ? 'New Finance Order! 💰' 
          : 'New Order Received! 🛍️';
      
      final notificationMessage = paymentMethod == 'finance'
          ? 'A customer has placed a finance order for $productName (₹${amount.toStringAsFixed(2)}). Order ID: $orderId'
          : 'A customer has placed an order for $productName (₹${amount.toStringAsFixed(2)}). Order ID: $orderId';

      // Create notification in database for the merchant
      final notificationData = {
        'user_id': merchantUserId,
        'title': notificationTitle,
        'message': notificationMessage,
        'type': 'info',
        'is_read': false,
        'created_at': DateTime.now().toIso8601String(),
      };
      
      // Insert notification (data column is optional, so we don't include it)
      await supabase.from('notifications').insert(notificationData);

      debugPrint('✅ Merchant notification sent to merchant: $merchantUserId');
    } catch (e) {
      debugPrint('❌ Error sending merchant notification: $e');
      // Don't throw error, notification failure shouldn't block order processing
    }
  }

  // Loan Approved Notification
  static Future<void> sendLoanApprovedNotification({
    required String loanId,
    required double loanAmount,
    required String approvalDate,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Loan Approved! 🎉',
      message: 'Congratulations! Your transaction for ₹${loanAmount.toStringAsFixed(2)} has been approved. The funds will be transferred to your account within 2-3 business days.',
      type: NotificationType.loanApproved,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'approvalDate': approvalDate,
        'type': 'loan_approved',
      },
    );

    await addNotification(notification);
  }

  // Loan Rejected Notification
  static Future<void> sendLoanRejectedNotification({
    required String loanId,
    required double loanAmount,
    required String rejectionReason,
    required String rejectedBy,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Transaction Update 📋',
      message: 'Your transaction for ₹${loanAmount.toStringAsFixed(2)} has been reviewed. Unfortunately, it was not approved at this time.\n\nReason: $rejectionReason\n\nYou can apply again after addressing the mentioned concerns.',
      type: NotificationType.loanRejected,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'rejectionReason': rejectionReason,
        'rejectedBy': rejectedBy,
        'type': 'loan_rejected',
      },
    );

    await addNotification(notification);
  }

  // Loan Pending Notification
  static Future<void> sendLoanPendingNotification({
    required String loanId,
    required double loanAmount,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Transaction Received 📝',
      message: 'Your transaction for ₹${loanAmount.toStringAsFixed(2)} has been received and is under review. We will notify you once the decision is made.',
      type: NotificationType.loanPending,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'type': 'loan_pending',
      },
    );

    await addNotification(notification);
  }

  // Payment Reminder Notification
  static Future<void> sendPaymentReminderNotification({
    required String loanId,
    required double amount,
    required DateTime dueDate,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Payment Reminder 💳',
      message: 'Your payment of ₹${amount.toStringAsFixed(2)} is due on ${dueDate.day}/${dueDate.month}/${dueDate.year}. Please ensure timely payment to avoid any late fees.',
      type: NotificationType.paymentReminder,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'amount': amount,
        'dueDate': dueDate.toIso8601String(),
        'type': 'payment_reminder',
      },
    );

    await addNotification(notification);
  }

  // General Notification
  static Future<void> sendGeneralNotification({
    required String title,
    required String message,
    Map<String, dynamic>? data,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      message: message,
      type: NotificationType.general,
      createdAt: DateTime.now(),
      data: data,
    );

    await addNotification(notification);
  }

  // Get notification icon based on type
  static IconData getNotificationIcon(NotificationType type) {
    switch (type) {
      case NotificationType.productPurchase:
        return Icons.shopping_bag;
      case NotificationType.loanApproved:
        return Icons.check_circle;
      case NotificationType.loanRejected:
        return Icons.cancel;
      case NotificationType.loanPending:
        return Icons.pending;
      case NotificationType.loanAccepted:
        return Icons.check_circle_outline;
      case NotificationType.loanVerified:
        return Icons.verified;
      case NotificationType.loanDisbursed:
        return Icons.account_balance_wallet;
      case NotificationType.productDelivered:
        return Icons.local_shipping;
      case NotificationType.paymentReminder:
        return Icons.payment;
      case NotificationType.metalPricingChange:
        return Icons.trending_up;
      case NotificationType.transaction:
        return Icons.account_balance;
      case NotificationType.orderStatusUpdate:
        return Icons.update;
      case NotificationType.general:
        return Icons.notifications;
    }
  }

  // Get notification color based on type
  static Color getNotificationColor(NotificationType type) {
    switch (type) {
      case NotificationType.productPurchase:
        return Colors.blue;
      case NotificationType.loanApproved:
        return Colors.green;
      case NotificationType.loanRejected:
        return Colors.red;
      case NotificationType.loanPending:
        return Colors.orange;
      case NotificationType.loanAccepted:
        return Colors.green;
      case NotificationType.loanVerified:
        return Colors.blue;
      case NotificationType.loanDisbursed:
        return const Color(0xFFD4AF37);
      case NotificationType.productDelivered:
        return Colors.green;
      case NotificationType.paymentReminder:
        return const Color(0xFFD4AF37);
      case NotificationType.metalPricingChange:
        return const Color(0xFFD4AF37); // Gold color
      case NotificationType.transaction:
        return Colors.blue;
      case NotificationType.orderStatusUpdate:
        return Colors.orange;
      case NotificationType.general:
        return Colors.grey;
    }
  }

  // Loan Accepted Notification
  static Future<void> sendLoanAcceptedNotification({
    required String loanId,
    required double loanAmount,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Transaction Accepted! ✅',
      message: 'Great news! Your transaction for ₹${loanAmount.toStringAsFixed(2)} has been accepted and is now under verification.',
      type: NotificationType.loanAccepted,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'type': 'loan_accepted',
      },
    );

    await addNotification(notification);
  }

  // Loan Verified Notification
  static Future<void> sendLoanVerifiedNotification({
    required String loanId,
    required double loanAmount,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Loan Verified! ✓',
      message: 'Your transaction for ₹${loanAmount.toStringAsFixed(2)} has been verified. Loan disbursement will be processed soon.',
      type: NotificationType.loanVerified,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'type': 'loan_verified',
      },
    );

    await addNotification(notification);
  }

  // Loan Disbursed Notification
  static Future<void> sendLoanDisbursedNotification({
    required String loanId,
    required double loanAmount,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Loan Disbursed! 💰',
      message: 'Congratulations! Your loan of ₹${loanAmount.toStringAsFixed(2)} has been disbursed to your account. Please check your bank account.',
      type: NotificationType.loanDisbursed,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'type': 'loan_disbursed',
      },
    );

    await addNotification(notification);
  }

  static Future<void> sendProductDeliveredNotification({
    required String loanId,
    required double loanAmount,
    String? productName,
    String? deliveryDate,
  }) async {
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Product Delivered! 📦',
      message: productName != null
          ? 'Great news! Your product "$productName" has been delivered. Enjoy your purchase!'
          : 'Great news! Your product has been delivered. Enjoy your purchase!',
      type: NotificationType.productDelivered,
      createdAt: DateTime.now(),
      data: {
        'loanId': loanId,
        'loanAmount': loanAmount,
        'productName': productName,
        'deliveryDate': deliveryDate,
        'type': 'product_delivered',
      },
    );

    await addNotification(notification);
  }

  // Metal Pricing Change Notification (for current user only)
  static Future<void> sendMetalPricingChangeNotification({
    required String metalType,
    required String purity,
    required double oldRate,
    required double newRate,
  }) async {
    final changePercent = ((newRate - oldRate) / oldRate * 100);
    final changeDirection = newRate > oldRate ? 'increased' : 'decreased';
    final changeEmoji = newRate > oldRate ? '📈' : '📉';
    
    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Metal Rate Update $changeEmoji',
      message: '$metalType ($purity) rate has $changeDirection from ₹${oldRate.toStringAsFixed(2)}/gram to ₹${newRate.toStringAsFixed(2)}/gram (${changePercent.abs().toStringAsFixed(2)}% change).',
      type: NotificationType.metalPricingChange,
      createdAt: DateTime.now(),
      data: {
        'metalType': metalType,
        'purity': purity,
        'oldRate': oldRate,
        'newRate': newRate,
        'changePercent': changePercent,
        'type': 'metal_pricing_change',
      },
    );

    await addNotification(notification);
  }

  // Metal Pricing Change Notification (send to ALL users)
  static Future<void> sendMetalPricingChangeNotificationToAllUsers({
    required String metalType,
    required String purity,
    required double oldRate,
    required double newRate,
  }) async {
    try {
      final changePercent = ((newRate - oldRate) / oldRate * 100);
      final changeDirection = newRate > oldRate ? 'increased' : 'decreased';
      final changeEmoji = newRate > oldRate ? '📈' : '📉';
      
      final title = 'Metal Rate Update $changeEmoji';
      final message = '$metalType ($purity) rate has $changeDirection from ₹${oldRate.toStringAsFixed(2)}/gram to ₹${newRate.toStringAsFixed(2)}/gram (${changePercent.abs().toStringAsFixed(2)}% change).';
      
      // Get Supabase client
      final supabase = _getSupabaseClient();
      if (supabase == null) {
        debugPrint('⚠️ Cannot send notifications to all users: Supabase client not available');
        return;
      }

      // Fetch all user IDs from the users table
      debugPrint('📊 Fetching all users to send metal pricing notifications...');
      final usersResponse = await supabase
          .from('users')
          .select('id')
          .eq('role', 'user'); // Only send to regular users, not admins/merchants
      
      if (usersResponse == null || (usersResponse as List).isEmpty) {
        debugPrint('⚠️ No users found to send notifications');
        return;
      }

      final users = (usersResponse as List).cast<Map<String, dynamic>>();
      debugPrint('📧 Sending metal pricing notifications to ${users.length} users...');

      // Prepare notification data
      final notificationData = {
        'title': title,
        'message': message,
        'type': 'metal_pricing_change',
        'is_read': false,
        'created_at': DateTime.now().toIso8601String(),
        'data': {
          'metalType': metalType,
          'purity': purity,
          'oldRate': oldRate,
          'newRate': newRate,
          'changePercent': changePercent,
          'type': 'metal_pricing_change',
        },
      };

      // Send notification to each user
      int successCount = 0;
      int errorCount = 0;

      for (final user in users) {
        final userId = user['id']?.toString();
        if (userId == null || userId.isEmpty) continue;

        try {
          await supabase.from('notifications').insert({
            ...notificationData,
            'user_id': userId,
          });
          successCount++;
        } catch (e) {
          errorCount++;
          debugPrint('⚠️ Error sending notification to user $userId: $e');
        }
      }

      debugPrint('✅ Metal pricing notifications sent: $successCount successful, $errorCount failed');
      
      // Also save to current user's local storage if logged in
      final currentUserId = await _getCurrentUserId();
      if (currentUserId != null) {
        final notification = NotificationModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          title: title,
          message: message,
          type: NotificationType.metalPricingChange,
          createdAt: DateTime.now(),
          data: notificationData['data'] as Map<String, dynamic>?,
        );
        await addNotification(notification);
      }
    } catch (e) {
      debugPrint('❌ Error sending metal pricing notifications to all users: $e');
    }
  }

  // Transaction Notification
  static Future<void> sendTransactionNotification({
    required String transactionType, // 'payment', 'refund', 'transfer', 'deposit', 'withdrawal'
    required double amount,
    required String transactionId,
    String? description,
    String? orderId,
  }) async {
    String title;
    String message;
    String emoji;
    
    switch (transactionType.toLowerCase()) {
      case 'payment':
        title = 'Payment Successful! 💳';
        message = 'Your payment of ₹${amount.toStringAsFixed(2)} has been processed successfully.';
        emoji = '💳';
        break;
      case 'refund':
        title = 'Refund Processed! 💰';
        message = 'A refund of ₹${amount.toStringAsFixed(2)} has been processed to your account.';
        emoji = '💰';
        break;
      case 'transfer':
        title = 'Transfer Completed! 📤';
        message = 'You have transferred ₹${amount.toStringAsFixed(2)}${description != null ? " to $description" : ""}.';
        emoji = '📤';
        break;
      case 'deposit':
        title = 'Deposit Received! 💵';
        message = 'A deposit of ₹${amount.toStringAsFixed(2)} has been added to your account.';
        emoji = '💵';
        break;
      case 'withdrawal':
        title = 'Withdrawal Processed! 💸';
        message = 'Your withdrawal of ₹${amount.toStringAsFixed(2)} has been processed.';
        emoji = '💸';
        break;
      default:
        title = 'Transaction Update 📋';
        message = 'A transaction of ₹${amount.toStringAsFixed(2)} has been processed.';
        emoji = '📋';
    }
    
    if (transactionId.isNotEmpty) {
      message += ' Transaction ID: $transactionId';
    }
    
    if (orderId != null && orderId.isNotEmpty) {
      message += ' Order ID: $orderId';
    }

    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      message: message,
      type: NotificationType.transaction,
      createdAt: DateTime.now(),
      data: {
        'transactionType': transactionType,
        'amount': amount,
        'transactionId': transactionId,
        'orderId': orderId,
        'description': description,
        'type': 'transaction',
      },
    );

    await addNotification(notification);
  }

  // Order Status Update Notification
  static Future<void> sendOrderStatusUpdateNotification({
    required String orderId,
    required String orderStatus, // 'processing', 'shipped', 'delivered', 'cancelled'
    required String productName,
    String? trackingNumber,
  }) async {
    String title;
    String message;
    
    switch (orderStatus.toLowerCase()) {
      case 'processing':
        title = 'Order Processing! ⚙️';
        message = 'Your order for "$productName" (Order ID: $orderId) is being processed.';
        break;
      case 'shipped':
        title = 'Order Shipped! 🚚';
        message = 'Your order for "$productName" (Order ID: $orderId) has been shipped.${trackingNumber != null ? " Tracking: $trackingNumber" : ""}';
        break;
      case 'delivered':
        title = 'Order Delivered! ✅';
        message = 'Your order for "$productName" (Order ID: $orderId) has been delivered.';
        break;
      case 'cancelled':
        title = 'Order Cancelled! ❌';
        message = 'Your order for "$productName" (Order ID: $orderId) has been cancelled.';
        break;
      default:
        title = 'Order Update 📦';
        message = 'Your order for "$productName" (Order ID: $orderId) status has been updated to: $orderStatus';
    }

    final notification = NotificationModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      message: message,
      type: NotificationType.orderStatusUpdate,
      createdAt: DateTime.now(),
      data: {
        'orderId': orderId,
        'orderStatus': orderStatus,
        'productName': productName,
        'trackingNumber': trackingNumber,
        'type': 'order_status_update',
      },
    );

    await addNotification(notification);
  }
}




