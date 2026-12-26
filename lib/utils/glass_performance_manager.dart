import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:battery_plus/battery_plus.dart';
import '../config/liquid_glass_config.dart';

/// Manages runtime performance monitoring and adaptive glass fallback.
///
/// This singleton:
/// - Monitors FPS during glass rendering
/// - Detects battery saver mode
/// - Automatically switches to FakeGlass when performance degrades
/// - Provides performance metrics for debugging
///
/// Usage:
/// ```dart
/// // Start monitoring when app launches
/// GlassPerformanceManager.instance.startMonitoring();
///
/// // Check if we should use FakeGlass
/// if (GlassPerformanceManager.instance.shouldUseFakeGlass) {
///   return FakeGlass(...);
/// }
/// ```
class GlassPerformanceManager {
  GlassPerformanceManager._();

  static final GlassPerformanceManager instance = GlassPerformanceManager._();

  // ===========================================
  // STATE
  // ===========================================

  bool _isMonitoring = false;
  double _averageFPS = 60.0;
  bool _isLowPerformanceMode = false;
  bool _isBatterySaverActive = false;

  final List<double> _fpsHistory = [];
  static const int _maxFPSHistory = 30; // 30 frames for averaging

  Timer? _batteryCheckTimer;
  final Battery _battery = Battery();

  // ===========================================
  // GETTERS
  // ===========================================

  /// Current average FPS over the last 30 frames.
  double get averageFPS => _averageFPS;

  /// Returns true if performance is degraded and FakeGlass should be used.
  bool get shouldUseFakeGlass {
    // Platform not supported
    if (!LiquidGlassConfig.isPlatformSupported) return true;

    // Manual low performance mode
    if (_isLowPerformanceMode) return true;

    // Battery saver active
    if (_isBatterySaverActive) return true;

    // FPS below threshold
    if (_averageFPS < LiquidGlassConfig.fallbackFPSThreshold) return true;

    return false;
  }

  /// Returns true if monitoring is active.
  bool get isMonitoring => _isMonitoring;

  /// Returns true if battery saver mode is active.
  bool get isBatterySaverActive => _isBatterySaverActive;

  // ===========================================
  // MONITORING CONTROL
  // ===========================================

  /// Starts performance monitoring.
  ///
  /// Call this once in main.dart after app initialization.
  void startMonitoring() {
    if (_isMonitoring) return;

    _isMonitoring = true;
    _startFPSMonitoring();
    _startBatteryMonitoring();

    if (kDebugMode) {
      print('✅ Glass Performance Monitoring Started');
    }
  }

  /// Stops performance monitoring.
  void stopMonitoring() {
    _isMonitoring = false;
    _batteryCheckTimer?.cancel();
    _batteryCheckTimer = null;

    if (kDebugMode) {
      print('⏹️ Glass Performance Monitoring Stopped');
    }
  }

  /// Manually force low performance mode (for testing).
  void setLowPerformanceMode(bool enabled) {
    _isLowPerformanceMode = enabled;

    if (kDebugMode) {
      print('⚠️ Low Performance Mode: ${enabled ? "ENABLED" : "DISABLED"}');
    }
  }

  // ===========================================
  // FPS MONITORING
  // ===========================================

  void _startFPSMonitoring() {
    // Use SchedulerBinding to track frame rendering times
    SchedulerBinding.instance.addPostFrameCallback(_onFrameComplete);
  }

  Duration? _lastFrameTime;

  void _onFrameComplete(Duration timeStamp) {
    if (!_isMonitoring) return;

    if (_lastFrameTime != null) {
      final frameDuration = timeStamp - _lastFrameTime!;
      final fps = 1000000.0 / frameDuration.inMicroseconds; // Convert to FPS

      _fpsHistory.add(fps);

      // Keep only last N frames
      if (_fpsHistory.length > _maxFPSHistory) {
        _fpsHistory.removeAt(0);
      }

      // Calculate average
      _averageFPS = _fpsHistory.reduce((a, b) => a + b) / _fpsHistory.length;

      // Debug logging (throttled)
      if (kDebugMode && _fpsHistory.length % 30 == 0) {
        _debugLogPerformance();
      }
    }

    _lastFrameTime = timeStamp;

    // Schedule next frame callback
    SchedulerBinding.instance.addPostFrameCallback(_onFrameComplete);
  }

  // ===========================================
  // BATTERY MONITORING
  // ===========================================

  void _startBatteryMonitoring() {
    // Check battery state every 10 seconds
    _batteryCheckTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _checkBatteryState(),
    );

    // Check immediately
    _checkBatteryState();
  }

  Future<void> _checkBatteryState() async {
    try {
      // Check if battery saver mode is active
      final batteryState = await _battery.batteryState;
      final batteryLevel = await _battery.batteryLevel;

      // Battery saver typically activates at low battery
      // We'll consider < 20% as performance-critical
      _isBatterySaverActive =
          batteryLevel < 20 && batteryState != BatteryState.charging;

      if (kDebugMode && _isBatterySaverActive) {
        print('🔋 Low Battery Detected: $batteryLevel% - Using FakeGlass');
      }
    } catch (e) {
      // Battery API not available on this platform
      if (kDebugMode) {
        print('⚠️ Battery monitoring unavailable: $e');
      }
    }
  }

  // ===========================================
  // DEBUG HELPERS
  // ===========================================

  void _debugLogPerformance() {
    final status = shouldUseFakeGlass ? '🔴 FAKE' : '🟢 REAL';
    print('FPS: ${_averageFPS.toStringAsFixed(1)} | Mode: $status');
  }

  /// Prints current performance metrics (debug only).
  void debugPrintMetrics() {
    if (!kDebugMode) return;

    print('=== Glass Performance Metrics ===');
    print('Average FPS: ${_averageFPS.toStringAsFixed(2)}');
    print('Monitoring: $_isMonitoring');
    print('Low Performance Mode: $_isLowPerformanceMode');
    print('Battery Saver: $_isBatterySaverActive');
    print('Should Use FakeGlass: $shouldUseFakeGlass');
    print('================================');
  }

  /// Resets all performance metrics (for testing).
  void resetMetrics() {
    _fpsHistory.clear();
    _averageFPS = 60.0;
    _isLowPerformanceMode = false;
  }
}
