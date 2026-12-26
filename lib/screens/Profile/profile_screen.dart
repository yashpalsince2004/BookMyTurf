import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bookmyturf/widgets/glass_pane.dart';
import 'account_settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Theme Colors
  final Color backgroundColor = const Color(0xFF131313);
  final Color accentColor = const Color(0xFFCCFF00); // Volt Green
  final Color secondaryColor = const Color(0xFF0070FF); // Electric Blue
  final Color darkCardBg = const Color(0xFF1C1C1E);

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: Stack(
        children: [
          // Scrollable Content
          Positioned.fill(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 120, 20, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile info block
                  Center(child: _buildProfileHeader(user)),
                  const SizedBox(height: 28),

                  // Performance grid
                  _buildSectionHeader("Performance"),
                  const SizedBox(height: 12),
                  _buildPerformanceGrid(),
                  const SizedBox(height: 28),

                  // Achievements carousel
                  _buildSectionHeader("Achievements"),
                  const SizedBox(height: 12),
                  _buildAchievementsCarousel(),
                  const SizedBox(height: 28),

                  // Turf Wallet
                  _buildWalletCard(),
                  const SizedBox(height: 28),

                  // Up Next
                  _buildSectionHeader("Up Next"),
                  const SizedBox(height: 12),
                  _buildUpNextCard(),
                  const SizedBox(height: 28),

                  // Settings
                  _buildSectionHeader("Settings"),
                  const SizedBox(height: 12),
                  _buildSettingsList(context),
                ],
              ),
            ),
          ),

          // Top Gradient Blur Background
          _buildTopBlurBackground(),

          // Floating Pill Header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _buildAppBar(context),
          ),
        ],
      ),
    );
  }

  // Top Gradient Blur Background
  Widget _buildTopBlurBackground() {
    final double safeAreaTop = MediaQuery.of(context).padding.top;
    final double blurHeight = safeAreaTop + 10 + 48; // 10 top padding + 48 pill height

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: blurHeight,
      child: Stack(
        children: [
          // Segment 1 (Topmost, highest blur)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: blurHeight * 0.55,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(color: Colors.transparent),
              ),
            ),
          ),
          // Segment 2 (Middle, medium blur)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: blurHeight * 0.8,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(color: Colors.transparent),
              ),
            ),
          ),
          // Segment 3 (Bottom, lowest blur + gradient overlay)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: blurHeight,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.8),
                        Colors.black.withOpacity(0.0),
                      ],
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

  // APP BAR - Pill shaped header matching home screen
  Widget _buildAppBar(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF201F1F),
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: Colors.white.withOpacity(0.08),
            ),
          ),
          alignment: Alignment.center,
          child: const Text(
            "PROFILE",
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              color: Color(0xFFCCFF00),
              letterSpacing: -0.5,
            ),
          ),
        ),
      ),
    );
  }

  // PROFILE HEADER
  Widget _buildProfileHeader(User? user) {
    return Column(
      children: [
        // Avatar with green border glow
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: accentColor.withOpacity(0.8), width: 2),
            boxShadow: [
              BoxShadow(
                color: accentColor.withOpacity(0.15),
                blurRadius: 16,
                spreadRadius: 2,
              ),
            ],
          ),
          child: CircleAvatar(
            radius: 54,
            backgroundColor: Colors.grey[900],
            backgroundImage: user?.photoURL != null
                ? NetworkImage(user!.photoURL!)
                : null,
            child: user?.photoURL == null
                ? const Icon(
                    Icons.person_outline_rounded,
                    size: 54,
                    color: Colors.white60,
                  )
                : null,
          ),
        ),
        const SizedBox(height: 16),

        // Name
        Text(
          user?.displayName ?? 'Alex Johnson',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            fontFamily: 'Montserrat',
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),

        // Handle & Location
        Text(
          '@${user?.displayName?.toLowerCase().replaceAll(' ', '_') ?? 'alex_striker'} • Mumbai',
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 13,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),

        // Chips Row
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildSportChip('Football'),
            const SizedBox(width: 8),
            _buildSportChip('Cricket'),
            const SizedBox(width: 8),
            _buildGoldMemberChip(),
          ],
        ),
        const SizedBox(height: 16),

        // Edit Profile Button
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const AccountSettingsScreen(),
              ),
            ).then((_) {
              if (mounted) {
                setState(() {}); // refresh profile name/details on return
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white12, width: 1),
            ),
            child: const Text(
              'Edit Profile',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFamily: 'Inter',
              ),
            ),
          ),
        ),
      ],
    );
  }

  // SPORT CHIP
  Widget _buildSportChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12, width: 1),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFamily: 'Inter',
        ),
      ),
    );
  }

  // GOLD MEMBER CHIP
  Widget _buildGoldMemberChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        children: [
          Icon(Icons.workspace_premium_rounded, color: Colors.black, size: 14),
          SizedBox(width: 4),
          Text(
            'Gold Member',
            style: TextStyle(
              color: Colors.black,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }

  // SECTION HEADER
  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        fontFamily: 'Montserrat',
        letterSpacing: 0.5,
      ),
    );
  }

  // PERFORMANCE GRID
  Widget _buildPerformanceGrid() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPerformanceCard(
                icon: Icons.flag_rounded,
                title: 'Total Bookings',
                value: '24',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPerformanceCard(
                icon: Icons.sports_soccer_rounded,
                title: 'Matches Played',
                value: '18',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildPerformanceCard(
                icon: Icons.timer_outlined,
                title: 'Hours Played',
                value: '45h',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPerformanceCard(
                icon: Icons.trending_up_rounded,
                title: 'Win Ratio',
                value: '75%',
              ),
            ),
          ],
        ),
      ],
    );
  }

  // PERFORMANCE CARD
  Widget _buildPerformanceCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return GlassPane(
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      color: Colors.white.withOpacity(0.02),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accentColor, size: 24),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 11,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              fontFamily: 'Montserrat',
            ),
          ),
        ],
      ),
    );
  }

  // ACHIEVEMENTS CAROUSEL
  Widget _buildAchievementsCarousel() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildAchievementCard(
            icon: Icons.military_tech_rounded,
            title: 'Weekend Warrior',
          ),
          const SizedBox(width: 12),
          _buildAchievementCard(
            icon: Icons.flash_on_rounded,
            title: 'Goal Machine',
          ),
          const SizedBox(width: 12),
          _buildAchievementCard(
            icon: Icons.local_fire_department_rounded,
            title: 'Streak Starter',
          ),
        ],
      ),
    );
  }

  // ACHIEVEMENT CARD
  Widget _buildAchievementCard({
    required IconData icon,
    required String title,
  }) {
    return GlassPane(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderRadius: 18,
      width: 140,
      height: 100,
      color: Colors.white.withOpacity(0.02),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: accentColor.withOpacity(0.15),
            child: Icon(icon, color: accentColor, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              fontFamily: 'Inter',
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // TURF WALLET CARD
  Widget _buildWalletCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF1A2616), backgroundColor],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.03),
            blurRadius: 20,
            spreadRadius: 1,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TURF WALLET BALANCE',
                    style: TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹850.00',
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Montserrat',
                    ),
                  ),
                ],
              ),
              CircleAvatar(
                radius: 20,
                backgroundColor: accentColor.withOpacity(0.15),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: accentColor,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              // Add Money
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Payment flow triggered")),
                    );
                  },
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add, color: Colors.black, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          'ADD MONEY',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Montserrat',
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Redeem
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Rewards marketplace coming soon"),
                      ),
                    );
                  },
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white24, width: 1),
                    ),
                    child: const Text(
                      'REDEEM REWARDS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Montserrat',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // UP NEXT CARD
  Widget _buildUpNextCard() {
    return GlassPane(
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      color: Colors.white.withOpacity(0.02),
      child: Row(
        children: [
          // Date Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'OCT',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Montserrat',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '24',
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Montserrat',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // Booking Details
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Downtown Arena Turf 1',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Montserrat',
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '@ 19:00 - 21:00',
                  style: TextStyle(
                    color: Colors.white38,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          // Action Icon
          Icon(
            Icons.qr_code_2_rounded,
            color: Colors.white.withOpacity(0.38),
            size: 24,
          ),
        ],
      ),
    );
  }

  // SETTINGS LIST
  Widget _buildSettingsList(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        children: [
          _buildSettingsRow(
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            onTap: () {
              // Notifications
            },
          ),
          _buildDivider(),
          _buildSettingsRow(
            icon: Icons.shield_outlined,
            title: 'Privacy',
            onTap: () {
              // Privacy
            },
          ),
          _buildDivider(),
          _buildSettingsRow(
            icon: Icons.lock_outline_rounded,
            title: 'Security',
            onTap: () {
              // Security
            },
          ),
          _buildDivider(),
          _buildSettingsRow(
            icon: Icons.language_rounded,
            title: 'Language',
            trailing: const Text(
              'English',
              style: TextStyle(
                color: Colors.white38,
                fontSize: 14,
                fontFamily: 'Inter',
              ),
            ),
            onTap: () {
              // Language
            },
          ),
          _buildDivider(),
          _buildSettingsRow(
            icon: Icons.logout_rounded,
            title: 'Logout',
            titleColor: const Color(0xFFFF5252),
            showChevron: false,
            onTap: () async {
              HapticFeedback.heavyImpact();
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Logged out successfully')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  // SETTINGS ROW
  Widget _buildSettingsRow({
    required IconData icon,
    required String title,
    Color? titleColor,
    Widget? trailing,
    bool showChevron = true,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Icon(
              icon,
              color: titleColor ?? Colors.white.withOpacity(0.8),
              size: 22,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: titleColor ?? Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Inter',
                ),
              ),
            ),
            if (trailing != null) trailing,
            if (trailing != null && showChevron) const SizedBox(width: 8),
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withOpacity(0.3),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }

  // DIVIDER
  Widget _buildDivider() {
    return Divider(
      color: Colors.white.withOpacity(0.04),
      height: 1,
      indent: 20,
      endIndent: 20,
    );
  }
}
