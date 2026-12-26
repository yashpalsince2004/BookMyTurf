import 'package:flutter/material.dart';
import 'package:shimmer_animation/shimmer_animation.dart';

/// ─────────────────────────────────────────────────────────
/// Premium Skeleton Shimmer Widgets
/// Provides reusable shimmer placeholders for every card type
/// used throughout the app (turf cards, booking cards, etc.)
/// ─────────────────────────────────────────────────────────

const Color _kShimmerBase = Color(0xFF1E1E1E);
const Color _kShimmerHighlight = Color(0xFF2A2A2A);

// ── Generic rectangular bone ─────────────────────────────
class SkeletonBone extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const SkeletonBone({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      duration: const Duration(milliseconds: 1500),
      color: _kShimmerHighlight,
      colorOpacity: 0.3,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: _kShimmerBase,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

// ── Turf Card Skeleton ───────────────────────────────────
class TurfCardSkeleton extends StatelessWidget {
  const TurfCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 20, right: 20),
      child: Container(
        decoration: BoxDecoration(
          color: _kShimmerBase,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF2A2A2A)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image placeholder
            const SkeletonBone(height: 160, borderRadius: 0),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SkeletonBone(width: 180, height: 18),
                  const SizedBox(height: 10),
                  const SkeletonBone(width: 120, height: 14),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      SkeletonBone(width: 80, height: 14),
                      SkeletonBone(width: 60, height: 24, borderRadius: 12),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Booking Card Skeleton ────────────────────────────────
class BookingCardSkeleton extends StatelessWidget {
  const BookingCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _kShimmerBase,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2A2A)),
        ),
        child: Row(
          children: [
            // Thumbnail
            const SkeletonBone(width: 60, height: 60, borderRadius: 12),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SkeletonBone(width: 140, height: 16),
                  const SizedBox(height: 8),
                  const SkeletonBone(width: 100, height: 12),
                  const SizedBox(height: 8),
                  Row(
                    children: const [
                      SkeletonBone(width: 60, height: 12),
                      SizedBox(width: 8),
                      SkeletonBone(width: 80, height: 12),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Slot Grid Skeleton ───────────────────────────────────
class SlotGridSkeleton extends StatelessWidget {
  final int count;
  const SlotGridSkeleton({super.key, this.count = 12});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.5,
      ),
      itemCount: count,
      itemBuilder: (_, __) => const SkeletonBone(height: 44, borderRadius: 12),
    );
  }
}

// ── Stats Row Skeleton ───────────────────────────────────
class StatsRowSkeleton extends StatelessWidget {
  const StatsRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: List.generate(
            4,
            (i) => Padding(
              padding: EdgeInsets.only(right: i < 3 ? 12 : 0),
              child: const SkeletonBone(width: 130, height: 80, borderRadius: 12),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Category Chips Skeleton ──────────────────────────────
class CategoryChipsSkeleton extends StatelessWidget {
  const CategoryChipsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, __) => const SkeletonBone(width: 90, height: 40, borderRadius: 9999),
      ),
    );
  }
}

// ── Full-Page Shimmer List ───────────────────────────────
class FullPageShimmer extends StatelessWidget {
  final int cardCount;
  final Widget Function(BuildContext, int) cardBuilder;

  const FullPageShimmer({
    super.key,
    this.cardCount = 5,
    this.cardBuilder = _defaultCardBuilder,
  });

  static Widget _defaultCardBuilder(BuildContext context, int index) {
    return const BookingCardSkeleton();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cardCount,
      itemBuilder: cardBuilder,
    );
  }
}
