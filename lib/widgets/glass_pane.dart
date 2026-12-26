import 'package:flutter/material.dart';

class GlassPane extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final bool useBlur;
  final bool forceLiquidGlass;

  const GlassPane({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 16,
    this.width,
    this.height,
    this.onTap,
    this.color,
    this.borderColor,
    this.useBlur = true,
    this.forceLiquidGlass = false,
  });

  @override
  Widget build(BuildContext context) {
    // Plain flat card style - minimal and high performance
    final effectiveColor = color ?? const Color(0xFF1E1E1E);
    
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: effectiveColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? Colors.white.withOpacity(0.08),
          width: 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Padding(
            padding: padding ?? const EdgeInsets.all(12),
            child: child,
          ),
        ),
      ),
    );
  }
}
