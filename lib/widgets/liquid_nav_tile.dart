import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'spring_controller.dart';
import 'dart:ui';

class LiquidNavTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color accent;

  const LiquidNavTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.accent,
  });

  @override
  State<LiquidNavTile> createState() => _LiquidNavTileState();
}

class _LiquidNavTileState extends State<LiquidNavTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      lowerBound: 0,
      upperBound: 1,
    );
    _controller.value = widget.selected ? 1 : 0;
  }

  @override
  void didUpdateWidget(covariant LiquidNavTile oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.selected != widget.selected) {
      _controller.animateWith(
        IosSpring.smooth(
          from: _controller.value,
          to: widget.selected ? 1 : 0,
          velocity: _controller.velocity,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) {
          final t = _controller.value.clamp(0.0, 1.0);

          return Container(
            height: 48,
            width: lerpDouble(48, 110, t),
            padding: EdgeInsets.lerp(
              EdgeInsets.zero,
              const EdgeInsets.symmetric(horizontal: 10),
              t,
            ),
            decoration: BoxDecoration(
              color: Color.lerp(
                Colors.transparent,
                widget.accent.withOpacity(0.18),
                t,
              ),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisAlignment: t > 0.5
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                Icon(
                  widget.icon,
                  size: 24,
                  color: Color.lerp(Colors.white70, widget.accent, t),
                ),
                if (t > 0.2) ...[
                  SizedBox(width: lerpDouble(0, 6, t)),
                  Flexible(
                    child: Opacity(
                      opacity: t,
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: TextStyle(
                          color: widget.accent,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
