import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import '../../models/turf_slot.dart';
import '../../widgets/glass_pane.dart';
import '../../widgets/skeleton_loader.dart';
import '../../services/analytics_service.dart';
import 'confirm_booking_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/auth_repository.dart';

class SlotBookingScreen extends ConsumerStatefulWidget {
  final String turfId;
  final String turfName;
  final String turfImage;

  const SlotBookingScreen({
    super.key,
    required this.turfId,
    required this.turfName,
    required this.turfImage,
  });

  @override
  ConsumerState<SlotBookingScreen> createState() => _SlotBookingScreenState();
}

class _SlotBookingScreenState extends ConsumerState<SlotBookingScreen> {
  // Theme Colors
  final Color backgroundColor = const Color(0xFF131313);
  final Color surfaceColor = const Color(0xFF1E1E1E);
  final Color accentColor = const Color(0xFFCCFF00); // Volt Green
  final Color secondaryColor = const Color(0xFF0070FF); // Electric Blue
  final Color alertColor = const Color(0xFFFF4D00); // Vibrant Orange
  final Color bookedColor = const Color(0x33FF4D00); // Muted red-orange for booked slots

  List<TurfSlot> allSlots = [];
  List<DateTime> dateList = [];
  DateTime _selectedDate = DateTime.now();
  List<String> selectedSlots = [];
  bool loading = true;
  bool isLiked = false;
  double turfRating = 4.8;
  int reviewCount = 96;

  int priceMorning = 0;
  int priceAfternoon = 0;
  int priceEvening = 0;
  int priceNight = 0;
  String openTimeStr = "06:00";
  String closeTimeStr = "23:00";
  String turfAddress = "Loading address...";
  String turfOwnerId = "";

  StreamSubscription<DocumentSnapshot>? _favSubscription;
  StreamSubscription<QuerySnapshot>? _bookingsSubscription;

