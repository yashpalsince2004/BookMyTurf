import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ─────────────────────────────────────────────────────────
/// Analytics Tracking Service
/// Logs booking-funnel events locally and exposes
/// them via a Riverpod provider for testability.
/// ─────────────────────────────────────────────────────────

// Funnel event names
abstract class FunnelEvent {
  static const viewTurf = 'funnel_start_view_turf';
  static const selectSlots = 'funnel_select_slots';
  static const confirmBooking = 'funnel_confirm_booking';
  static const initiatePayment = 'funnel_initiate_payment';
  static const bookingSuccess = 'funnel_booking_success';
  static const bookingFailed = 'funnel_booking_failed';
}

class AnalyticsService {
  static const String _cacheKey = 'analytics_funnel_log';

  /// Log a funnel event with optional metadata.
  Future<void> logEvent(String eventName, {Map<String, dynamic>? params}) async {
    final event = {
      'event': eventName,
      'timestamp': DateTime.now().toIso8601String(),
      if (params != null) ...params,
    };

    debugPrint('📊 [Analytics] $eventName ${params ?? ''}');

    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getStringList(_cacheKey) ?? [];
      existing.add(jsonEncode(event));
      await prefs.setStringList(_cacheKey, existing);
    } catch (e) {
      debugPrint('📊 [Analytics] Cache write error: $e');
    }
  }

  /// Read all cached funnel events.
  Future<List<Map<String, dynamic>>> readLog() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_cacheKey) ?? [];
      return raw.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
    } catch (e) {
      debugPrint('📊 [Analytics] Cache read error: $e');
      return [];
    }
  }

  /// Clear the funnel log.
  Future<void> clearLog() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
  }
}

// ── Riverpod Provider ────────────────────────────────────
final analyticsServiceProvider = Provider<AnalyticsService>((ref) {
  return AnalyticsService();
});
