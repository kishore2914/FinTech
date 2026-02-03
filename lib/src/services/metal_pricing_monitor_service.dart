import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import '../data/supabase_service.dart';
import 'notification_service.dart';
import 'push_notification_service.dart';

/// Service to monitor metal pricing changes and send notifications
class MetalPricingMonitorService {
  static MetalPricingMonitorService? _instance;
  static MetalPricingMonitorService get instance {
    _instance ??= MetalPricingMonitorService._();
    return _instance!;
  }

  MetalPricingMonitorService._();

  Timer? _monitoringTimer;
  Map<String, Map<String, double>>? _lastKnownRates;
  bool _isMonitoring = false;
  static const Duration _checkInterval = Duration(minutes: 15); // Check every 15 minutes

  /// Start monitoring metal pricing changes
  Future<void> startMonitoring() async {
    if (_isMonitoring) {
      debugPrint('⚠️ Metal pricing monitor is already running');
      return;
    }

    debugPrint('🔔 Starting metal pricing monitor...');
    _isMonitoring = true;

    // Load initial rates
    await _loadInitialRates();

    // Start periodic checking
    _monitoringTimer = Timer.periodic(_checkInterval, (_) async {
      await _checkForRateChanges();
    });

    debugPrint('✅ Metal pricing monitor started (checking every ${_checkInterval.inMinutes} minutes)');
  }

  /// Stop monitoring
  void stopMonitoring() {
    if (!_isMonitoring) {
      return;
    }

    debugPrint('🛑 Stopping metal pricing monitor...');
    _monitoringTimer?.cancel();
    _monitoringTimer = null;
    _isMonitoring = false;
    debugPrint('✅ Metal pricing monitor stopped');
  }

  /// Load initial rates to compare against
  Future<void> _loadInitialRates() async {
    try {
      final supabaseService = SupabaseService();
      _lastKnownRates = await supabaseService.fetchMetalPricing(forceRefresh: true);
      debugPrint('📊 Loaded initial metal rates for monitoring');
      if (_lastKnownRates != null && _lastKnownRates!.isNotEmpty) {
        _lastKnownRates!.forEach((metal, purities) {
          debugPrint('   $metal: ${purities.length} purities');
        });
      }
    } catch (e) {
      debugPrint('❌ Error loading initial metal rates: $e');
    }
  }

  /// Check for rate changes and send notifications
  /// Fetches current rates from the metal_pricing table in Supabase
  /// Compares with last known rates and sends notifications to all users if changes detected
  Future<void> _checkForRateChanges() async {
    try {
      debugPrint('🔍 Checking for metal pricing changes...');
      debugPrint('📊 Fetching latest rates from metal_pricing table...');
      
      final supabaseService = SupabaseService();
      // Fetch current rates from metal_pricing table (force refresh to get latest)
      final currentRates = await supabaseService.fetchMetalPricing(forceRefresh: true);

      if (_lastKnownRates == null || _lastKnownRates!.isEmpty) {
        // First time checking, just store current rates
        _lastKnownRates = currentRates;
        debugPrint('📊 First check complete, storing current rates as baseline');
        return;
      }

      // Compare rates and send notifications for changes
      final changesDetected = <Map<String, dynamic>>[];

      for (final metalType in currentRates.keys) {
        final currentPurities = currentRates[metalType] ?? {};
        final lastPurities = _lastKnownRates![metalType] ?? {};

        for (final purity in currentPurities.keys) {
          final currentRate = currentPurities[purity] ?? 0.0;
          final lastRate = lastPurities[purity];

          if (lastRate != null && lastRate > 0) {
            // Check if rate changed (more than 0.1% change to avoid noise)
            final changePercent = ((currentRate - lastRate) / lastRate * 100).abs();
            
            if (changePercent > 0.1) {
              changesDetected.add({
                'metalType': metalType,
                'purity': purity,
                'oldRate': lastRate,
                'newRate': currentRate,
              });
              
              debugPrint('📊 Rate change detected: $metalType ($purity) - ₹$lastRate → ₹$currentRate (${changePercent.toStringAsFixed(2)}% change)');
            }
          }
        }
      }

      // Send notifications to ALL users for each change
      for (final change in changesDetected) {
        final metalType = change['metalType'] as String;
        final purity = change['purity'] as String;
        final oldRate = change['oldRate'] as double;
        final newRate = change['newRate'] as double;
        
        // Send notification to all users in the database
        await NotificationService.sendMetalPricingChangeNotificationToAllUsers(
          metalType: metalType,
          purity: purity,
          oldRate: oldRate,
          newRate: newRate,
        );

        // Also send push notification to current user (if logged in)
        final changePercent = ((newRate - oldRate) / oldRate * 100);
        final changeDirection = newRate > oldRate ? 'increased' : 'decreased';
        
        await PushNotificationService.showLocalNotification(
          title: 'Metal Rate Update 📊',
          body: '$metalType ($purity) rate has $changeDirection by ${changePercent.abs().toStringAsFixed(2)}%',
        );
      }

      // Update last known rates
      _lastKnownRates = currentRates;

      if (changesDetected.isNotEmpty) {
        debugPrint('✅ Sent ${changesDetected.length} metal pricing change notification(s)');
      } else {
        debugPrint('✅ No rate changes detected');
      }
    } catch (e) {
      debugPrint('❌ Error checking for metal pricing changes: $e');
    }
  }

  /// Manually check for rate changes (useful for testing or immediate checks)
  Future<void> checkNow() async {
    await _checkForRateChanges();
  }

  /// Check if monitoring is active
  bool get isMonitoring => _isMonitoring;
}

