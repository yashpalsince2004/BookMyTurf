import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'slot_booking_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/booking_repository.dart';

// Theme Colors matching Confirm Booking Design
const Color _kBgColor = Color(0xFF131313);
const Color _kAccent = Color(0xFFCCFF00); // Volt Green
const Color _kSecondary = Color(0xFF0070FF); // Electric Blue
const Color _kAlert = Color(0xFFFF4D00); // Vibrant Orange
const Color _kCardBg = Color(0xFF2A2A2A);
const Color _kSurfaceLow = Color(0xFF1B1B1C);
const Color _kSurface = Color(0xFF202020);
const Color _kBorder = Color(0xFF444748);
const Color _kTextPrimary = Colors.white;
const Color _kTextSecondary = Color(0xFFC4C7C7);
const Color _kTextMuted = Color(0xFF8E9192);

class BookingDetailsScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> bookingData;
  final String bookingId;

  const BookingDetailsScreen({
    super.key,
    required this.bookingData,
    required this.bookingId,
  });

  @override
  ConsumerState<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends ConsumerState<BookingDetailsScreen> {
  int _rating = 5;
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmittingComment = false;
  int _goalsScored = 3;
  String _opponentName = "Team Red";
  bool _isDownloadingInvoice = false;

  @override
  void initState() {
    super.initState();
    _rating = widget.bookingData['rating'] ?? 5;
    _commentController.text = widget.bookingData['comments'] ?? '';
    _goalsScored = widget.bookingData['goals_scored'] ?? 3;
    _opponentName = widget.bookingData['opponent_name'] ?? 'Team Red';
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String _categorizeBooking(Map<String, dynamic> booking) {
    final status = (booking['status'] ?? 'confirmed').toString().toLowerCase();
    if (status == 'cancelled') return 'Cancelled';
    if (status == 'completed') return 'Completed';

    final slotDate = booking['slot_date'];
    if (slotDate != null) {
      try {
        DateTime parsed = DateFormat("dd/MM/yyyy").parse(slotDate);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final bookingDay = DateTime(parsed.year, parsed.month, parsed.day);

        if (bookingDay.isBefore(today)) return 'Completed';
        if (bookingDay.isAtSameMomentAs(today)) return 'Ongoing';
        return 'Upcoming';
      } catch (_) {}
    }
    return 'Upcoming';
  }

  int _calculateDuration(String slotDisplay) {
    try {
      final parts = slotDisplay.split("-");
      if (parts.length == 2) {
        final start = DateFormat("h:mm a").parse(parts[0].trim());
        final end = DateFormat("h:mm a").parse(parts[1].trim());
        return end.difference(start).inMinutes.abs();
      }
    } catch (_) {}
    return 60; // fallback
  }

  Future<void> _updateRating(int newRating) async {
    final oldRating = _rating;
    setState(() => _rating = newRating);
    try {
      await ref.read(bookingRepositoryProvider).optimisticUpdate(
            widget.bookingId,
            'rating',
            newRating,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Rating updated to $_rating stars!"),
            backgroundColor: _kAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint("Error updating rating: $e");
      if (mounted) {
        setState(() => _rating = oldRating);
      }
    }
  }

  Future<void> _submitComment() async {
    setState(() => _isSubmittingComment = true);
    final oldComment = _commentController.text;
    try {
      await ref.read(bookingRepositoryProvider).optimisticUpdate(
            widget.bookingId,
            'comments',
            _commentController.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Feedback submitted successfully!"),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint("Error updating comments: $e");
    } finally {
      if (mounted) setState(() => _isSubmittingComment = false);
    }
  }

  Future<void> _updateGoals(int change) async {
    final oldGoals = _goalsScored;
    final newVal = (_goalsScored + change).clamp(0, 99);
    setState(() => _goalsScored = newVal);
    try {
      await ref.read(bookingRepositoryProvider).optimisticUpdate(
            widget.bookingId,
            'goals_scored',
            newVal,
          );
    } catch (e) {
      debugPrint("Error updating goals: $e");
      if (mounted) {
        setState(() => _goalsScored = oldGoals);
      }
    }
  }

  Future<void> _updateOpponent(String val) async {
    final oldOpponent = _opponentName;
    setState(() => _opponentName = val);
    try {
      await ref.read(bookingRepositoryProvider).optimisticUpdate(
            widget.bookingId,
            'opponent_name',
            val,
          );
    } catch (e) {
      debugPrint("Error updating opponent: $e");
      if (mounted) {
        setState(() => _opponentName = oldOpponent);
      }
    }
  }

  Future<void> _downloadInvoice() async {
    if (_isDownloadingInvoice) return;
    setState(() => _isDownloadingInvoice = true);
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Downloading invoice..."),
        duration: Duration(seconds: 1),
      ),
    );
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() => _isDownloadingInvoice = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Invoice downloaded successfully to Downloads!"),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Extract Data
    final turfId = widget.bookingData["turf_id"] ?? "";
    final int price = (widget.bookingData["amount_total"] ?? 0).toInt();
    final int amountPaid = (widget.bookingData["amount_paid"] ?? 0).toInt();
    final int amountBalance = price - amountPaid;

    String slotDisplay = "N/A";
    if (widget.bookingData["slot_display"] != null) {
      slotDisplay = widget.bookingData["slot_display"];
    } else {
      List<dynamic> rawSlots = [];
      if (widget.bookingData["slots"] is List) {
        rawSlots = widget.bookingData["slots"];
      } else if (widget.bookingData["slot"] is List) {
        rawSlots = widget.bookingData["slot"];
      } else if (widget.bookingData["slot"] is String) {
        rawSlots = [widget.bookingData["slot"]];
      }

      if (rawSlots.isNotEmpty) {
        String firstSlot = rawSlots.first.toString();
        String lastSlot = rawSlots.last.toString();
        String startTime = firstSlot.split('-')[0].trim();
        String endTime = lastSlot.split('-')[1].trim();
        slotDisplay = "$startTime - $endTime";
      }
    }

    final dateStr = widget.bookingData["slot_date"];
    final category = _categorizeBooking(widget.bookingData);
    final paymentMethod = widget.bookingData["payment_method"] ?? "UPI";
    final initialTurfName = widget.bookingData["turf_name"] ?? "Loading Turf...";

    String formattedDate = dateStr ?? "Unknown Date";
    if (dateStr != null) {
      try {
        final parsedDate = DateFormat("dd/MM/yyyy").parse(dateStr);
        formattedDate = DateFormat("EEE, MMM d, yyyy").format(parsedDate);
      } catch (_) {
        formattedDate = dateStr;
      }
    }

    final durationMin = _calculateDuration(slotDisplay);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: _kBgColor,
        body: Stack(
          children: [
            // Scrollable Body Content
            Positioned.fill(
            child: FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('turfs').doc(turfId).get(),
              builder: (context, snapshot) {
                String displayTurfName = initialTurfName;
                String displayTurfImage = "https://i.ibb.co/vJkFq7k/no-image.jpg";
                String displayAddress = "Address Not Available";
                String displayCity = "Location Unknown";

                if (snapshot.connectionState == ConnectionState.done && snapshot.hasData && snapshot.data!.exists) {
                  final turfData = snapshot.data!.data() as Map<String, dynamic>;
                  if (turfData['turf_name'] != null) displayTurfName = turfData['turf_name'];
                  if (turfData['address'] != null) displayAddress = turfData['address'];
                  if (turfData['location'] != null) displayCity = turfData['location'];
                  if (turfData['images'] != null && (turfData['images'] as List).isNotEmpty) {
                    displayTurfImage = turfData['images'][0];
                  }
                }

                Widget content;
                if (category == 'Cancelled') {
                  content = _buildCancelledLayout(
                    displayTurfName: displayTurfName,
                    formattedDate: formattedDate,
                    slotDisplay: slotDisplay,
                    price: price,
                  );
                } else if (category == 'Completed') {
                  content = _buildCompletedLayout(
                    turfId: turfId,
                    displayTurfName: displayTurfName,
                    displayAddress: displayAddress,
                    displayTurfImage: displayTurfImage,
                    formattedDate: formattedDate,
                    durationMin: durationMin,
                  );
                } else {
                  content = _buildUpcomingLayout(
                    displayTurfName: displayTurfName,
                    displayAddress: displayAddress,
                    displayCity: displayCity,
                    displayTurfImage: displayTurfImage,
                    formattedDate: formattedDate,
                    slotDisplay: slotDisplay,
                    durationMin: durationMin,
                    price: price,
                    amountPaid: amountPaid,
                    amountBalance: amountBalance,
                    category: category,
                  );
                }

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 120, 20, 40),
                  child: content,
                );
              },
            ),
          ),

          // Top Gradient Blur Background
          _buildTopBlurBackground(),

          // Floating Pill Header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _buildFloatingPillHeader(category),
          ),
        ],
      ),
    ),
  );
}  // ─────────────────────────────────────────────────────────
  // Top Gradient Blur Background
  // ─────────────────────────────────────────────────────────
  Widget _buildTopBlurBackground() {
    final double safeAreaTop = MediaQuery.of(context).padding.top;
    final double blurHeight = safeAreaTop + 10 + 52; // 10 top padding + 52 pill height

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

  // ─────────────────────────────────────────────────────────
  // Floating Pill Header Builder
  // ─────────────────────────────────────────────────────────
  Widget _buildFloatingPillHeader(String category) {
    String titleText = "BOOKING DETAILS";
    if (category == 'Cancelled') {
      titleText = "CANCELLED";
    } else if (category == 'Completed') {
      titleText = "COMPLETED";
    } else {
      titleText = "UPCOMING";
    }

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFF201F1F),
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    titleText,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: _kAccent,
                      letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    if (category == 'Completed')
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: TextButton.icon(
                          onPressed: _downloadInvoice,
                          icon: _isDownloadingInvoice
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
                                )
                              : const Icon(Icons.download_rounded, color: Colors.white, size: 14),
                          label: const Text(
                            "Invoice",
                            style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, fontFamily: 'Inter'),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.08),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                        ),
                      )
                    else ...[
                      IconButton(
                        icon: const Icon(Icons.share_outlined, color: Colors.white, size: 18),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Link copied to clipboard!")),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.more_vert, color: Colors.white, size: 18),
                        onPressed: () {},
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
  }

  // ─────────────────────────────────────────────────────────
  // 1. UPCOMING & ONGOING LAYOUT
  // ─────────────────────────────────────────────────────────
  Widget _buildUpcomingLayout({
    required String displayTurfName,
    required String displayAddress,
    required String displayCity,
    required String displayTurfImage,
    required String formattedDate,
    required String slotDisplay,
    required int durationMin,
    required int price,
    required int amountPaid,
    required int amountBalance,
    required String category,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Image Card
        Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            image: DecorationImage(image: NetworkImage(displayTurfImage), fit: BoxFit.cover),
          ),
          child: Stack(
            children: [
              // Bottom dark gradient overlay
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black.withOpacity(0.1), Colors.black.withOpacity(0.8)],
                    ),
                  ),
                ),
              ),
              // Status Badge
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: category == 'Ongoing' ? _kAlert : _kAccent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    category == 'Ongoing' ? "Ongoing" : "Upcoming",
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      fontFamily: 'Montserrat',
                    ),
                  ),
                ),
              ),
              // Text Details Overlay
              Positioned(
                bottom: 16,
                left: 16,
                right: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayTurfName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Montserrat',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Main Arena, Pitch 2",
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 13,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Horizontal Info Bar Card
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildInfoItemCol(Icons.calendar_today_rounded, "Date", formattedDate.split(",")[0]),
              ),
              Container(width: 1, height: 35, color: Colors.white10),
              Expanded(
                child: _buildInfoItemCol(Icons.access_time_rounded, "Time", slotDisplay),
              ),
              Container(width: 1, height: 35, color: Colors.white10),
              Expanded(
                child: _buildInfoItemCol(Icons.timer_outlined, "Duration", "$durationMin mins"),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 2-Column: Location Card & Digital Ticket Card
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: Location Card
            Expanded(
              child: Container(
                height: 210,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Location",
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                    ),
                    const SizedBox(height: 10),
                    // Map view placeholder
                    Container(
                      height: 60,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: const DecorationImage(image: AssetImage("assets/images/loc_bg.png"), fit: BoxFit.cover),
                      ),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          child: const Icon(Icons.location_on, color: _kAccent, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      displayCity,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Text(
                        displayAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _kTextSecondary, fontSize: 11, fontFamily: 'Inter'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 28,
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {},
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.white.withOpacity(0.12)),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.directions_outlined, color: Colors.white, size: 12),
                            SizedBox(width: 4),
                            Text("Get Directions", style: TextStyle(color: Colors.white, fontSize: 10, fontFamily: 'Inter')),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Right: Digital Ticket Card
            Expanded(
              child: Container(
                height: 210,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Column(
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Digital Ticket",
                        style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(6),
                      child: Image.network(
                        "https://api.qrserver.com/v1/create-qr-code/?size=100x100&data=BK-${widget.bookingId}",
                        width: 80,
                        height: 80,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      "BK-${widget.bookingId.toUpperCase().substring(0, 8)}",
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      "Scan at entry",
                      style: TextStyle(color: _kTextMuted, fontSize: 10, fontFamily: 'Inter'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Payment Summary
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.check_circle, color: Color(0xFF00E676), size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      "Payment Summary",
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                    ),
                  ),
                  Text(
                    "Paid: ₹$amountPaid.00",
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                  ),
                ],
              ),
              if (amountBalance > 0) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Split Balance Due:",
                      style: TextStyle(color: _kTextSecondary, fontSize: 13, fontFamily: 'Inter'),
                    ),
                    Text(
                      "₹$amountBalance.00",
                      style: const TextStyle(color: _kAlert, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () => _completePayment(context, amountBalance),
                    icon: const Icon(Icons.payment, size: 16, color: Colors.black),
                    label: Text("Pay Balance Due (₹$amountBalance)"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kAccent,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Montserrat', fontSize: 13),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Amenities / Tags List
        const Text(
          "Amenities Provided",
          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildAmenityChip(Icons.shower_outlined, "Showers"),
              const SizedBox(width: 8),
              _buildAmenityChip(Icons.local_parking_rounded, "Parking"),
              const SizedBox(width: 8),
              _buildAmenityChip(Icons.build_outlined, "Equipment Rental"),
              const SizedBox(width: 8),
              _buildAmenityChip(Icons.coffee_outlined, "Cafeteria"),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Contact / Support Quick Buttons
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Calling owner (mock)...")),
                    );
                  },
                  icon: const Icon(Icons.phone_outlined, color: Colors.white, size: 16),
                  label: const Text("Contact Owner", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.12)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Opening support chat (mock)...")),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 16),
                  label: const Text("Chat with Support", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.12)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // Bottom Action Bar
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Reschedule option available via support.")),
                    );
                  },
                  icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                  label: const Text("Reschedule"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.08),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Montserrat', fontSize: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () => _cancelBooking(context),
                  icon: const Icon(Icons.cancel_outlined, size: 16),
                  label: const Text("Cancel Booking"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.08),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Montserrat', fontSize: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    showDialog(
                      context: context,
                      builder: (c) => AlertDialog(
                        backgroundColor: _kSurface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        title: const Text("Invite Friends", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat')),
                        content: const Text("Share this booking details with your friends so they can join!", style: TextStyle(color: _kTextSecondary, fontFamily: 'Inter')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(c);
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Invitation sent to friends!"), backgroundColor: Colors.green));
                            },
                            child: const Text("Invite Now", style: TextStyle(color: _kAccent, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.people_outline, size: 16),
                  label: const Text("Invite Friends"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.08),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Montserrat', fontSize: 13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Helper column inside Upcoming horizontal info card
  Widget _buildInfoItemCol(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: _kTextMuted, size: 18),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: _kTextMuted, fontSize: 11, fontFamily: 'Inter')),
        const SizedBox(height: 4),
        Text(value, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
      ],
    );
  }

  // Amenity chip helper
  Widget _buildAmenityChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Row(
        children: [
          Icon(icon, color: _kAccent, size: 16),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'Inter', fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // 2. COMPLETED LAYOUT
  // ─────────────────────────────────────────────────────────
  Widget _buildCompletedLayout({
    required String turfId,
    required String displayTurfName,
    required String displayAddress,
    required String displayTurfImage,
    required String formattedDate,
    required int durationMin,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Card: Booking Summary + Timeline tracker
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayTurfName,
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "Turf 4 - Football",
                          style: TextStyle(color: _kTextSecondary, fontSize: 13, fontFamily: 'Inter'),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E676).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      "Completed",
                      style: TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.bold, fontSize: 11, fontFamily: 'Montserrat'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // Horizontal Node Tracker Timeline
              Row(
                children: [
                  _buildTimelineNode(Icons.calendar_today_rounded, "Booked", true),
                  _buildTimelineLine(true),
                  _buildTimelineNode(Icons.payment_rounded, "Paid", true),
                  _buildTimelineLine(true),
                  _buildTimelineNode(Icons.check_circle_outline, "Confirmed", true),
                  _buildTimelineLine(true),
                  _buildTimelineNode(Icons.sports_soccer, "Played", true),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Match Summary Section
        const Text(
          "Match Summary",
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            // Goals Scored (Interactive!)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                height: 105,
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.04)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Goals Scored", style: TextStyle(color: _kTextSecondary, fontSize: 12, fontFamily: 'Inter')),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("$_goalsScored", style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () => _updateGoals(-1),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
                                child: const Icon(Icons.remove, color: Colors.white, size: 14),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _updateGoals(1),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
                                child: const Icon(Icons.add, color: Colors.white, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Total Time Card
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                height: 105,
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.04)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Total Time", style: TextStyle(color: _kTextSecondary, fontSize: 12, fontFamily: 'Inter')),
                    const Spacer(),
                    Text("$durationMin Min", style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
                    const Spacer(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Opponent Card (Editable!)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  final ctrl = TextEditingController(text: _opponentName);
                  showDialog(
                    context: context,
                    builder: (c) => AlertDialog(
                      backgroundColor: _kSurface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      title: const Text("Edit Opponent Team", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat')),
                      content: TextField(
                        controller: ctrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: "Enter Opponent Name",
                          hintStyle: TextStyle(color: Colors.white30),
                        ),
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(c);
                            _updateOpponent(ctrl.text);
                          },
                          child: const Text("Save", style: TextStyle(color: _kAccent, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  height: 105,
                  decoration: BoxDecoration(
                    color: _kCardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.04)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Opponent", style: TextStyle(color: _kTextSecondary, fontSize: 12, fontFamily: 'Inter')),
                          Icon(Icons.edit, size: 12, color: _kTextMuted),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        _opponentName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Rate Your Experience Card
        const Text(
          "Rate Your Experience",
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: [
              // Rating Stars Row
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starVal = index + 1;
                  final isSelected = starVal <= _rating;
                  return IconButton(
                    icon: Icon(
                      isSelected ? Icons.star_rounded : Icons.star_border_rounded,
                      color: isSelected ? Colors.amber : _kTextMuted,
                      size: 32,
                    ),
                    onPressed: () => _updateRating(starVal),
                  );
                }),
              ),
              const SizedBox(height: 12),
              // Feedback input text box with submit button inside
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _commentController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: "Add your comments...",
                          hintStyle: TextStyle(color: Colors.white24, fontSize: 13),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    if (_isSubmittingComment)
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      IconButton(
                        icon: const Icon(Icons.check, color: _kAccent),
                        onPressed: _submitComment,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Book Again Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: _kSecondary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _kSecondary.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_month, color: _kSecondary, size: 24),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  "Book Again",
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SlotBookingScreen(
                        turfId: turfId,
                        turfName: displayTurfName,
                        turfImage: displayTurfImage,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kSecondary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Text("View Turf Details", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Recommended Turfs Section
        _buildRecommendedTurfsSection(currentTurfId: turfId),
      ],
    );
  }

  // Timeline node builder helper
  Widget _buildTimelineNode(IconData icon, String label, bool active) {
    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: active ? _kAccent.withOpacity(0.1) : Colors.white10,
            shape: BoxShape.circle,
            border: Border.all(color: active ? _kAccent : Colors.white24),
          ),
          child: Icon(icon, color: active ? _kAccent : _kTextMuted, size: 16),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _kTextMuted,
            fontSize: 9,
            fontWeight: FontWeight.w600,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  // Timeline connecting line helper
  Widget _buildTimelineLine(bool active) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 15),
        child: Container(
          height: 2,
          color: active ? _kAccent : Colors.white10,
        ),
      ),
    );
  }

  // Recommended Turfs Builder
  Widget _buildRecommendedTurfsSection({required String currentTurfId}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Recommended Turfs",
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 10),
        FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance.collection('turfs').get(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
            }
            final list = snapshot.data!.docs.where((doc) => doc.id != currentTurfId).take(4).toList();
            if (list.isEmpty) return const SizedBox();

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: list.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = data['turf_name'] ?? 'Turf';
                  final address = data['address'] ?? data['location'] ?? 'Location';
                  final rating = data['rating'] ?? '4.5';
                  final price = data['price_morning'] ?? data['price_afternoon'] ?? '500';
                  final imageUrl = (data['images'] != null && (data['images'] as List).isNotEmpty)
                      ? data['images'][0]
                      : "https://i.ibb.co/vJkFq7k/no-image.jpg";

                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SlotBookingScreen(
                            turfId: doc.id,
                            turfName: name,
                            turfImage: imageUrl,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 140,
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _kCardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.04)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(imageUrl, height: 75, width: double.infinity, fit: BoxFit.cover),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _kTextMuted, fontSize: 9, fontFamily: 'Inter'),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.star, color: Colors.amber, size: 10),
                                  const SizedBox(width: 2),
                                  Text("$rating", style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'Inter')),
                                ],
                              ),
                              Text("₹$price", style: const TextStyle(color: _kAccent, fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────
  // 3. CANCELLED LAYOUT
  // ─────────────────────────────────────────────────────────
  Widget _buildCancelledLayout({
    required String displayTurfName,
    required String formattedDate,
    required String slotDisplay,
    required int price,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Card: Cancelled info
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      "Cancelled",
                      style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 11, fontFamily: 'Montserrat'),
                    ),
                  ),
                  const Icon(Icons.sports_soccer, color: _kTextMuted, size: 20),
                ],
              ),
              const SizedBox(height: 20),
              _buildCancelledRow("Turf:", displayTurfName),
              const SizedBox(height: 8),
              _buildCancelledRow("Date:", formattedDate),
              const SizedBox(height: 8),
              _buildCancelledRow("Time:", slotDisplay),
              const SizedBox(height: 8),
              _buildCancelledRow("Booking ID:", "#BK${widget.bookingId.toUpperCase().substring(0, 8)}"),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Cancellation Details
        const Text(
          "Cancellation Details",
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.04)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.person, color: _kTextMuted, size: 20),
                    SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Reason", style: TextStyle(color: _kTextMuted, fontSize: 11, fontFamily: 'Inter')),
                        SizedBox(height: 2),
                        Text("Personal", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.04)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: _kAccent, size: 20),
                    SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Refund Status", style: TextStyle(color: _kTextMuted, fontSize: 11, fontFamily: 'Inter')),
                        SizedBox(height: 2),
                        Text("Processed", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Refund Timeline
        const Text(
          "Refund Timeline",
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _buildTimelineNode(Icons.check, "Request Submitted", true),
                  _buildTimelineLine(true),
                  _buildTimelineNode(Icons.check, "Approved", true),
                  _buildTimelineLine(false), // Next segment is not completed
                  // Processed Dot (red target node)
                  Column(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.redAccent, width: 2),
                        ),
                        child: Center(
                          child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        "Processed",
                        style: TextStyle(color: Colors.redAccent, fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'Inter'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Payment Refund Summary Card
        const Text(
          "Payment Summary",
          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: [
              _buildSummaryRow("Total Paid:", "₹$price.00"),
              const SizedBox(height: 10),
              _buildSummaryRow("Refund Amount:", "₹$price.00"),
              const SizedBox(height: 10),
              _buildSummaryRow("Refund Method:", "Original UPI Payment"),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Recommended Turfs Section
        _buildRecommendedTurfsSection(currentTurfId: ""),

        const SizedBox(height: 24),

        // Bottom Action buttons
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Contacting Support...")));
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.12)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  child: const Text("Contact Support", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  child: const Text("Make a New Booking", style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Row helpers for cancelled details
  Widget _buildCancelledRow(String label, String value) {
    return Row(
      children: [
        Text(label, style: const TextStyle(color: _kTextMuted, fontSize: 13, fontFamily: 'Inter')),
        const SizedBox(width: 8),
        Expanded(child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat'))),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _kTextSecondary, fontSize: 13, fontFamily: 'Inter')),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Montserrat')),
      ],
    );
  }

  // --------------------- COMPLETE PAYMENT ---------------------
  Future<void> _completePayment(BuildContext context, int amount) async {
    final bookingTimestamp = widget.bookingData['timestamp'];
    if (bookingTimestamp == null) return;

    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Complete Payment", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat')),
        content: Text("Proceed to pay the remaining balance of ₹$amount?", style: const TextStyle(color: Colors.white70, fontFamily: 'Inter')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () async {
              Navigator.pop(c);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Processing Payment...")));

              try {
                final querySnapshot = await FirebaseFirestore.instance
                    .collection('bookings')
                    .where('timestamp', isEqualTo: bookingTimestamp)
                    .get();

                WriteBatch batch = FirebaseFirestore.instance.batch();
                final docs = querySnapshot.docs;

                if (docs.isNotEmpty) {
                  final mainDoc = docs.first;
                  final totalAmount = mainDoc['amount_total'] ?? 0;

                  batch.update(mainDoc.reference, {
                    'amount_balance': 0,
                    'amount_paid': totalAmount,
                    'status': 'confirmed'
                  });

                  for (int i = 1; i < docs.length; i++) {
                    batch.update(docs[i].reference, {
                      'amount_balance': 0,
                      'amount_paid': 0,
                      'amount_total': 0,
                      'status': 'merged_legacy'
                    });
                  }
                }

                await batch.commit();

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Payment Successful!"), backgroundColor: Colors.green));
                  Navigator.pop(context);
                }
              } catch (e) {
                debugPrint("Payment completion error: $e");
              }
            },
            child: const Text("Pay Now", style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --------------------- CANCEL BOOKING ---------------------
  void _cancelBooking(BuildContext context) async {
    final confirm = await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Cancel Booking?", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat')),
        content: const Text("Are you sure you want to cancel this booking?\nThis action cannot be undone.", style: TextStyle(color: Colors.white70, fontFamily: 'Inter')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("No, Keep it", style: TextStyle(color: Colors.white54))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("Yes, Cancel", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold))),
        ],
      ),
    );

    if (confirm != true) return;

    await ref.read(bookingRepositoryProvider).cancelBooking(widget.bookingId);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Booking Cancelled!"), backgroundColor: Colors.redAccent));
      Navigator.pop(context);
    }
  }
}
