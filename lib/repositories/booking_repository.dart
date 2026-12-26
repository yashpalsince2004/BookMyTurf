import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ─────────────────────────────────────────────────────────
/// Booking Repository
/// Reads/writes bookings to Firestore with:
///  • Offline caching via SharedPreferences
///  • Optimistic UI updates for ratings/opponent/status
/// ─────────────────────────────────────────────────────────

class BookingRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  static const String _cacheKey = 'cached_bookings';

  BookingRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  // ── LIVE STREAM ──────────────────────────────────────────
  Stream<QuerySnapshot> bookingsStream() {
    if (_uid == null) return const Stream.empty();
    return _firestore
        .collection('bookings')
        .where('user_id', isEqualTo: _uid)
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // ── OFFLINE CACHE ────────────────────────────────────────

  /// Persist a list of booking maps to SharedPreferences.
  Future<void> cacheBookings(List<Map<String, dynamic>> bookings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Convert Timestamps to ISO strings for JSON serialization
      final serializable = bookings.map((b) {
        final copy = Map<String, dynamic>.from(b);
        copy.forEach((key, value) {
          if (value is Timestamp) {
            copy[key] = value.toDate().toIso8601String();
          }
        });
        return jsonEncode(copy);
      }).toList();
      await prefs.setStringList(_cacheKey, serializable);
    } catch (e) {
      debugPrint('📦 BookingRepository.cacheBookings: $e');
    }
  }

  /// Load cached bookings (used when offline).
  Future<List<Map<String, dynamic>>> loadCachedBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_cacheKey) ?? [];
      return raw.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
    } catch (e) {
      debugPrint('📦 BookingRepository.loadCached: $e');
      return [];
    }
  }

  // ── OPTIMISTIC WRITES ────────────────────────────────────

  /// Update a field on a booking document optimistically.
  /// Returns the old value so the caller can revert on failure.
  Future<dynamic> optimisticUpdate(
    String bookingId,
    String field,
    dynamic newValue,
  ) async {
    final ref = _firestore.collection('bookings').doc(bookingId);
    final snap = await ref.get();
    final oldValue = snap.data()?[field];

    try {
      await ref.update({field: newValue});
    } catch (e) {
      debugPrint('📦 Optimistic update failed for $field: $e');
      // Caller should revert local state
      rethrow;
    }
    return oldValue;
  }

  /// Cancel a booking (status → 'cancelled').
  Future<void> cancelBooking(String bookingId) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': 'cancelled',
    });
  }
}

// ── Riverpod Providers ───────────────────────────────────

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository();
});

/// Live bookings stream provider.
final bookingsStreamProvider = StreamProvider<QuerySnapshot>((ref) {
  return ref.watch(bookingRepositoryProvider).bookingsStream();
});

/// Cached bookings provider (async future).
final cachedBookingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(bookingRepositoryProvider).loadCachedBookings();
});
