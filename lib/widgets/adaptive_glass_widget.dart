import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import '../config/liquid_glass_config.dart';
import '../utils/glass_performance_manager.dart';

/// Rendering modes for adaptive glass widget.
enum GlassMode {
  /// Automatically choose based on performance and context.
  auto,

  /// Force real LiquidGlass (use with caution).
  real,

  /// Force FakeGlass for performance.
  fake,
}

/// Smart wrapper that automatically chooses between LiquidGlass and FakeGlass.
///
/// Decision logic:
/// 1. Platform unsupported → FakeGlass
/// 2. Performance degraded → FakeGlass
/// 3. forceMode = fake → FakeGlass
/// 4. forceMode = real → LiquidGlass (risky, use carefully)
/// 5. Otherwise → Auto-detect based on context
///
/// Usage:
/// ```dart
/// // Auto mode (recommended)
/// AdaptiveGlassWidget(
///   shape: LiquidGlassConfig.cardShape(),
///   thickness: LiquidGlassConfig.standardThickness,
///   child: MyContent(),
/// )
///
/// // Force fake (scrolling lists)
/// AdaptiveGlassWidget(
///   forceMode: GlassMode.fake,
///   shape: LiquidGlassConfig.cardShape(),
///   thickness: LiquidGlassConfig.standardThickness,
///   child: MyContent(),
/// )
/// ```
class AdaptiveGlassWidget extends StatelessWidget {
  final Widget child;
  final LiquidShape shape;
  final Color? tint;
  final GlassMode forceMode;
  final bool glassContainsChild;

  /// Optional custom settings. If null, uses LiquidGlassConfig.defaultSettings.
  final LiquidGlassSettings? settings;

  const AdaptiveGlassWidget({
    super.key,
    required this.child,
    required this.shape,
    this.tint,
    this.forceMode = GlassMode.auto,
    this.glassContainsChild = true,
    this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final shouldUseFake = _shouldUseFakeGlass();
    final effectiveTint = tint ?? LiquidGlassConfig.standardTint;

    if (shouldUseFake) {
      return _buildFakeGlass(effectiveTint);
    } else {
      return _buildRealGlass(effectiveTint);
    }
  }

  // ===========================================
  // DECISION LOGIC
  // ===========================================

  bool _shouldUseFakeGlass() {
    // Force mode override
    if (forceMode == GlassMode.fake) return true;
    if (forceMode == GlassMode.real) return false;

    // Auto mode decision
    // 1. Platform check
    if (!LiquidGlassConfig.isPlatformSupported) return true;

    // 2. Performance check
    if (GlassPerformanceManager.instance.shouldUseFakeGlass) return true;

    // 3. Default to real glass if all checks pass
    return false;
  }

  // ===========================================
  // BUILDERS
  // ===========================================

  Widget _buildRealGlass(Color effectiveTint) {
    final effectiveSettings = settings ?? LiquidGlassConfig.defaultSettings;

    return LiquidGlass.withOwnLayer(
      shape: shape,
      glassContainsChild: glassContainsChild,
      settings: effectiveSettings,
      child: Container(
        decoration: BoxDecoration(
          // Subtle tint overlay
          color: effectiveTint,
          // Border matching shape
          border: Border.all(color: Colors.white.withOpacity(0.2), width: 0.5),
          borderRadius: _extractBorderRadius(),
        ),
        child: child,
      ),
    );
  }

  Widget _buildFakeGlass(Color effectiveTint) {
    final effectiveSettings = settings ?? LiquidGlassConfig.defaultSettings;

    return FakeGlass(
      shape: shape,
      settings: effectiveSettings,
      child: Container(
        decoration: BoxDecoration(
          // Slightly more opaque tint for FakeGlass (no real blur)
          color: effectiveTint.withOpacity(
            (effectiveTint.opacity * 1.5).clamp(0.0, 0.3),
          ),
          border: Border.all(color: Colors.white.withOpacity(0.15), width: 0.5),
          borderRadius: _extractBorderRadius(),
        ),
        child: child,
      ),
    );
  }

  // ===========================================
  // HELPERS
  // ===========================================

  /// Extracts BorderRadius from LiquidShape for decoration.
  BorderRadius? _extractBorderRadius() {
    if (shape is LiquidRoundedSuperellipse) {
      final superellipse = shape as LiquidRoundedSuperellipse;
      return BorderRadius.circular(superellipse.borderRadius);
    }
    // For circles and other shapes, return null (handled by shape itself)
    return null;
  }
}

/// Convenience widget for common glass card pattern.
///
/// Automatically uses FakeGlass in scrolling contexts.
class GlassCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final bool isInScrollView;
  final Color? tint;
  final EdgeInsets? padding;
  final LiquidGlassSettings? settings;

  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 24.0,
    this.isInScrollView = false,
    this.tint,
    this.padding,
    this.settings,
  });

  @override
  Widget build(BuildContext context) {
    return AdaptiveGlassWidget(
      shape: LiquidGlassConfig.cardShape(radius: borderRadius),
      tint: tint,
      // Use FakeGlass for scrolling lists (performance)
      forceMode: isInScrollView ? GlassMode.fake : GlassMode.auto,
      settings: settings,
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

/// Convenience widget for glass chip/button pattern.
class GlassChip extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final VoidCallback? onTap;
  final EdgeInsets? padding;
  final LiquidGlassSettings? settings;

  const GlassChip({
    super.key,
    required this.child,
    this.borderRadius = 16.0,
    this.onTap,
    this.padding,
    this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final glassWidget = AdaptiveGlassWidget(
      shape: LiquidGlassConfig.chipShape(radius: borderRadius),
      settings: settings ?? LiquidGlassConfig.minimalSettings,
      child: Padding(
        padding:
            padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: child,
      ),
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: glassWidget);
    }

    return glassWidget;
  }
}