  @override
  void initState() {
    super.initState();
    _generateDates();
    _fetchTurfData();

    // Track funnel: user viewed this turf
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(analyticsServiceProvider).logEvent(FunnelEvent.viewTurf, params: {
        'turf_id': widget.turfId,
        'turf_name': widget.turfName,
      });
    });
  }

  @override
  void dispose() {
    _favSubscription?.cancel();
    _bookingsSubscription?.cancel();
    super.dispose();
  }

  void _generateDates() {
    final now = DateTime.now();
    dateList = List.generate(14, (index) => now.add(Duration(days: index)));
  }

  Future<void> _toggleFavorite() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please login to save favorites!")),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    await ref.read(authRepositoryProvider).toggleFavorite(widget.turfId);
  }

  Future<void> _fetchTurfData() async {
    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('turfs')
          .doc(widget.turfId)
          .get();

      if (doc.exists && mounted) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

        setState(() {
          priceMorning = int.tryParse(data['price_morning'].toString()) ?? 0;
          priceAfternoon = int.tryParse(data['price_afternoon'].toString()) ?? 0;
          priceEvening = int.tryParse(data['price_evening'].toString()) ?? 0;
          priceNight = int.tryParse(data['price_night'].toString()) ?? 0;
          openTimeStr = data['open_time'] ?? "06:00";
          closeTimeStr = data['close_time'] ?? "23:00";
          turfAddress = data['address'] ?? data['location'] ?? "Location details not available";
          turfOwnerId = data['ownerId'] ?? "";
          
          var rawRating = data['rating'];
          if (rawRating is num) {
            turfRating = rawRating.toDouble();
          } else if (rawRating is String) {
            turfRating = double.tryParse(rawRating) ?? 4.8;
          }
          
          _generateSlots();
        });
        _listenToBookings();
      }
    } catch (e) {
      debugPrint("Error fetching turf data: $e");
      _generateSlots();
    }
  }

  void _generateSlots() {
    allSlots.clear();
    int openHour = int.parse(openTimeStr.split(":")[0]);
    int closeHour = int.parse(closeTimeStr.split(":")[0]);
    if (closeHour <= openHour) closeHour += 24;

    for (int i = openHour; i < closeHour; i++) {
      int currentHour = i % 24;
      TimeOfDay start = TimeOfDay(hour: currentHour, minute: 0);
      int nextHour = (currentHour + 1) % 24;
      TimeOfDay end = TimeOfDay(hour: nextHour, minute: 0);
      String timeString = "${_formatTime(start)} - ${_formatTime(end)}";

      int currentPrice = priceNight;
      if (currentHour >= 6 && currentHour < 12) {
        currentPrice = priceMorning;
      } else if (currentHour >= 12 && currentHour < 17) {
        currentPrice = priceAfternoon;
      } else if (currentHour >= 17 && currentHour < 22) {
        currentPrice = priceEvening;
      }

      allSlots.add(
        TurfSlot(time: timeString, isAvailable: true, price: currentPrice),
      );
    }
    setState(() => loading = false);
  }

  void _listenToBookings() {
    _bookingsSubscription?.cancel();
    String dateKey = DateFormat('dd/MM/yyyy').format(_selectedDate);

    _bookingsSubscription = FirebaseFirestore.instance
        .collection("bookings")
        .where("turf_id", isEqualTo: widget.turfId)
        .where("slot_date", isEqualTo: dateKey)
        .snapshots()
        .listen((snapshot) {
      final List<String> bookedTimes = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        if (data["status"] == "cancelled") continue;

        if (data['slots'] != null && data['slots'] is List) {
          var list = List<String>.from(data['slots']);
          bookedTimes.addAll(list);
        } else if (data['slot'] != null) {
          bookedTimes.add(data['slot'].toString());
        }
      }

      if (mounted) {
        setState(() {
          final toRemove = <String>[];
          for (var slot in allSlots) {
            slot.isAvailable = !bookedTimes.contains(slot.time);

            if (!slot.isAvailable && selectedSlots.contains(slot.time)) {
              toRemove.add(slot.time);
            }
          }
          selectedSlots.removeWhere((s) => toRemove.contains(s));
        });
      }
    });
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final period = time.period == DayPeriod.am ? "AM" : "PM";
    String minute = time.minute.toString().padLeft(2, '0');
    return "$hour:$minute $period";
  }

  void _bookSlots() {
    if (selectedSlots.isEmpty) return;
    if (ref.read(authRepositoryProvider).currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to book slots.")),
      );
      return;
    }

    int total = 0;
    Map<String, int> slotPriceMap = {};
    for (String slotTime in selectedSlots) {
      var slotObj = allSlots.firstWhere((s) => s.time == slotTime);
      total += slotObj.price;
      slotPriceMap[slotTime] = slotObj.price;
    }

    // Track funnel: slots selected → confirm screen
    ref.read(analyticsServiceProvider).logEvent(FunnelEvent.selectSlots, params: {
      'turf_id': widget.turfId,
      'slot_count': selectedSlots.length,
      'total_price': total,
    });

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConfirmBookingScreen(
          turfId: widget.turfId,
          turfName: widget.turfName,
          turfImage: widget.turfImage,
          turfAddress: turfAddress,
          turfOwnerId: turfOwnerId,
          date: _selectedDate,
          selectedSlots: List.from(selectedSlots),
          slotPrices: slotPriceMap,
          totalPrice: total,
        ),
      ),
    );
  }

  Map<String, List<TurfSlot>> _categorizeSlots(List<TurfSlot> slots) {
    List<TurfSlot> morning = [];
    List<TurfSlot> afternoon = [];
    List<TurfSlot> evening = [];
    List<TurfSlot> night = [];

    for (var slot in slots) {
      try {
        String startTime = slot.time.split(" - ")[0];
        bool isPm = startTime.contains("PM");
        int hour = int.parse(startTime.split(":")[0]);

        if (isPm && hour != 12) hour += 12;
        if (!isPm && hour == 12) hour = 0;

        if (hour >= 6 && hour < 12) {
          morning.add(slot);
        } else if (hour >= 12 && hour < 17) {
          afternoon.add(slot);
        } else if (hour >= 17 && hour < 22) {
          evening.add(slot);
        } else {
          night.add(slot);
        }
      } catch (e) {
        evening.add(slot);
      }
    }
    return {
      "Morning": morning,
      "Afternoon": afternoon,
      "Evening": evening,
      "Night": night,
    };
  }

  int _calculateTotalSelectionPrice() {
    int total = 0;
    for (String time in selectedSlots) {
      var slot = allSlots.firstWhere((s) => s.time == time);
      total += slot.price;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final categorized = _categorizeSlots(allSlots);
    final totalSelectionPrice = _calculateTotalSelectionPrice();

    final favoritesAsync = ref.watch(favoritesProvider);
    isLiked = (favoritesAsync.value ?? []).contains(widget.turfId);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: backgroundColor,
      body: loading
          ? const SafeArea(child: SlotGridSkeleton(count: 18))
          : Stack(
              children: [
                // Background radial glow
                Positioned(
                  top: -150,
                  right: -150,
                  child: Container(
                    width: 350,
                    height: 350,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withOpacity(0.08),
                    ),
                  ),
                ),
                
                CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // Premium Collapsible Sliver Hero Header
                    SliverAppBar(
                      expandedHeight: 340,
                      backgroundColor: backgroundColor,
                      elevation: 0,
                      leading: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black.withOpacity(0.5),
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                      ),
                      actions: [
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: CircleAvatar(
                            backgroundColor: Colors.black.withOpacity(0.5),
                            child: IconButton(
                              icon: Icon(
                                isLiked ? Icons.favorite : Icons.favorite_border,
                                color: isLiked ? Colors.redAccent : Colors.white,
                              ),
                              onPressed: _toggleFavorite,
                            ),
                          ),
                        ),
                      ],
                      pinned: true,
                      flexibleSpace: FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              widget.turfImage,
                              fit: BoxFit.cover,
                            ),
                            // Dark bottom gradient overlay
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    backgroundColor.withOpacity(0.5),
                                    backgroundColor,
                                  ],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                            ),
                            // "360 View" floating badge
                            Positioned(
                              bottom: 24,
                              right: 20,
                              child: GlassPane(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                borderRadius: 30,
                                color: Colors.black.withOpacity(0.4),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("360° Virtual Tour loading..."),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.view_in_ar, color: accentColor, size: 18),
                                    const SizedBox(width: 6),
                                    const Text(
                                      "360° VIEW",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Montserrat',
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 12),
                            // Details overlay card
                            GlassPane(
                              borderRadius: 24,
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.turfName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'Montserrat',
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: accentColor.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.star, color: accentColor, size: 16),
                                            const SizedBox(width: 4),
                                            Text(
                                              turfRating.toString(),
                                              style: TextStyle(
                                                color: accentColor,
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                fontFamily: 'Montserrat',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        "($reviewCount verified reviews)",
                                        style: const TextStyle(
                                          color: Colors.white60,
                                          fontSize: 13,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.location_on, color: secondaryColor, size: 18),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          turfAddress,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 14,
                                            fontFamily: 'Inter',
                                            height: 1.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  InkWell(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text("Locating '$turfAddress' on maps..."),
                                          backgroundColor: secondaryColor,
                                        ),
                                      );
                                    },
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          "Get Directions",
                                          style: TextStyle(
                                            color: secondaryColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            fontFamily: 'Montserrat',
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(Icons.arrow_forward_ios, color: secondaryColor, size: 12),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Info Cards Row
                            Row(
                              children: [
                                Expanded(
                                  child: GlassPane(
                                    borderRadius: 20,
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Icon(Icons.straighten, color: secondaryColor, size: 24),
                                        const SizedBox(height: 8),
                                        const Text(
                                          "Dimensions",
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        const Text(
                                          "5v5 Standard",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Montserrat',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: GlassPane(
                                    borderRadius: 20,
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Icon(Icons.payments_outlined, color: accentColor, size: 24),
                                        const SizedBox(height: 8),
                                        const Text(
                                          "Starting Rate",
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          "₹$priceMorning/hr",
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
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

                            const SizedBox(height: 20),

                            // Amenities
                            const Text(
                              "Amenities",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Montserrat',
                              ),
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                children: [
                                  _buildAmenityTag(Icons.local_parking, "Parking"),
                                  _buildAmenityTag(Icons.local_drink, "Water"),
                                  _buildAmenityTag(Icons.shower, "Showers"),
                                  _buildAmenityTag(Icons.lightbulb, "Floodlights"),
                                ],
                              ),
                            ),

                            const SizedBox(height: 24),

                            // Select Date Section
                            const Text(
                              "Select Date",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Montserrat',
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 90,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                itemCount: dateList.length,
                                itemBuilder: (context, index) {
                                  final date = dateList[index];
                                  final isSelected = DateUtils.isSameDay(date, _selectedDate);
                                  final isWeekend = date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;

                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      setState(() {
                                        _selectedDate = date;
                                        selectedSlots.clear();
                                      });
                                      _listenToBookings();
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 250),
                                      width: 68,
                                      margin: const EdgeInsets.only(right: 12),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? accentColor
                                            : Colors.white.withOpacity(0.04),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: isSelected
                                              ? accentColor
                                              : (isWeekend ? secondaryColor.withOpacity(0.5) : Colors.white.withOpacity(0.1)),
                                          width: 1.5,
                                        ),
                                        boxShadow: isSelected
                                            ? [
                                                BoxShadow(
                                                  color: accentColor.withOpacity(0.3),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 4),
                                                )
                                              ]
                                            : null,
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            DateFormat('EEE').format(date).toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isSelected ? FontWeight.w900 : FontWeight.w500,
                                              color: isSelected
                                                  ? Colors.black
                                                  : (isWeekend ? secondaryColor : Colors.white60),
                                              fontFamily: 'Montserrat',
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            "${date.day}",
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              color: isSelected ? Colors.black : Colors.white,
                                              fontFamily: 'Montserrat',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Slots Segments
                            _buildSectionUI("Morning", categorized["Morning"]!, priceMorning),
                            _buildSectionUI("Afternoon", categorized["Afternoon"]!, priceAfternoon),
                            _buildSectionUI("Evening", categorized["Evening"]!, priceEvening),
                            _buildSectionUI("Night", categorized["Night"]!, priceNight),

                            const SizedBox(height: 24),

                            // Reviews Section
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Player Reviews",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Montserrat',
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text("All reviews coming soon...")),
                                    );
                                  },
                                  child: Text(
                                    "See All",
                                    style: TextStyle(
                                      color: accentColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      fontFamily: 'Montserrat',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildReviewCard(
                              "Rahul Sharma",
                              "5.0",
                              "Excellent turf! The floodlights are super bright and the grass quality is top-notch. Highly recommended for night matches.",
                              "2 days ago",
                            ),
                            const SizedBox(height: 12),
                            _buildReviewCard(
                              "Vikram Malhotra",
                              "4.0",
                              "Great turf and dimensions are perfect for 5v5. Parking facility is decent. Will play here again.",
                              "1 week ago",
                            ),

                            const SizedBox(height: 120), // Bottom space for sticky book bar
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // Floating glass bottom bar
                if (selectedSlots.isNotEmpty)
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: GlassPane(
                      borderRadius: 24,
                      color: Colors.black.withOpacity(0.75),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: SafeArea(
                        top: false,
                        bottom: true,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "${selectedSlots.length} Selected Slot${selectedSlots.length > 1 ? 's' : ''}",
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "₹$totalSelectionPrice",
                                  style: TextStyle(
                                    color: accentColor,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'Montserrat',
                                  ),
                                ),
                              ],
                            ),
                            ElevatedButton(
                              onPressed: _bookSlots,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accentColor,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                elevation: 8,
                                shadowColor: accentColor.withOpacity(0.4),
                              ),
                              child: const Row(
                                children: [
                                  Text(
                                    "BOOK NOW",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      fontFamily: 'Montserrat',
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(Icons.arrow_forward, size: 16, color: Colors.black),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
      ),
    );
  }

  Widget _buildAmenityTag(IconData icon, String text) {
    return Container(
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accentColor, size: 16),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(String userName, String rating, String comment, String timeAgo) {
    return GlassPane(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: secondaryColor.withOpacity(0.2),
                    child: Text(
                      userName[0],
                      style: TextStyle(color: secondaryColor, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            userName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Montserrat',
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.verified, color: Colors.blue, size: 14),
                        ],
                      ),
                      Text(
                        timeAgo,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.star, color: accentColor, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    rating,
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Montserrat',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            comment,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontFamily: 'Inter',
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionUI(String title, List<TurfSlot> slots, int sectionPrice) {
    if (slots.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Icon(
                title == "Morning"
                    ? Icons.wb_sunny_outlined
                    : title == "Afternoon"
                        ? Icons.wb_sunny
                        : title == "Evening"
                            ? Icons.wb_twilight
                            : Icons.nightlight_round,
                color: Colors.white54,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Montserrat',
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                "(₹$sectionPrice)",
                style: TextStyle(color: accentColor.withOpacity(0.8), fontSize: 12, fontFamily: 'Inter'),
              ),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: Colors.white.withOpacity(0.08))),
            ],
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 2.2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: slots.length,
          itemBuilder: (context, index) {
            final slot = slots[index];
            final isSelected = selectedSlots.contains(slot.time);
            final isAvailable = slot.isAvailable;

            Color bg = Colors.white.withOpacity(0.03);
            Color border = Colors.white.withOpacity(0.08);
            Color text = Colors.white;

            if (!isAvailable) {
              bg = bookedColor;
              border = Colors.transparent;
              text = Colors.white30;
            } else if (isSelected) {
              bg = accentColor;
              border = accentColor;
              text = Colors.black;
            }

            return GestureDetector(
              onTap: isAvailable
                  ? () {
                      setState(() {
                        int tappedIndex = allSlots.indexOf(slot);

                        if (selectedSlots.contains(slot.time)) {
                          // Deselection Logic
                          List<int> currentIndices = selectedSlots
                              .map((t) => allSlots.indexWhere((s) => s.time == t))
                              .toList()
                            ..sort();

                          if (tappedIndex == currentIndices.first || tappedIndex == currentIndices.last) {
                            selectedSlots.remove(slot.time);
                            HapticFeedback.lightImpact();
                          } else {
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Can't remove middle slot. Unselect from edges."),
                                backgroundColor: Colors.orange,
                                duration: Duration(seconds: 1),
                              ),
                            );
                          }
                        } else {
                          // Selection Logic
                          if (selectedSlots.isEmpty) {
                            selectedSlots.add(slot.time);
                            HapticFeedback.lightImpact();
                          } else {
                            List<int> currentIndices = selectedSlots
                                .map((t) => allSlots.indexWhere((s) => s.time == t))
                                .toList()
                              ..sort();

                            int minIndex = currentIndices.first;
                            int maxIndex = currentIndices.last;

                            if (tappedIndex == minIndex - 1 || tappedIndex == maxIndex + 1) {
                              selectedSlots.add(slot.time);
                              HapticFeedback.lightImpact();
                            } else {
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Please select back-to-back slots only."),
                                  backgroundColor: Colors.redAccent,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            }
                          }
                        }
                      });
                    }
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: bg,
                  border: Border.all(color: border, width: 1),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: accentColor.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          )
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  slot.time.split(" - ")[0],
                  style: TextStyle(
                    color: text,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    fontFamily: 'Montserrat',
                    decoration: !isAvailable ? TextDecoration.lineThrough : null,
                    decorationColor: Colors.white30,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
