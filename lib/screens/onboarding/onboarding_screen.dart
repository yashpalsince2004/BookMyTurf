import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  late AnimationController _bgController;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    // 20s background drift animation loop
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    // 3s button pulse animation loop
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      body: Stack(
        children: [
          // 1. Drifting Background Image
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                final double val = _bgController.value;
                final double scale = 1.05 + 0.05 * sin(val * 2 * pi);
                final double dx = 0.02 * cos(val * 2 * pi);
                final double dy = 0.02 * sin(val * 2 * pi);

                return Transform.translate(
                  offset: Offset(
                    dx * MediaQuery.of(context).size.width,
                    dy * MediaQuery.of(context).size.height,
                  ),
                  child: Transform.scale(
                    scale: scale,
                    child: Image.network(
                      'https://lh3.googleusercontent.com/aida-public/AB6AXuB4fMKPT1i3eLhOoFKoQS_DJM4qFXQrf6g1d8aLT4xBJG-ISDqI1vsKixbacSPkiYIaZBwJy_4In5ma4YgSWtKeZYEs0VMMnCh5uNeCTprqBG4jiTvRWylGEZdOl-eCLr3UpDJ1yMgJcYCA5ujmtM-DWp_ldKIx2ZmnWtQp8iTJP_3Euu3lTZ-WTdMKmSd0VHFQExHU7A9RPotALp0d2ASbRQHOlCJuk-PdaRBAml_N8Zrl1k2F0tUx-Lqbnva8PWvdibHakmZQ4geE',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: const Color(0xFF131313),
                        child: const Center(
                          child: Icon(
                            Icons.sports_soccer,
                            color: Color(0xFFCCFF00),
                            size: 80,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // 2. Dark Progressive Gradient Overlay & Subtle Blur
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF131313).withOpacity(0.2),
                    const Color(0xFF131313).withOpacity(0.6),
                    const Color(0xFF131313),
                  ],
                ),
              ),
            ),
          ),

          // 3. Main Content Column
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Top Spacer (or Logo if needed)
                  const SizedBox(height: 20),

                  // Center Slogan with Perspective 3D Tilt
                  Transform(
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001) // perspective
                      ..rotateX(10 * pi / 180)
                      ..rotateY(-15 * pi / 180)
                      ..setEntry(0, 1, tan(-5 * pi / 180)),
                    alignment: Alignment.center,
                    child: Text(
                      "DOMINATE\nTHE PITCH",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 54,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: const Color(0xFFCCFF00),
                        height: 1.1,
                        shadows: [
                          Shadow(
                            color: Colors.black.withOpacity(0.5),
                            offset: const Offset(4, 4),
                            blurRadius: 4,
                          ),
                          Shadow(
                            color: const Color(0xFFCCFF00).withOpacity(0.8),
                            offset: Offset.zero,
                            blurRadius: 15,
                          ),
                          Shadow(
                            color: const Color(0xFFCCFF00).withOpacity(0.4),
                            offset: Offset.zero,
                            blurRadius: 35,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Bottom Pulsing Call to Action Button
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24.0),
                    child: AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        final double val = _pulseController.value;
                        final double scale = 1.0 + 0.02 * sin(val * 2 * pi);
                        final double glow = 15 + 15 * sin(val * 2 * pi);

                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9999),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFCCFF00).withOpacity(
                                    0.3 + 0.2 * sin(val * 2 * pi),
                                  ),
                                  blurRadius: glow,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: () {
                                HapticFeedback.mediumImpact();
                                Navigator.pushReplacementNamed(context, '/login');
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFCCFF00),
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                elevation: 0,
                              ),
                              child: const Text(
                                "LET'S GO",
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
