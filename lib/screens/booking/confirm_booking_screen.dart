import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import '../../widgets/glass_pane.dart';
import '../../services/analytics_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/auth_repository.dart';

class ConfirmBookingScreen extends ConsumerStatefulWidget {
  final String turfId;
  final String turfName;
  final String turfImage;
  final String turfAddress;
  final String turfOwnerId;
  final DateTime date;
  final List<String> selectedSlots;
  final Map<String, int> slotPrices;
  final int totalPrice;

  const ConfirmBookingScreen({
    super.key,
    required this.turfId,
    required this.turfName,
    required this.turfImage,
    required this.turfAddress,
    required this.turfOwnerId,
    required this.date,
    required this.selectedSlots,
    required this.slotPrices,
    required this.totalPrice,
  });

  @override
  ConsumerState<ConfirmBookingScreen> createState() => _ConfirmBookingScreenState();
}

class _ConfirmBookingScreenState extends ConsumerState<ConfirmBookingScreen> {
  bool _isLoading = false;
  bool _isFullPayment = true;
  bool _usePlayCoins = false;
  
  final TextEditingController _promoController = TextEditingController();
  bool _promoApplied = false;
  int _promoDiscount = 0;
  
  final int _playCoinsValue = 50; // Mock play coins value (₹50 discount)
  final int _convenienceFee = 20; // Convenience fee ₹20

  // Theme Colors
  final Color backgroundColor = const Color(0xFF131313);
  final Color surfaceColor = const Color(0xFF1E1E1E);
  final Color accentColor = const Color(0xFFCCFF00); // Volt Green
  final Color secondaryColor = const Color(0xFF0070FF); // Electric Blue
  final Color alertColor = const Color(0xFFFF4D00); // Vibrant Orange

