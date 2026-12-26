//lib/home/booking_history_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:convert';

import 'booking_details_screen.dart';
import '../../widgets/skeleton_loader.dart';
import '../../repositories/booking_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ─────────────────────────────────────────────────────────
// Theme constants
// ─────────────────────────────────────────────────────────
const Color _kBgColor = Color(0xFF131313);
const Color _kAccent = Color(0xFFCCFF00);
const Color _kLiveOrange = Color(0xFFFF4D00);
const Color _kCardBg = Color(0xFF2A2A2A);
const Color _kSurfaceLow = Color(0xFF1B1B1C);
const Color _kSurface = Color(0xFF202020);
const Color _kBorder = Color(0xFF444748);
const Color _kTextPrimary = Colors.white;
const Color _kTextSecondary = Color(0xFFC4C7C7);
const Color _kTextMuted = Color(0xFF8E9192);

class BookingHistoryScreen extends ConsumerStatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  ConsumerState<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends ConsumerState<BookingHistoryScreen> with TickerProviderStateMixin {
  int _selectedTabIndex = 0;
  final List<String> _tabs = ['All', 'Upcoming', 'Ongoing', 'Completed', 'Cancelled'];

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index != _selectedTabIndex) {
        setState(() {
          _selectedTabIndex = _tabController.index;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ──── SLOT GROUPING LOGIC (preserved) ────

  List<Map<String, dynamic>> _groupBookings(List<QueryDocumentSnapshot> docs) {
    if (docs.isEmpty) return [];

    List<Map<String, dynamic>> rawList = docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      data['primary_id'] = doc.id;
      return data;
    }).toList();

    rawList.sort((a, b) {
      Timestamp tA = a['timestamp'];
      Timestamp tB = b['timestamp'];
      int timeComp = tB.compareTo(tA);
      if (timeComp != 0) return timeComp;

      DateTime? slotA = _parseSlotStart(a['slot']);
      DateTime? slotB = _parseSlotStart(b['slot']);
      return (slotA ?? DateTime(0)).compareTo(slotB ?? DateTime(0));
    });

    List<Map<String, dynamic>> grouped = [];

    for (var currentData in rawList) {
      if (grouped.isEmpty) {
        grouped.add(currentData);
        continue;
      }

      var lastGroup = grouped.last;
      bool sameTimestamp = lastGroup['timestamp'] == currentData['timestamp'];
      bool sameTurf = lastGroup['turf_id'] == currentData['turf_id'];

      if (sameTimestamp && sameTurf) {
        try {
          String lastEndTime = lastGroup['slot'].split(" - ")[1].trim();
          String currentStartTime = currentData['slot'].split(" - ")[0].trim();

          if (lastEndTime == currentStartTime) {
            String newStart = lastGroup['slot'].split(" - ")[0];
            String newEnd = currentData['slot'].split(" - ")[1];
            lastGroup['slot'] = "$newStart - $newEnd";

            if (lastGroup['amount_paid'] != null && currentData['amount_paid'] != null) {
              num p1 = lastGroup['amount_paid'];
              num p2 = currentData['amount_paid'];
              lastGroup['amount_paid'] = p1 + p2;
            }
            continue;
          }
        } catch (e) {
          debugPrint("Merge error: $e");
        }
      }

      grouped.add(currentData);
    }

    return grouped;
  }

  DateTime? _parseSlotStart(String? slotStr) {
    if (slotStr == null) return null;
    try {
      String startTime = slotStr.split(" - ")[0].trim();
      return DateFormat("h:mm a").parse(startTime);
    } catch (e) {
      return null;
    }
  }

  // ──── CATEGORIZE BOOKINGS ────

  String _categorizeBooking(Map<String, dynamic> booking) {
    final status = (booking['status'] ?? 'confirmed').toString().toLowerCase();
    if (status == 'cancelled') return 'Cancelled';
    if (status == 'completed') return 'Completed';

    // Parse slot_date to determine upcoming vs ongoing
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

  List<Map<String, dynamic>> _filterBookings(
      List<Map<String, dynamic>> all, String tab) {
    if (tab == 'All') return all;
    return all.where((b) => _categorizeBooking(b) == tab).toList();
  }

  Map<String, int> _countStats(List<Map<String, dynamic>> all) {
    int upcoming = 0, active = 0, completed = 0, hours = 0;
    for (var b in all) {
      final cat = _categorizeBooking(b);
      if (cat == 'Upcoming') upcoming++;
      if (cat == 'Ongoing') active++;
      if (cat == 'Completed') {
        completed++;
        // Estimate hours from slot
        try {
          final parts = b['slot'].split(" - ");
          final start = DateFormat("h:mm a").parse(parts[0].trim());
          final end = DateFormat("h:mm a").parse(parts[1].trim());
          hours += end.difference(start).inHours.abs();
        } catch (_) {
          hours += 1;
        }
      }
    }
    return {
      'upcoming': upcoming,
      'active': active,
      'completed': completed,
      'hours': hours,
    };
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return Scaffold(
        backgroundColor: _kBgColor,
        body: SafeArea(
          child: Column(
            children: [
              _buildPillHeader(),
              const Expanded(
                child: Center(
                  child: Text("Please login first.",
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bookingsAsync = ref.watch(bookingsStreamProvider);

    return Scaffold(
      backgroundColor: _kBgColor,
      body: SafeArea(
        child: bookingsAsync.when(
          data: (snapshot) {
            final allGrouped = _groupBookings(snapshot.docs);
            // Cache for offline use
            ref.read(bookingRepositoryProvider).cacheBookings(allGrouped);
            final stats = _countStats(allGrouped);
            return _buildMainContent(allGrouped, stats);
          },
          loading: () => Column(
            children: [
              _buildPillHeader(),
              const StatsRowSkeleton(),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 5,
                  itemBuilder: (_, __) => const BookingCardSkeleton(),
                ),
              ),
            ],
          ),
          error: (err, stack) {
            debugPrint("Error loading live bookings: $err");
            // Offline fallback
            final cachedBookingsAsync = ref.watch(cachedBookingsProvider);
            return cachedBookingsAsync.when(
              data: (cached) {
                if (cached.isEmpty) {
                  return Column(
                    children: [
                      _buildPillHeader(),
                      const Expanded(
                        child: Center(
                          child: Text(
                            "Error loading bookings.\nNo offline data available.",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                final stats = _countStats(cached);
                return _buildMainContent(cached, stats, isOffline: true);
              },
              loading: () => Column(
                children: [
                  _buildPillHeader(),
                  const StatsRowSkeleton(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 5,
                      itemBuilder: (_, __) => const BookingCardSkeleton(),
                    ),
                  ),
                ],
              ),
              error: (cErr, cStack) => Column(
                children: [
                  _buildPillHeader(),
                  const Expanded(
                    child: Center(
                      child: Text(
                        "Error loading bookings.\nNo offline data available.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Shared content builder used for both live and offline data.
  Widget _buildMainContent(
    List<Map<String, dynamic>> allGrouped,
    Map<String, int> stats, {
    bool isOffline = false,
  }) {
    return Column(
      children: [
        _buildPillHeader(),
        if (isOffline)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF3A2A00),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFF9800).withOpacity(0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_rounded, color: Color(0xFFFF9800), size: 14),
                SizedBox(width: 6),
                Text('Showing cached data',
                    style: TextStyle(color: Color(0xFFFF9800), fontSize: 12)),
              ],
            ),
          ),
        _buildSummaryStats(stats),
        _buildStatusTabs(),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            physics: const BouncingScrollPhysics(),
            children: List.generate(_tabs.length, (tabIndex) {
              final tabName = _tabs[tabIndex];
              final tabFiltered = _filterBookings(allGrouped, tabName);

              // Separate ongoing for the "Active Now" section
              final tabOngoing = allGrouped
                  .where((b) => _categorizeBooking(b) == 'Ongoing')
                  .toList();
              // Completed for "Play Again"
              final tabCompleted = allGrouped
                  .where((b) => _categorizeBooking(b) == 'Completed')
                  .toList();

              if (tabFiltered.isEmpty &&
                  !(tabOngoing.isNotEmpty && (tabIndex == 0 || tabIndex == 2)) &&
                  !(tabCompleted.isNotEmpty && (tabIndex == 0 || tabIndex == 3))) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.event_busy_rounded,
                          size: 60, color: Colors.white24),
                      SizedBox(height: 16),
                      Text("No bookings found.",
                          style: TextStyle(
                              fontSize: 16, color: Colors.white54)),
                    ],
                  ),
                );
              }

              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  // ── Active Now
                  if (tabOngoing.isNotEmpty && (tabIndex == 0 || tabIndex == 2)) ...[
                    _buildActiveNowSection(tabOngoing.first),
                    const SizedBox(height: 12),
                  ],

                  // Section Header
                  if (tabFiltered.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                      child: Text(
                        tabIndex == 0 ? 'All Bookings' : tabName,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: _kTextPrimary,
                        ),
                      ),
                    ),

                  // Cards
                  ...tabFiltered.map((booking) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 6),
                      child: _PremiumBookingCard(
                        data: booking,
                        bookingId: booking['primary_id'] ?? '',
                        category: _categorizeBooking(booking),
                      ),
                    );
                  }),

                  // ── Play Again Section
                  if (tabCompleted.isNotEmpty && (tabIndex == 0 || tabIndex == 3)) ...[
                    const SizedBox(height: 12),
                    _buildPlayAgainSection(tabCompleted),
                  ],
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  // ──── PILL HEADER ────

  Widget _buildPillHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF201F1F),
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        alignment: Alignment.center,
        child: const Text(
          "MY BOOKINGS",
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 18,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            color: _kAccent,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );
  }

  // ──── SUMMARY STATS ────

  Widget _buildSummaryStats(Map<String, int> stats) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildStatCard(
              label: 'UPCOMING',
              value: '${stats['upcoming']}',
              valueColor: _kAccent,
            ),
            const SizedBox(width: 12),
            _buildStatCard(
              label: 'ACTIVE',
              value: '${stats['active']}',
              valueColor: _kTextPrimary,
              accentStripe: _kLiveOrange,
            ),
            const SizedBox(width: 12),
            _buildStatCard(
              label: 'COMPLETED',
              value: '${stats['completed']}',
              valueColor: _kTextPrimary,
            ),
            const SizedBox(width: 12),
            _buildStatCard(
              label: 'HOURS PLAYED',
              value: '${stats['hours']}',
              valueColor: _kTextPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required Color valueColor,
    Color? accentStripe,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 130),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kBorder),
      ),
      child: Stack(
        children: [
          if (accentStripe != null)
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: accentStripe,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _kTextMuted,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ──── STATUS TABS ────

  Widget _buildStatusTabs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: _kSurfaceLow,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: _kBorder),
        ),
        child: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(),
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: _kAccent,
            borderRadius: BorderRadius.circular(9999),
          ),
          overlayColor: WidgetStateProperty.all(Colors.transparent),
          dividerColor: Colors.transparent,
          labelColor: Colors.black,
          unselectedLabelColor: _kTextSecondary,
          labelStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          unselectedLabelStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          tabs: _tabs.map((tab) => Tab(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
              child: Text(tab),
            ),
          )).toList(),
          onTap: (index) {
            HapticFeedback.lightImpact();
          },
        ),
      ),
    );
  }

  // ──── ACTIVE NOW SECTION ────

  Widget _buildActiveNowSection(Map<String, dynamic> activeBooking) {
    final turfId = activeBooking['turf_id'];
    final slot = activeBooking['slot'] ?? 'N/A';
    final turfName = activeBooking['turf_name'] ?? 'Unknown Turf';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Active Now',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _kTextPrimary,
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance
                .collection('turfs')
                .doc(turfId)
                .get(),
            builder: (context, snapshot) {
              String displayImage = '';
              String displayName = turfName;

              if (snapshot.hasData && snapshot.data!.exists) {
                final turfData =
                    snapshot.data!.data() as Map<String, dynamic>;
                if (turfData['turf_name'] != null) {
                  displayName = turfData['turf_name'];
                }
                if (turfData['images'] != null &&
                    (turfData['images'] as List).isNotEmpty) {
                  displayImage = turfData['images'][0];
                }
              }

              return Container(
                decoration: BoxDecoration(
                  color: _kCardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _kBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    // Hero Image
                    SizedBox(
                      height: 160,
                      width: double.infinity,
                      child: Stack(
                        children: [
                          if (displayImage.isNotEmpty)
                            Positioned.fill(
                              child: Image.network(
                                displayImage,
                                fit: BoxFit.cover,
                                color: Colors.black.withOpacity(0.4),
                                colorBlendMode: BlendMode.darken,
                                errorBuilder: (_, __, ___) => Container(
                                  color: const Color(0xFF0E0E0E),
                                ),
                              ),
                            )
                          else
                            Container(color: const Color(0xFF0E0E0E)),

                          // Gradient overlay
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    _kBgColor.withOpacity(0.95),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // LIVE badge
                          Positioned(
                            top: 12,
                            right: 12,
                            child: _LiveBadge(),
                          ),
                        ],
                      ),
                    ),

                    // Content
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        color: _kTextPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.access_time,
                                            size: 14,
                                            color: _kTextSecondary),
                                        const SizedBox(width: 4),
                                        Text(
                                          slot,
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 14,
                                            color: _kTextSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    'TIME REMAINING',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                      color: _kTextMuted,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  _CountdownTimer(),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Gate info row
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _kSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _kBorder),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.login_rounded,
                                    color: _kAccent, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: const [
                                      Text(
                                        'Gate Open',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: _kTextPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Scan QR at entry',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11,
                                          color: _kTextMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.mediumImpact();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _kAccent,
                                      borderRadius:
                                          BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.directions_rounded,
                                            color: Colors.black,
                                            size: 16),
                                        SizedBox(width: 6),
                                        Text(
                                          'NAVIGATE',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.black,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ──── PLAY AGAIN SECTION ────

  Widget _buildPlayAgainSection(List<Map<String, dynamic>> completed) {
    // Deduplicate by turf_id, keep only unique turfs
    final seenTurfs = <String>{};
    final unique = <Map<String, dynamic>>[];
    for (var b in completed) {
      final id = b['turf_id'] ?? '';
      if (id.isNotEmpty && !seenTurfs.contains(id)) {
        seenTurfs.add(id);
        unique.add(b);
      }
    }
    if (unique.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Play Again',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: _kTextPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: unique.length.clamp(0, 5),
              itemBuilder: (context, index) {
                final booking = unique[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _PlayAgainCard(booking: booking),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// LIVE BADGE (animated pulse)
// ─────────────────────────────────────────────────────────
class _LiveBadge extends StatefulWidget {
  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.6, end: 1.0).animate(_controller),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _kLiveOrange,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _kLiveOrange.withOpacity(0.4),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, color: Colors.white, size: 7),
            SizedBox(width: 5),
            Text(
              'LIVE',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// COUNTDOWN TIMER
// ─────────────────────────────────────────────────────────
class _CountdownTimer extends StatefulWidget {
  @override
  State<_CountdownTimer> createState() => _CountdownTimerState();
}

class _CountdownTimerState extends State<_CountdownTimer> {
  Timer? _timer;
  Duration _remaining = const Duration(hours: 1, minutes: 24, seconds: 15);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remaining.inSeconds > 0 && mounted) {
        setState(() {
          _remaining = _remaining - const Duration(seconds: 1);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = _remaining.inHours.toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return Text(
      '$h:$m:$s',
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 26,
        fontWeight: FontWeight.w800,
        color: _kLiveOrange,
        letterSpacing: -1.0,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// PREMIUM BOOKING CARD
// ─────────────────────────────────────────────────────────
class _PremiumBookingCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String bookingId;
  final String category;

  const _PremiumBookingCard({
    required this.data,
    required this.bookingId,
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    final turfId = data["turf_id"];
    final slot = data["slot"] ?? "N/A";
    final slotDate = data["slot_date"];
    final initialTurfName = data["turf_name"] ?? "Loading...";
    final amountPaid = data['amount_paid'];
    final status = data["status"] ?? "confirmed";

    // Parse date for the date badge
    String monthStr = '--';
    String dayStr = '--';
    if (slotDate != null) {
      try {
        DateTime parsed = DateFormat("dd/MM/yyyy").parse(slotDate);
        monthStr = DateFormat("MMM").format(parsed).toUpperCase();
        dayStr = DateFormat("d").format(parsed);
      } catch (_) {}
    }

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => BookingDetailsScreen(
              bookingData: data,
              bookingId: bookingId,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _kBorder),
        ),
        child: FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('turfs')
              .doc(turfId)
              .get(),
          builder: (context, snapshot) {
            String displayTurfName = initialTurfName;

            if (snapshot.hasData && snapshot.data!.exists) {
              final turfData =
                  snapshot.data!.data() as Map<String, dynamic>;
              if (turfData['turf_name'] != null) {
                displayTurfName = turfData['turf_name'];
              }
            }

            return Row(
              children: [
                // Date Badge
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _kBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        monthStr,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _kTextMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dayStr,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _kTextPrimary,
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Sport chip + status
                      Row(
                        children: [
                          _buildSportChip(),
                          const SizedBox(width: 8),
                          _buildStatusChip(status, category),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        displayTurfName,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _kTextPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.schedule,
                              size: 13, color: _kTextMuted),
                          const SizedBox(width: 4),
                          Text(
                            slot,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              color: _kTextSecondary,
                            ),
                          ),
                          if (amountPaid != null) ...[
                            const SizedBox(width: 12),
                            Text(
                              '₹$amountPaid',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _kAccent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Chevron
                const Icon(Icons.chevron_right_rounded,
                    color: _kTextMuted, size: 22),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSportChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _kBorder),
      ),
      child: const Text(
        'SPORTS',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: _kTextMuted,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status, String category) {
    Color color;
    String label;

    switch (category) {
      case 'Cancelled':
        color = Colors.redAccent;
        label = 'Cancelled';
        break;
      case 'Ongoing':
        color = _kLiveOrange;
        label = 'Live';
        break;
      case 'Completed':
        color = _kTextMuted;
        label = 'Completed';
        break;
      default:
        color = _kAccent;
        label = 'Upcoming';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
// PLAY AGAIN MINI CARD
// ─────────────────────────────────────────────────────────
class _PlayAgainCard extends StatelessWidget {
  final Map<String, dynamic> booking;

  const _PlayAgainCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final turfId = booking['turf_id'];
    final turfName = booking['turf_name'] ?? 'Unknown';
    final slotDate = booking['slot_date'] ?? '';

    String lastPlayed = 'Recently';
    if (slotDate.isNotEmpty) {
      try {
        final parsed = DateFormat("dd/MM/yyyy").parse(slotDate);
        lastPlayed = DateFormat("MMM d").format(parsed);
      } catch (_) {}
    }

    return FutureBuilder<DocumentSnapshot>(
      future:
          FirebaseFirestore.instance.collection('turfs').doc(turfId).get(),
      builder: (context, snapshot) {
        String displayImage = '';
        String displayName = turfName;

        if (snapshot.hasData && snapshot.data!.exists) {
          final turfData = snapshot.data!.data() as Map<String, dynamic>;
          if (turfData['turf_name'] != null) displayName = turfData['turf_name'];
          if (turfData['images'] != null &&
              (turfData['images'] as List).isNotEmpty) {
            displayImage = turfData['images'][0];
          }
        }

        return Container(
          width: 200,
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Image
              SizedBox(
                height: 80,
                width: double.infinity,
                child: displayImage.isNotEmpty
                    ? Image.network(
                        displayImage,
                        fit: BoxFit.cover,
                        color: Colors.black.withOpacity(0.3),
                        colorBlendMode: BlendMode.darken,
                        errorBuilder: (_, __, ___) =>
                            Container(color: const Color(0xFF0E0E0E)),
                      )
                    : Container(color: const Color(0xFF0E0E0E)),
              ),

              // Details
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _kTextPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Last played: $lastPlayed',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: _kTextMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Rebook button
                    SizedBox(
                      width: double.infinity,
                      child: GestureDetector(
                        onTap: () => HapticFeedback.lightImpact(),
                        child: Container(
                          alignment: Alignment.center,
                          padding:
                              const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            border: Border.all(color: _kBorder),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'REBOOK',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _kAccent,
                              letterSpacing: 0.5,
                            ),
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
      },
    );
  }
}