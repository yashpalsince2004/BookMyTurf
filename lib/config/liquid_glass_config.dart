import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Centralized configuration for liquid glass effects across the application.
///
/// This class provides:
/// - Platform validation (iOS/Android only)
/// - Shared LiquidGlassSettings instances
/// - Performance-aware defaults
/// - Device capability detection
class LiquidGlassConfig {
  LiquidGlassConfig._();

  // ===========================================
  // PLATFORM DETECTION
  // ===========================================

  /// Returns true if the current platform supports Impeller rendering.
  /// Only iOS and Android are supported (not web, Windows, Linux, macOS).
  static bool get isPlatformSupported {
    if (kIsWeb) return false;
    return Platform.isIOS || Platform.isAndroid;
  }

  /// Returns true if we should force FakeGlass mode.
  /// This is determined by platform support and device capability.
  static bool get shouldUseFakeGlassOnly {
    // Platform check
    if (!isPlatformSupported) return true;

    // Device capability check (low-end devices)
    // In production, you'd check actual device specs
    // For now, we'll use runtime performance monitoring
    return false;
  }

  // ===========================================
  // SHARED SETTINGS
  // ===========================================

  /// Default settings for general-purpose glass elements.
  ///
  /// Used for: cards, panels, buttons, chips
  /// Performance: Medium (static elements only)
  static LiquidGlassSettings get defaultSettings => const LiquidGlassSettings(
    // Conservative blur for mid-range devices
    blur: 8.0,
    // Subtle saturation boost (Apple-like aesthetic)
    saturation: 1.15,
    // Thickness for glass depth
    thickness: 14.0,
  );

  /// Settings optimized for navigation bar with moving lens.
  ///
  /// Used for: LiquidNavBar animated lens
  /// Performance: High (single animated element)
  static LiquidGlassSettings get navBarSettings => const LiquidGlassSettings(
    // Slightly higher blur for premium feel
    blur: 10.0,
    saturation: 1.2,
    thickness: 18.0,
  );

  /// Settings for app bar (pinned, static).
  ///
  /// Used for: SliverAppBar, static headers
  /// Performance: Low (no animation, static)
  static LiquidGlassSettings get appBarSettings => const LiquidGlassSettings(
    // Lower blur since it's large area
    blur: 6.0,
    saturation: 1.1,
    thickness: 10.0,
  );

  /// Minimal settings for input fields and subtle elements.
  ///
  /// Used for: text fields, search bars
  /// Performance: Very Low (minimal effect)
  static LiquidGlassSettings get minimalSettings =>
      const LiquidGlassSettings(blur: 4.0, saturation: 1.05, thickness: 8.0);
  // ===========================================
  // SHAPE PRESETS
  // ===========================================

  /// Premium rounded superellipse shape (Apple-style).
  ///
  /// Recommended for: cards, panels, primary UI elements
  static LiquidRoundedSuperellipse cardShape({double radius = 24}) {
    return LiquidRoundedSuperellipse(borderRadius: radius);
  }

  /// Small rounded superellipse for chips and buttons.
  static LiquidRoundedSuperellipse chipShape({double radius = 16}) {
    return LiquidRoundedSuperellipse(borderRadius: radius);
  }

  // Note: LiquidCircle is not available in liquid_glass_renderer v0.2.0-dev.4
  // Use LiquidRoundedSuperellipse with very high radius for circular shapes

  // ===========================================
  // THICKNESS PRESETS
  // ===========================================

  /// Standard thickness for most glass elements.
  static const double standardThickness = 14.0;

  /// Thicker glass for prominent elements (nav bar, hero cards).
  static const double prominentThickness = 18.0;

  /// Thinner glass for subtle elements (app bar, overlays).
  static const double subtleThickness = 10.0;

  /// Minimal thickness for text/icon glassify effects.
  /// WARNING: Glassify should ONLY be used for text/icons, not shapes.
  static const double glassifyThickness = 4.0;

  // ===========================================
  // COLOR PRESETS
  // ===========================================

  /// Standard glass tint (subtle white).
  static const Color standardTint = Color(0x1AFFFFFF); // 10% white

  /// Themed glass tint (subtle green for BookMyTurf).
  static const Color themedTint = Color(0x143DDC84); // 8% green accent

  /// Dark glass tint for light backgrounds.
  static const Color darkTint = Color(0x1A000000); // 10% black

  // ===========================================
  // PERFORMANCE THRESHOLDS
  // ===========================================

  /// Target FPS for smooth glass rendering.
  static const double targetFPS = 60.0;

  /// FPS threshold below which we switch to FakeGlass.
  static const double fallbackFPSThreshold = 45.0;

  /// Maximum texture memory spike allowed (MB).
  static const double maxTextureMemoryMB = 50.0;

  /// Maximum number of shapes in a LiquidGlassBlendGroup.
  /// GPU constraint: keep ≤ 4 for safety.
  static const int maxBlendGroupShapes = 4;

  // ===========================================
  // USAGE GUIDELINES
  // ===========================================

  /// Returns true if a scrolling context should use FakeGlass.
  ///
  /// Rule: Always use FakeGlass for scrolling lists to maintain 60fps.
  static bool shouldUseFakeGlassInScrollContext(bool isScrolling) {
    return isScrolling;
  }

  /// Returns true if an off-screen widget should use FakeGlass.
  ///
  /// Rule: Off-screen widgets don't need real glass (not visible).
  static bool shouldUseFakeGlassOffScreen(bool isVisible) {
    return !isVisible;
  }

  // ===========================================
  // DEBUG HELPERS
  // ===========================================

  /// Logs current configuration to console (debug mode only).
  static void debugPrintConfig() {
    if (kDebugMode) {
      print('=== Liquid Glass Configuration ===');
      print('Platform Supported: $isPlatformSupported');
      print('Force FakeGlass: $shouldUseFakeGlassOnly');
      print('Platform: ${Platform.operatingSystem}');
      print('================================');
    }
  }
}
