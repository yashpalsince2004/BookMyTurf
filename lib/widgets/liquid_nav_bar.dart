import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'liquid_nav_item.dart';

class LiquidNavBar extends StatefulWidget {
  final List<LiquidNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final Color accent;

  const LiquidNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.accent = const Color(0xFF3DDC84),
  });

  @override
  State<LiquidNavBar> createState() => _LiquidNavBarState();
}

class _LiquidNavBarState extends State<LiquidNavBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  // We track the logical "position" (0.0 to 1.0) along the track
  // 0.0 = Item 0, 1.0 = Item (N-1)
  // No, actually mapping 0..1 to the full range is better for the slider

  @override
  void initState() {
    super.initState();
    // Bounded controller as requested
    _controller = AnimationController(
      vsync: this,
      lowerBound: 0,
      upperBound: 1,
      value: _getIndexPosition(widget.selectedIndex),
    );
  }

  @override
  void didUpdateWidget(covariant LiquidNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      _animateTo(_getIndexPosition(widget.selectedIndex));
    }
  }

  double _getIndexPosition(int index) {
    if (widget.items.isEmpty) return 0.0;
    if (widget.items.length == 1) return 0.5; // Center if single?
    return index / (widget.items.length - 1);
  }

  void _animateTo(double targetPos) {
    _controller.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1.4, stiffness: 260, damping: 30),
        _controller.value,
        targetPos,
        _controller.velocity,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // 1. Liquid Acrylic Base (static)
  Widget _acrylicBase(double width) {
    return Container(
      height: 72,
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        color: const Color(0xFF1A2B24).withOpacity(0.55),
        border: Border.all(color: Colors.white.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 32,
            offset: const Offset(0, 18),
          ),
        ],
      ),
    );
  }

  // 2. Liquid Lens (The Moving Layer)
  Widget _liquidLens({
    required double x,
    required double width,
    required double lensWidth,
  }) {
    return Positioned(
      left: x,
      top: 10, // Vertically centered roughly (72 - 52) / 2 = 10
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            inner: ColorFilter.matrix(<double>[
              1.15,
              0,
              0,
              0,
              0,
              0,
              1.15,
              0,
              0,
              0,
              0,
              0,
              1.15,
              0,
              0,
              0,
              0,
              0,
              1,
              0,
            ]),
          ),
          child: Container(
            height: 52,
            width: lensWidth,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08), // Very subtle tint
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalWidth = MediaQuery.of(context).size.width * 0.85;
    final padding = 12.0;
    final availableWidth = totalWidth - (padding * 2);

    // Dynamic item width calculation to prevent overflow
    final itemCount = widget.items.length;
    final itemWidth = availableWidth / itemCount;
    final lensWidth = itemWidth * 0.95; // Lens slightly smaller than slot

    // Lens movement range
    final xRange = availableWidth - lensWidth;

    return Positioned(
      bottom: 24,
      left: 0,
      right: 0,
      child: Center(
        child: SizedBox(
          width: totalWidth,
          height: 72,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              // Layer 1: Static Acrylic Base
              _acrylicBase(totalWidth),

              // Layer 2: Moving Liquid Lens
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final t = _controller.value;
                  final x = padding + (t * xRange);
                  return _liquidLens(
                    x: x,
                    width: totalWidth,
                    lensWidth: lensWidth,
                  );
                },
              ),

              // Layer 3: Foreground Icons
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(widget.items.length, (index) {
                    final isSelected = widget.selectedIndex == index;

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        widget.onChanged(index);
                      },
                      child: SizedBox(
                        width: itemWidth,
                        height: 72,
                        child: Center(
                          child: Icon(
                            widget.items[index].icon,
                            color: isSelected ? widget.accent : Colors.white70,
                            size: 24,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
