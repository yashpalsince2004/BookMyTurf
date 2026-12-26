import 'dart:ui';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lottie/lottie.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'dart:async';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  String? _loadingProvider;
  bool _showLoadingOverlay = false;
  bool _isAnimatingOut = false;
  bool _obscurePassword = true;

  late AnimationController _entranceController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late AnimationController _lottieController;

  @override
  void initState() {
    super.initState();
    _preCacheAssets();

    _lottieController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutQuart,
    ));

    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
    ));

    _entranceController.forward();
  }

  void _preCacheAssets() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      precacheImage(const AssetImage("assets/images/turf_bg.png"), context);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _entranceController.dispose();
    _lottieController.dispose();
    super.dispose();
  }

  // ------------------------------------
  // AUTH HANDLERS
  // ------------------------------------

  Future<void> _handleEmailSignIn() async {
    if (!_formKey.currentState!.validate()) return;
    if (_loadingProvider != null) return;

    setState(() {
      _loadingProvider = 'email';
    });

    try {
      // 1. Slide card down
      setState(() {
        _isAnimatingOut = true;
      });

      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;

      // 2. Show Lottie loader
      setState(() => _showLoadingOverlay = true);
      _lottieController.reset();
      final animationFuture = _lottieController.forward();

      // 3. Attempt sign in
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      if (credential.user != null && mounted) {
        await animationFuture;
        Navigator.pushReplacementNamed(context, "/home");
      } else {
        _resetUI();
      }
    } on FirebaseAuthException catch (e) {
      _resetUI();
      _showSnackBar(e.message ?? "Sign In failed", isError: true);
    } catch (e) {
      _resetUI();
      _showSnackBar("An unexpected error occurred", isError: true);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_loadingProvider != null) return;

    setState(() {
      _loadingProvider = 'google';
      _isAnimatingOut = true;
    });

    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    setState(() => _showLoadingOverlay = true);
    _lottieController.reset();
    final animationFuture = _lottieController.forward();

    try {
      final loginResult = await signInWithGoogle();
      if (loginResult != null && mounted) {
        await animationFuture;
        Navigator.pushReplacementNamed(context, "/home");
      } else {
        _resetUI();
      }
    } catch (e) {
      _resetUI();
      if (mounted) _showSnackBar("Google Login failed.", isError: true);
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_loadingProvider != null) return;

    setState(() {
      _loadingProvider = 'apple';
      _isAnimatingOut = true;
    });

    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    setState(() => _showLoadingOverlay = true);
    _lottieController.reset();
    final animationFuture = _lottieController.forward();

    try {
      final loginResult = await signInWithApple();
      if (loginResult != null && mounted) {
        await animationFuture;
        Navigator.pushReplacementNamed(context, "/home");
      } else {
        _resetUI();
      }
    } catch (e) {
      _resetUI();
      if (mounted) _showSnackBar("Apple Login failed.", isError: true);
    }
  }

  void _resetUI() {
    if (!mounted) return;
    _lottieController.stop();
    _lottieController.reset();
    setState(() {
      _isAnimatingOut = false;
      _showLoadingOverlay = false;
      _loadingProvider = null;
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Helper APIs for Google & Apple SignIn
  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      return await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      debugPrint("Google Sign In Error: $e");
      rethrow;
    }
  }

  Future<UserCredential?> signInWithApple() async {
    try {
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final OAuthCredential credential = OAuthProvider("apple.com").credential(
        idToken: appleCredential.identityToken,
        accessToken: appleCredential.authorizationCode,
      );

      return await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      debugPrint("Apple Sign In Error: $e");
      rethrow;
    }
  }

  // ------------------------------------
  // UI BUILD
  // ------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Background image + overlay gradient + mesh watermark
          Positioned.fill(
            child: AnimatedScale(
              scale: _isAnimatingOut ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 1500),
              curve: Curves.easeInOut,
              child: Container(
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage("assets/images/turf_bg.png"),
                    fit: BoxFit.cover,
                    opacity: 0.15,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.8),
                        const Color(0xFF131313),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Stadium light glow
          Positioned(
            top: -100,
            left: 0,
            right: 0,
            child: Container(
              height: 300,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFCCFF00).withOpacity(0.12),
                    Colors.transparent,
                  ],
                  radius: 0.8,
                ),
              ),
            ),
          ),

          // 2. Central Scroll Content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: AnimatedSlide(
                      offset: _isAnimatingOut ? const Offset(0, 1.5) : Offset.zero,
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeInOutCubic,
                      child: _buildLoginCard(context),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3. Loading Overlay
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_showLoadingOverlay,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 600),
                opacity: _showLoadingOverlay ? 1.0 : 0.0,
                curve: Curves.easeInOut,
                child: Container(
                  color: Colors.black.withOpacity(0.6),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Center(
                      child: Lottie.asset(
                        "assets/lottie/login_loading.json",
                        controller: _lottieController,
                        frameRate: FrameRate.max,
                        width: 280,
                        height: 280,
                        fit: BoxFit.contain,
                        repeat: false,
                        onLoaded: (composition) {
                          _lottieController.duration = composition.duration;
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: const Color(0xFF201F1F).withOpacity(0.6),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.08), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 32,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Centered soccer icon in circle with neon-glow
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFCCFF00).withOpacity(0.1),
                    blurRadius: 15,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.sports_soccer_rounded,
                color: Color(0xFFCCFF00),
                size: 32,
              ),
            ),
            const SizedBox(height: 16),

            // Welcome Back Header
            const Text(
              "Welcome Back",
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 24),

            // Email Address Input
            _buildGlassInput(
              controller: _emailController,
              hint: "Email Address",
              icon: Icons.mail_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return "Please enter email";
                }
                return null;
              },
            ),
            const SizedBox(height: 12),

            // Password Input
            _buildGlassInput(
              controller: _passwordController,
              hint: "Password",
              icon: Icons.lock_outlined,
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  color: const Color(0xFFC4C9AC),
                  size: 20,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return "Please enter password";
                }
                return null;
              },
            ),

            // Forgot Password
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 8.0, bottom: 20.0),
                child: GestureDetector(
                  onTap: () {},
                  child: const Text(
                    "Forgot Password?",
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFB0C6FF),
                    ),
                  ),
                ),
              ),
            ),

            // Sign In Button
            BouncyButton(
              onTap: _handleEmailSignIn,
              child: Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFCCFF00),
                  borderRadius: BorderRadius.circular(9999),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFCCFF00).withOpacity(0.2),
                      blurRadius: 15,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Sign In",
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.black,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),

            // Divider: Or continue with
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20.0),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white.withOpacity(0.15)
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      "OR CONTINUE WITH",
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFC4C9AC),
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withOpacity(0.15),
                            Colors.transparent
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Social & Phone Logins
            Column(
              children: [
                BouncyButton(
                  onTap: _handleGoogleSignIn,
                  child: _buildSocialButton(
                    label: "Continue with Google",
                    logo: _buildGoogleLogo(),
                  ),
                ),
                const SizedBox(height: 12),
                if (Platform.isIOS) ...[
                  BouncyButton(
                    onTap: _handleAppleSignIn,
                    child: _buildSocialButton(
                      label: "Continue with Apple",
                      logo: const Icon(Icons.apple, color: Colors.white, size: 22),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                BouncyButton(
                  onTap: () => Navigator.pushNamed(context, "/phoneLogin"),
                  child: _buildSocialButton(
                    label: "Login with Phone",
                    logo: const Icon(
                      Icons.phone_iphone_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Sign Up link
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, '/signup'),
              child: const Text.rich(
                TextSpan(
                  text: "Don't have an account? ",
                  style: TextStyle(color: Color(0xFFC4C9AC), fontSize: 13),
                  children: [
                    TextSpan(
                      text: "Sign Up",
                      style: TextStyle(
                        color: Color(0xFFCCFF00),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassInput({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1B1B),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        validator: validator,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: const Color(0xFFCCFF00),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: const Color(0xFFC4C9AC).withOpacity(0.5),
            fontSize: 14,
          ),
          prefixIcon: Icon(icon, color: const Color(0xFFC4C9AC), size: 20),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          errorStyle: const TextStyle(height: 0),
        ),
      ),
    );
  }

  Widget _buildSocialButton({required String label, required Widget logo}) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFF201F1F),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            logo,
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoogleLogo() {
    return SizedBox(
      width: 18,
      height: 18,
      child: CustomPaint(
        painter: _GoogleLogoPainter(),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;

    // Red sector
    paint.color = const Color(0xFFEA4335);
    final pathRed = Path()
      ..moveTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.17, h * 0.28)
      ..cubicTo(w * 0.25, h * 0.15, w * 0.37, h * 0.08, w * 0.5, h * 0.08)
      ..cubicTo(w * 0.65, h * 0.08, w * 0.77, h * 0.14, w * 0.86, h * 0.23)
      ..lineTo(w * 0.73, h * 0.36)
      ..cubicTo(w * 0.67, h * 0.31, w * 0.59, h * 0.28, w * 0.5, h * 0.28)
      ..close();
    canvas.drawPath(pathRed, paint);

    // Yellow sector
    paint.color = const Color(0xFFFBBC05);
    final pathYellow = Path()
      ..moveTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.17, h * 0.72)
      ..cubicTo(w * 0.11, h * 0.65, w * 0.08, h * 0.58, w * 0.08, h * 0.5)
      ..cubicTo(w * 0.08, h * 0.42, w * 0.11, h * 0.34, w * 0.17, h * 0.28)
      ..close();
    canvas.drawPath(pathYellow, paint);

    // Green sector
    paint.color = const Color(0xFF34A853);
    final pathGreen = Path()
      ..moveTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.5, h * 0.92)
      ..cubicTo(w * 0.37, h * 0.92, w * 0.25, h * 0.85, w * 0.17, h * 0.72)
      ..close();
    canvas.drawPath(pathGreen, paint);

    // Blue sector
    paint.color = const Color(0xFF4285F4);
    final pathBlue = Path()
      ..moveTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.92, h * 0.5)
      ..cubicTo(w * 0.92, h * 0.58, w * 0.89, h * 0.67, w * 0.84, h * 0.74)
      ..lineTo(w * 0.73, h * 0.63)
      ..cubicTo(w * 0.77, h * 0.59, w * 0.79, h * 0.55, w * 0.79, h * 0.5)
      ..lineTo(w * 0.5, h * 0.5)
      ..lineTo(w * 0.5, h * 0.92)
      ..cubicTo(w * 0.58, h * 0.92, w * 0.66, h * 0.89, w * 0.73, h * 0.84)
      ..lineTo(w * 0.84, h * 0.74)
      ..close();
    canvas.drawPath(pathBlue, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BouncyButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const BouncyButton({
    super.key,
    required this.child,
    required this.onTap,
  });

  @override
  State<BouncyButton> createState() => _BouncyButtonState();
}

class _BouncyButtonState extends State<BouncyButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}