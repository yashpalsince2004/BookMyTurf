import 'package:flutter/physics.dart';

class IosSpring {
  static SpringSimulation smooth({
    double from = 0,
    double to = 1,
    double velocity = 0,
  }) {
    return SpringSimulation(
      const SpringDescription(
        mass: 1.35, // heavier feel (iOS-like)
        stiffness: 280, // softer response
        damping: 32, // smooth settling, no snap
      ),
      from,
      to,
      velocity,
    );
  }
}
