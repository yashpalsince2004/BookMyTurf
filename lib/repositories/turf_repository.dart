import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ─────────────────────────────────────────────────────────
/// Turf Repository
/// Fetches turf lists from Firestore with local caching
/// for recently viewed turfs.
/// ─────────────────────────────────────────────────────────

class TurfRepository {
  final FirebaseFirestore _firestore;
  static const String _recentCacheKey = 'recently_viewed_turfs';

  TurfRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Stream of turfs filtered by city.
  Stream<QuerySnapshot> turfsStreamByCity(String city) {
    return _firestore
        .collection('turfs')
        .where('city', isEqualTo: city)
        .snapshots();
  }

  /// Get a single turf document by ID.
  Future<DocumentSnapshot> getTurfById(String turfId) {
    return _firestore.collection('turfs').doc(turfId).get();
  }

  /// Cache a turf ID as recently viewed (for "Play Again" / suggestions).
  Future<void> markAsViewed(String turfId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getStringList(_recentCacheKey) ?? [];
      existing.remove(turfId); // deduplicate
      existing.insert(0, turfId);
      // Keep only the last 20
      if (existing.length > 20) existing.removeRange(20, existing.length);
      await prefs.setStringList(_recentCacheKey, existing);
    } catch (e) {
      debugPrint('🏟️ TurfRepository.markAsViewed: $e');
    }
  }

  /// Get recently viewed turf IDs.
  Future<List<String>> getRecentlyViewed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_recentCacheKey) ?? [];
    } catch (e) {
      return [];
    }
  }
}

// ── Riverpod Providers ───────────────────────────────────

final turfRepositoryProvider = Provider<TurfRepository>((ref) {
  return TurfRepository();
});

/// Provider family that gives a stream of turfs for a given city.
final turfsByCityProvider =
    StreamProvider.family<QuerySnapshot, String>((ref, city) {
  return ref.watch(turfRepositoryProvider).turfsStreamByCity(city);
});
