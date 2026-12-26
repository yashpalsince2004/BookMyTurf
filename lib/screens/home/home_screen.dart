import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import 'dart:math';
import 'package:bookmyturf/widgets/glass_pane.dart';
import 'package:bookmyturf/widgets/skeleton_loader.dart';
import 'package:bookmyturf/models/turf_models.dart';
import 'city_picker_screen.dart';
import '../like_screen.dart';
import '../booking/slot_booking_screen.dart';
import '../notifications/notifications_screen.dart';
import 'package:bookmyturf/services/notification_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bookmyturf/repositories/auth_repository.dart';
import 'package:bookmyturf/repositories/turf_repository.dart';


class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? currentCity;
  String? _filterCity;

  late PageController _promoPageController;
  Timer? _promoTimer;
  int _currentPromoPage = 0;

  final List<SportCategory> _categories = [
    SportCategory('Football', Icons.sports_soccer, Colors.greenAccent),
    SportCategory('Cricket', Icons.sports_cricket, Colors.lightBlueAccent),
    SportCategory('Badminton', Icons.sports_tennis, Colors.orangeAccent),
    SportCategory('Tennis', Icons.sports_tennis_outlined, Colors.redAccent),
    SportCategory(
      'Basketball',
      Icons.sports_basketball,
      Colors.deepOrangeAccent,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _askLocationPermission();
    _fetchLocation();
    
    // Ensure user document exists in Firestore via AuthRepository
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authRepositoryProvider).ensureUserDocument();
    });

    _promoPageController = PageController();
    _startPromoAutoSlide();
  }

  void _startPromoAutoSlide() {
    _promoTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_promoPageController.hasClients) {
        _currentPromoPage = (_currentPromoPage + 1) % 3;
        _promoPageController.animateToPage(
          _currentPromoPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _promoTimer?.cancel();
    _promoPageController.dispose();
    super.dispose();
  }

  Future<void> _toggleFavorite(String turfId) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please login to save favorites!")),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    await ref.read(authRepositoryProvider).toggleFavorite(turfId);
  }

  Future<void> _fetchLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) return;

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        if (mounted) {
          setState(() {
            _filterCity = place.locality;
            currentCity = place.locality;
          });
        }
      }
    } catch (e) {
      debugPrint("Location Error: $e");
    }
  }

  Future<void> _askLocationPermission() async {
    var status = await Permission.locationWhenInUse.status;
    if (status.isDenied) {
      status = await Permission.locationWhenInUse.request();
    }
    if (status.isPermanentlyDenied) {
      openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor:
          Colors.transparent, // transparency for background gradient stack
      body: Stack(
        children: [
          // 1. STYLED BACKGROUND GRAPHICS
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage("assets/images/turf_bg.png"),
                  fit: BoxFit.cover,
                  opacity: 0.12,
                ),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF131313), Color(0xFF0E0E0E)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),

          // Stadium lights radial glow
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFCCFF00).withOpacity(0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 2. SCROLLABLE BODY
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Top Custom Header App Bar
              SliverAppBar(
                floating: true,
                pinned: true,
                toolbarHeight: 80,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                automaticallyImplyLeading: false,
                flexibleSpace: ClipRect(
                  child: ShaderMask(
                    shaderCallback: (rect) {
                      return const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black, Colors.transparent],
                        stops: [
                          0.3,
                          1.0,
                        ], // Fades the blur out smoothly starting from 30% of the app bar height
                      ).createShader(rect);
                    },
                    blendMode: BlendMode.dstIn,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF131313),
                              Color(
                                0xCC131313,
                              ), // 80% opacity dark charcoal overlay fading out
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                title: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Left User Detail - Avatar only
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xFF2A2A2A),
                        backgroundImage: NetworkImage(
                          "https://i.pravatar.cc/150?u=Yash",
                        ),
                      ),
                      // Title text in a pill shape
                      Expanded(
                        child: Container(
                          height: 48,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF201F1F),
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            "Book My Turf",
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              fontStyle: FontStyle.italic,
                              color: Color(0xFFCCFF00), // Theme color
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ),

                      // Notification Badge
                      ValueListenableBuilder<int>(
                        valueListenable:
                            NotificationService().notificationCount,
                        builder: (context, count, child) {
                          return Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF201F1F,
                                  ).withOpacity(0.6),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.notifications_none_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const NotificationsScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              if (count > 0)
                                Positioned(
                                  right: 6,
                                  top: 6,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: const BoxDecoration(
                                      color: Colors.redAccent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Welcome Bento Pitch & Search Bar Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Column(
                    children: [
                      // Search Bar
                      _buildSearchBar(),
                      const SizedBox(height: 8),

                      // Location Selection
                      _buildLocationSelector(),
                    ],
                  ),
                ),
              ),

              // Promo Banners Carousel
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    height: 180,
                    child: PageView(
                      controller: _promoPageController,
                      onPageChanged: (index) {
                        setState(() {
                          _currentPromoPage = index;
                        });
                      },
                      children: [
                        _buildBentoPitchCard(),
                        _buildPromoCard(
                          imagePath: 'assets/images/promo_bg.png',
                          badge: 'UP TO 20% OFF',
                          title: 'Book your weekend\nslot now!',
                        ),
                        _buildPromoCard(
                          imagePath: 'assets/images/promo_bg_2.png',
                          badge: 'BOOK NOW',
                          title: "The real MVP?",
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // AI Recommendations Horizontal List
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'AI Top Picks',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          TextButton(
                            onPressed: () {},
                            child: const Text(
                              'View All',
                              style: TextStyle(color: Color(0xFFCCFF00)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 140,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          _buildRecommendationCard(
                            title: "Urban Arena",
                            detail: "High demand tonight",
                            time: "8:00 PM",
                            match: "95% Match",
                            icon: Icons.sports_soccer_rounded,
                            color: const Color(0xFFCCFF00),
                          ),
                          _buildRecommendationCard(
                            title: "Downtown Courts",
                            detail: "Slot just opened up",
                            time: "7:30 PM",
                            match: "88% Match",
                            icon: Icons.sports_basketball_rounded,
                            color: const Color(0xFF568DFF),
                          ),
                          _buildRecommendationCard(
                            title: "Neon Racquet Club",
                            detail: "Perfect weather match",
                            time: "9:00 PM",
                            match: "82% Match",
                            icon: Icons.sports_tennis_rounded,
                            color: const Color(0xFFFFDBD0),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Near You Vertical List Section
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const Text(
                      'Trending Nearby',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ]),
                ),
              ),

              // Firestore Turfs Stream List (Riverpod provider-driven)
              () {
                if (_filterCity == null) {
                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const TurfCardSkeleton(),
                      childCount: 3,
                    ),
                  );
                }

                final favoritesAsync = ref.watch(favoritesProvider);
                final favoriteTurfIds = favoritesAsync.value ?? [];

                final turfsAsync = ref.watch(turfsByCityProvider(_filterCity!));
                return turfsAsync.when(
                  data: (snapshot) {
                    final docs = snapshot.docs;
                    if (docs.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 60),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.location_off_rounded,
                                size: 48,
                                color: Colors.white.withOpacity(0.2),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "No turfs found in $_filterCity",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final doc = docs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        final turfId = doc.id;

                        final name = data['turf_name'] ?? 'Unknown Turf';

                        String imageUrl = 'https://via.placeholder.com/400';
                        if (data['images'] != null &&
                            (data['images'] as List).isNotEmpty) {
                          imageUrl = (data['images'] as List).first.toString();
                        }

                        int pMorning =
                            int.tryParse(data['price_morning'].toString()) ?? 0;
                        int pAfter =
                            int.tryParse(data['price_afternoon'].toString()) ?? 0;
                        int pEve =
                            int.tryParse(data['price_evening'].toString()) ?? 0;
                        int pNight =
                            int.tryParse(data['price_night'].toString()) ?? 0;

                        List<int> allPrices = [
                          pMorning,
                          pAfter,
                          pEve,
                          pNight,
                        ].where((p) => p > 0).toList();

                        int displayPrice = allPrices.isNotEmpty
                            ? allPrices.reduce(min)
                            : 0;

                        final location =
                            data['location'] ?? data['city'] ?? _filterCity;
                        final distance = data['distance'] ?? 'Nearby';

                        double rating = 0.0;
                        var rawRating = data['rating'];
                        if (rawRating is String) {
                          rating = double.tryParse(rawRating) ?? 0.0;
                        } else if (rawRating is num) {
                          rating = rawRating.toDouble();
                        }

                        final isLiked = favoriteTurfIds.contains(turfId);

                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: 16,
                            left: 20,
                            right: 20,
                          ),
                          child: _buildTurfCard(
                            turfId: turfId,
                            name: name,
                            imageUrl: imageUrl,
                            displayPrice: displayPrice,
                            location: location,
                            distance: distance,
                            rating: rating,
                            isLiked: isLiked,
                          ),
                        );
                      }, childCount: docs.length),
                    );
                  },
                  loading: () => SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const TurfCardSkeleton(),
                      childCount: 3,
                    ),
                  ),
                  error: (err, stack) => SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        "Error loading turfs: $err",
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ),
                );
              }(),

              const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBentoPitchCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        image: const DecorationImage(
          image: NetworkImage(
            "https://lh3.googleusercontent.com/aida-public/AB6AXuDgqLWE5_vbeNYX1Ih6gE-Uxd9XwDxms1Szp0Cygyor0Kg9WGWBktk4amtrmOHH-kQXPflgNT0nRUt4XnWydsvGofQFIyUtksTcaD_F9lIpU_5Daqp1rLLmmU0XR9qvXxhqjJje3-52iDNr7lgsy1EWxzr8yYX3nOcZ-btmPEMksaZKdJ_O9pYx7UrbMLsPnUSiZ9xyu0-g4FyNGPuR-s0Bu2Y3gSlLyjvtalcgRhvL5XV85C3j4jXTxlSZ8SOxNfXNYjYMoNxDCvdG",
          ),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [Colors.black.withOpacity(0.75), Colors.transparent],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          Positioned(
            right: -10,
            bottom: -10,
            child: Icon(
              Icons.sports_soccer_rounded,
              size: 130,
              color: Colors.white.withOpacity(0.08),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "FEATURED PITCH",
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFCCFF00),
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Ready to dominate\nthe pitch?",
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () {},
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFCCFF00),
                      borderRadius: BorderRadius.circular(9999),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFCCFF00).withOpacity(0.3),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: const Text(
                      "Quick Book",
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF201F1F),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: TextField(
        style: const TextStyle(color: Colors.white, fontSize: 15),
        cursorColor: const Color(0xFFCCFF00),
        decoration: InputDecoration(
          hintText: "Search for turfs, matches, or players...",
          hintStyle: TextStyle(
            color: const Color(0xFFC4C9AC).withOpacity(0.4),
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFFC4C9AC),
            size: 22,
          ),
          suffixIcon: Container(
            margin: const EdgeInsets.all(4),
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFFCCFF00),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.tune_rounded,
              color: Colors.black,
              size: 20,
            ),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
    );
  }

  Widget _buildLocationSelector() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: GestureDetector(
          onTap: () async {
            final selectedCity = await Navigator.push<String>(
              context,
              MaterialPageRoute(builder: (context) => const CityPickerScreen()),
            );

            if (selectedCity != null && mounted) {
              setState(() {
                currentCity = selectedCity;
                _filterCity = selectedCity;
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF201F1F),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFFCCFF00),
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  currentCity ?? "Select Location",
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.white54,
                  size: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromoCard({
    required String imagePath,
    required String badge,
    required String title,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          image: DecorationImage(
            image: AssetImage(imagePath),
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: [Colors.black.withOpacity(0.55), Colors.transparent],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(
                          color: Color(0xFFCCFF00),
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {},
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: const Text(
                          'Book Now',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecommendationCard({
    required String title,
    required String detail,
    required String time,
    required String match,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF201F1F).withOpacity(0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFCCFF00).withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: Color(0xFFCCFF00),
                size: 14,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  color: Color(0xFFC4C9AC),
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    time,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      color: Color(0xFF568DFF),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFCCFF00).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      match,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        color: Color(0xFFCCFF00),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTurfCard({
    required String turfId,
    required String name,
    required String imageUrl,
    required int displayPrice,
    required String location,
    required String distance,
    required double rating,
    required bool isLiked,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF201F1F).withOpacity(0.6),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image block with overlays
          Stack(
            children: [
              SizedBox(
                height: 160,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (ctx, err, stack) => Container(
                      color: Colors.grey[900],
                      child: const Icon(
                        Icons.image,
                        color: Colors.white24,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),

              // Gradient shading overlay
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.55),
                        Colors.transparent,
                        Colors.black.withOpacity(0.85),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),

              // pulsating LIVE NOW badge (Stitch specs)
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF4D00).withOpacity(0.85),
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF4D00).withOpacity(0.3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        "LIVE NOW",
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Rating overlay
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.star,
                        color: Color(0xFFCCFF00),
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "$rating",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Heart Favorite trigger
              Positioned(
                bottom: 12,
                right: 12,
                child: GestureDetector(
                  onTap: () => _toggleFavorite(turfId),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isLiked ? const Color(0xFFFF4D00) : Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Details block
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFCCFF00).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFFCCFF00).withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        'From ₹$displayPrice/hr',
                        style: const TextStyle(
                          color: Color(0xFFCCFF00),
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: Color(0xFFC4C9AC),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '$location • $distance',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          color: Color(0xFFC4C9AC),
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SlotBookingScreen(
                            turfId: turfId,
                            turfName: name,
                            turfImage: imageUrl,
                          ),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: Color(0xFFCCFF00),
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      foregroundColor: const Color(0xFFCCFF00),
                    ),
                    child: const Text(
                      'Select Slot',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