  @override
  void initState() {
    super.initState();
    // Track funnel: confirm screen loaded
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(analyticsServiceProvider).logEvent(FunnelEvent.confirmBooking, params: {
        'turf_id': widget.turfId,
        'slot_count': widget.selectedSlots.length,
        'total_price': widget.totalPrice,
      });
    });
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  // ✅ Functional Payment & DB Writing matching the exact schema
  Future<void> _processPaymentAndBook() async {
    if (widget.selectedSlots.isEmpty) return;

    setState(() => _isLoading = true);

    // Track funnel: payment initiated
    ref.read(analyticsServiceProvider).logEvent(FunnelEvent.initiatePayment, params: {
      'turf_id': widget.turfId,
      'total_payable': _calculateTotalPayable(),
    });

    final currentUser = ref.read(authRepositoryProvider).currentUser;
    final firestore = FirebaseFirestore.instance;

    // Date Format: DD/MM/YYYY
    String slotDateFormatted = DateFormat('dd/MM/yyyy').format(widget.date);

    // Calculate Financials
    int totalPayable = _calculateTotalPayable();
    int payableNow = _isFullPayment ? totalPayable : (totalPayable / 2).ceil();
    int balanceAmount = totalPayable - payableNow;

    // 1. Sort Slots
    List<String> sortedSlots = List.from(widget.selectedSlots)..sort();

    // 2. Create Display String
    String startTime = sortedSlots.first.split('-')[0].trim();
    String endTime = sortedSlots.last.split('-')[1].trim();
    String displaySlotRange = "$startTime - $endTime";

    try {
      // Simulate Payment Gateway
      await Future.delayed(const Duration(seconds: 2));

      // --- STEP 1: Generate the Reference First ---
      DocumentReference newBookingRef = firestore.collection("bookings").doc();
      String generatedBookingId = newBookingRef.id;

      // 3. Prepare Data Object aligning to exact collection schema
      Map<String, dynamic> bookingData = {
        "booking_id": generatedBookingId,
        "slots": sortedSlots,
        "slot": displaySlotRange,
        "turf_id": widget.turfId,
        "turf_name": widget.turfName,
        "owner_id": widget.turfOwnerId,
        "user_id": currentUser?.uid,
        "booked_by": "user",
        "amount_total": totalPayable,
        "amount_paid": payableNow,
        "amount_balance": balanceAmount,
        "payment_method": "UPI",
        "slot_date": slotDateFormatted,
        "timestamp": FieldValue.serverTimestamp(),
        "status": "confirmed",
      };

      // --- STEP 2: Write to Firestore ---
      await newBookingRef.set(bookingData);

      if (!mounted) return;

      // Track funnel: booking success
      ref.read(analyticsServiceProvider).logEvent(FunnelEvent.bookingSuccess, params: {
        'booking_id': generatedBookingId,
        'turf_id': widget.turfId,
        'amount_paid': payableNow,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Booking Confirmed! Payment Successful."),
          backgroundColor: accentColor,
          behavior: SnackBarBehavior.floating,
        ),
      );

      // Pop back to home / dashboard root
      Navigator.of(context).popUntil((route) => route.isFirst);

    } catch (e) {
      if (!mounted) return;
      // Track funnel: booking failed
      ref.read(analyticsServiceProvider).logEvent(FunnelEvent.bookingFailed, params: {
        'turf_id': widget.turfId,
        'error': e.toString(),
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: ${e.toString()}"),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int _calculateTotalPayable() {
    int discount = 0;
    if (_usePlayCoins) {
      discount += _playCoinsValue;
    }
    if (_promoApplied) {
      discount += _promoDiscount;
    }
    int payable = widget.totalPrice - discount + _convenienceFee;
    return payable < 0 ? 0 : payable;
  }

  void _applyPromoCode() {
    final code = _promoController.text.trim().toUpperCase();
    if (code == "MATCHDAY") {
      setState(() {
        _promoApplied = true;
        _promoDiscount = 100; // Flat ₹100 off
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Promo Applied! You saved ₹100."),
          backgroundColor: accentColor,
        ),
      );
    } else if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a promo code.")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Invalid Promo Code. Try 'MATCHDAY'"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    int totalPayable = _calculateTotalPayable();
    int payableNow = _isFullPayment ? totalPayable : (totalPayable / 2).ceil();
    int balanceAmount = totalPayable - payableNow;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "CONFIRM BOOKING",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontFamily: 'Montserrat',
            fontStyle: FontStyle.italic,
            letterSpacing: 1.0,
          ),
        ),
      ),
      body: Stack(
        children: [
          // Background Glow
          Positioned(
            bottom: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: secondaryColor.withOpacity(0.06),
              ),
            ),
          ),

          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Turf Summary Tile
                GlassPane(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(
                          widget.turfImage,
                          width: 85,
                          height: 85,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.turfName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Montserrat',
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              "5v5 Standard Pitch",
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 13,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Icons.location_on, color: secondaryColor, size: 14),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    widget.turfAddress,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white38,
                                      fontSize: 12,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Selected Details
                const Text(
                  "Booking Schedule",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Montserrat',
                  ),
                ),
                const SizedBox(height: 10),
                GlassPane(
                  borderRadius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      _rowDetail("Date", DateFormat("EEEE, d MMMM yyyy").format(widget.date)),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(color: Colors.white10, height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Slots",
                            style: TextStyle(color: Colors.white60, fontFamily: 'Inter'),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 6,
                                runSpacing: 6,
                                children: widget.selectedSlots.map((s) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                                  ),
                                  child: Text(
                                    s.split(" - ")[0],
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Montserrat',
                                    ),
                                  ),
                                )).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Offers & Promo Code text field inside dotted-border glass container
                const Text(
                  "Offers & Promos",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Montserrat',
                  ),
                ),
                const SizedBox(height: 10),
                CustomPaint(
                  painter: DashedBorderPainter(
                    color: accentColor.withOpacity(0.3),
                    radius: 20,
                    strokeWidth: 1.5,
                  ),
                  child: GlassPane(
                    borderRadius: 20,
                    color: Colors.white.withOpacity(0.02),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.local_offer_outlined, color: accentColor, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _promoController,
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontFamily: 'Inter'),
                            decoration: const InputDecoration(
                              hintText: "Enter Code (e.g. MATCHDAY)",
                              hintStyle: TextStyle(color: Colors.white30, fontSize: 13, fontFamily: 'Inter'),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _promoApplied ? null : _applyPromoCode,
                          child: Text(
                            _promoApplied ? "APPLIED" : "APPLY",
                            style: TextStyle(
                              color: _promoApplied ? Colors.white38 : accentColor,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Montserrat',
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Play Coins Section
                GlassPane(
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.amber.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.monetization_on, color: Colors.amber, size: 20),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Sports Play Coins",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                fontFamily: 'Montserrat',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Balance: $_playCoinsValue coins available",
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            "Save ₹$_playCoinsValue",
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Inter',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Checkbox(
                            value: _usePlayCoins,
                            activeColor: accentColor,
                            checkColor: Colors.black,
                            onChanged: (val) {
                              setState(() {
                                _usePlayCoins = val ?? false;
                              });
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Choose Payment Mode (Full vs Partial)
                const Text(
                  "Choose Payment Mode",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Montserrat',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isFullPayment = true),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _isFullPayment ? accentColor.withOpacity(0.08) : Colors.white.withOpacity(0.02),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _isFullPayment ? accentColor : Colors.white.withOpacity(0.08),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Full Pay",
                                    style: TextStyle(
                                      color: _isFullPayment ? Colors.white : Colors.white60,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Montserrat',
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (_isFullPayment)
                                    Icon(Icons.check_circle, color: accentColor, size: 16),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "100% upfront booking guarantee.",
                                style: TextStyle(color: Colors.white38, fontSize: 11, fontFamily: 'Inter'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isFullPayment = false),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: !_isFullPayment ? secondaryColor.withOpacity(0.08) : Colors.white.withOpacity(0.02),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: !_isFullPayment ? secondaryColor : Colors.white.withOpacity(0.08),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Split Pay",
                                    style: TextStyle(
                                      color: !_isFullPayment ? Colors.white : Colors.white60,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Montserrat',
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (!_isFullPayment)
                                    Icon(Icons.check_circle, color: secondaryColor, size: 16),
                                ],
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "Pay 50% now, remainder at venue.",
                                style: TextStyle(color: Colors.white38, fontSize: 11, fontFamily: 'Inter'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Cancellation Policy Alert Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: alertColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: alertColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded, color: alertColor, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Cancellation Policy",
                              style: TextStyle(
                                color: alertColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                fontFamily: 'Montserrat',
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              "Get 100% refund if cancelled up to 6 hours before slot. No refund for late cancellations.",
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontFamily: 'Inter',
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Pricing Summary Breakdown
                const Text(
                  "Payment Summary",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Montserrat',
                  ),
                ),
                const SizedBox(height: 10),
                GlassPane(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _rowDetail("Turf Rate", "₹${widget.totalPrice}"),
                      if (_usePlayCoins) ...[
                        const SizedBox(height: 8),
                        _rowDetail("Play Coins Discount", "-₹$_playCoinsValue", isDiscount: true),
                      ],
                      if (_promoApplied) ...[
                        const SizedBox(height: 8),
                        _rowDetail("Promo Discount", "-₹$_promoDiscount", isDiscount: true),
                      ],
                      const SizedBox(height: 8),
                      _rowDetail("Convenience Fee", "₹$_convenienceFee"),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(color: Colors.white10, height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Total Payable",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Montserrat',
                            ),
                          ),
                          Text(
                            "₹$totalPayable",
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Montserrat',
                            ),
                          ),
                        ],
                      ),
                      if (!_isFullPayment) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(color: Colors.white10, height: 1),
                        ),
                        _rowDetail("Pay Now", "₹$payableNow"),
                        const SizedBox(height: 6),
                        _rowDetail("Payable at Venue", "₹$balanceAmount", isWarning: true),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 120),
              ],
            ),
          ),

          // Bottom Stick Action button
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: GlassPane(
              borderRadius: 24,
              color: Colors.black.withOpacity(0.8),
              padding: const EdgeInsets.all(16),
              child: SafeArea(
                top: false,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _processPaymentAndBook,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.white12,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 8,
                    shadowColor: accentColor.withOpacity(0.3),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "PAY ₹$payableNow VIA UPI",
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                fontFamily: 'Montserrat',
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.payment, size: 16, color: Colors.black),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowDetail(String label, String value, {bool isDiscount = false, bool isWarning = false}) {
    Color valColor = Colors.white;
    if (isDiscount) {
      valColor = accentColor;
    } else if (isWarning) {
      valColor = alertColor;
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 13,
            fontFamily: 'Inter',
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
            fontFamily: 'Montserrat',
          ),
        ),
      ],
    );
  }
}

// Custom Painter for dotted border
class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;
  final double dash;
  final double radius;

  DashedBorderPainter({
    this.color = Colors.white24,
    this.strokeWidth = 1.0,
    this.gap = 4.0,
    this.dash = 6.0,
    this.radius = 16.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Radius.circular(radius),
      ));

    final dashPath = Path();
    double distance = 0.0;
    for (PathMetric measurePath in path.computeMetrics()) {
      while (distance < measurePath.length) {
        dashPath.addPath(
          measurePath.extractPath(distance, distance + dash),
          Offset.zero,
        );
        distance += dash + gap;
      }
    }
    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}