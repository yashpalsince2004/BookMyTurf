import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:bookmyturf/widgets/glass_pane.dart';
import 'package:bookmyturf/models/turf_models.dart';
import 'package:bookmyturf/screens/booking/slot_booking_screen.dart';

class LikeScreen extends StatefulWidget {
  const LikeScreen({super.key});

  @override
  State<LikeScreen> createState() => _LikeScreenState();
}

class _LikeScreenState extends State<LikeScreen> {
  List<String> _favoriteIds = [];
  bool _isLoadingIds = true;

  // Theme Colors
  final Color backgroundColor = const Color(0xFF131313);
  final Color accentColor = const Color(0xFFCCFF00); // Volt Green
  final Color secondaryColor = const Color(0xFF0070FF); // Electric Blue
  final Color alertColor = const Color(0xFFFF4D00); // Vibrant Orange

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  // ---------------------------------------------------
  // 1. LOAD FAVORITE TURF IDs
  // ---------------------------------------------------
  Future<void> _loadFavorites() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _isLoadingIds = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (doc.exists && doc.data()!.containsKey('favTurf')) {
        setState(() {
          _favoriteIds = List<String>.from(doc['favTurf']);
        });
      }
    } catch (e) {
      debugPrint("Error fetching User Favorites: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoadingIds = false);
      }
    }
  }

  // ---------------------------------------------------
  // 2. FETCH TURF DETAILS (ROBUST VERSION WITH DYNAMIC RATES)
  // ---------------------------------------------------
  Future<TurfVenue?> _fetchTurfDetails(String turfId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('turfs')
          .doc(turfId)
          .get();

      if (!doc.exists) {
        return null;
      }

      final data = doc.data()!;

      // Safe Image Parsing
      String displayImage = "https://via.placeholder.com/500";
      if (data['images'] != null &&
          data['images'] is List &&
          (data['images'] as List).isNotEmpty) {
        displayImage = data['images'][0].toString();
      }

      // Starting Price Calculation (min of all available prices)
      int pMorning = int.tryParse(data['price_morning'].toString()) ?? 0;
      int pAfter = int.tryParse(data['price_afternoon'].toString()) ?? 0;
      int pEve = int.tryParse(data['price_evening'].toString()) ?? 0;
      int pNight = int.tryParse(data['price_night'].toString()) ?? 0;

      List<int> allPrices = [pMorning, pAfter, pEve, pNight]
          .where((p) => p > 0)
          .toList();

      int startingPrice = allPrices.isNotEmpty ? allPrices.reduce(min) : 400;

      double rating = 4.7;
      var rawRating = data['rating'];
      if (rawRating is num) {
        rating = rawRating.toDouble();
      } else if (rawRating is String) {
        rating = double.tryParse(rawRating) ?? 4.7;
      }

      return TurfVenue(
        id: turfId,
        name: data['turf_name'] ?? "Unknown Turf",
        location: data['location'] ?? data['city'] ?? "Location Unknown",
        rating: rating,
        pricePerHour: startingPrice,
        imageUrl: displayImage,
        distance: data['distance'] ?? "Nearby",
      );
    } catch (e) {
      debugPrint("Error parsing Turf '$turfId': $e");
      return null;
    }
  }

  // ---------------------------------------------------
  // 3. UNLIKE FUNCTION
  // ---------------------------------------------------
  Future<void> _unlike(String turfId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _favoriteIds.remove(turfId);
    });

    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'favTurf': FieldValue.arrayRemove([turfId])
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: null,
      body: Stack(
        children: [
          // Background Glow
          Positioned(
            top: 100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withOpacity(0.05),
              ),
            ),
          ),

          _isLoadingIds
              ? Center(child: CircularProgressIndicator(color: accentColor))
              : _favoriteIds.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 120, 20, 120),
                      itemCount: _favoriteIds.length,
                      itemBuilder: (context, index) {
                        final turfId = _favoriteIds[index];

                        return FutureBuilder<TurfVenue?>(
                          future: _fetchTurfDetails(turfId),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return _buildLoadingSkeleton();
                            }

                            if (snapshot.hasError || !snapshot.hasData || snapshot.data == null) {
                              return const SizedBox.shrink();
                            }

                            final turf = snapshot.data!;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 20),
                              child: _TurfCard(
                                venue: turf,
                                onUnlike: () => _unlike(turf.id),
                                accentColor: accentColor,
                                secondaryColor: secondaryColor,
                                alertColor: alertColor,
                              ),
                            );
                          },
                        );
                      },
                    ),

          // Top Gradient Blur Background
          _buildTopBlurBackground(),

          // Floating Pill Header
          _buildFloatingHeader(context),
        ],
      ),
    );
  }

  Widget _buildFloatingHeader(BuildContext context) {
    return SafeArea(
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
            "FAVORITES",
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.favorite_outline, size: 70, color: Colors.white.withOpacity(0.15)),
          const SizedBox(height: 18),
          const Text(
            "NO FAVORITES YET",
            style: TextStyle(
              color: Colors.white60,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              fontFamily: 'Montserrat',
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Explore fields and tap the heart icon to save them here.",
            style: TextStyle(
              color: Colors.white30,
              fontSize: 13,
              fontFamily: 'Inter',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return Container(
      height: 280,
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(color: Colors.white24, strokeWidth: 2),
        ),
      ),
    );
  }
}

class _TurfCard extends StatelessWidget {
  final TurfVenue venue;
  final VoidCallback onUnlike;
  final Color accentColor;
  final Color secondaryColor;
  final Color alertColor;

  const _TurfCard({
    required this.venue,
    required this.onUnlike,
    required this.accentColor,
    required this.secondaryColor,
    required this.alertColor,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPane(
      padding: EdgeInsets.zero,
      borderRadius: 24,
      color: Colors.white.withOpacity(0.03),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Turf Image Header
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Image.network(
                  venue.imageUrl,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 180,
                      color: Colors.grey[900],
                      child: const Center(child: Icon(Icons.image_not_supported, color: Colors.white24)),
                    );
                  },
                ),
              ),
              
              // LIVE NOW Badge (Alert Orange)
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: alertColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: alertColor.withOpacity(0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      )
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.circle, color: Colors.white, size: 8),
                      SizedBox(width: 5),
                      Text(
                        "LIVE NOW",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Montserrat',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Heart Icon overlaid top right
              Positioned(
                top: 14,
                right: 14,
                child: CircleAvatar(
                  backgroundColor: Colors.black.withOpacity(0.5),
                  child: IconButton(
                    icon: const Icon(Icons.favorite, color: Colors.redAccent, size: 20),
                    onPressed: onUnlike,
                  ),
                ),
              ),

              // Rating Badge bottom left
              Positioned(
                bottom: 12,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.star, color: accentColor, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        venue.rating.toString(),
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Montserrat',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Card details body
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        venue.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Montserrat',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      "₹${venue.pricePerHour}/hr",
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        fontFamily: 'Montserrat',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.location_on, color: secondaryColor, size: 14),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        venue.location,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 13,
                          fontFamily: 'Inter',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                
                // QUICK BOOK action button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SlotBookingScreen(
                            turfId: venue.id,
                            turfName: venue.name,
                            turfImage: venue.imageUrl,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 5,
                      shadowColor: accentColor.withOpacity(0.3),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "QUICK BOOK NOW",
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            fontFamily: 'Montserrat',
                            letterSpacing: 0.5,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.flash_on, size: 16, color: Colors.black),
                      ],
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