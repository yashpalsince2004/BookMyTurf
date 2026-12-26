import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ─────────────────────────────────────────────────────────
/// Auth Repository
/// Clean interface over Firebase Auth + user document.
/// Exposed as Riverpod providers.
/// ─────────────────────────────────────────────────────────

class AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  // Current user (nullable)
  User? get currentUser => _auth.currentUser;

  // Auth state stream
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  // Ensure user document exists in Firestore
  Future<void> ensureUserDocument() async {
    final user = currentUser;
    if (user == null) return;

    try {
      final ref = _firestore.collection('users').doc(user.uid);
      final doc = await ref.get();

      if (!doc.exists) {
        await ref.set({
          'uid': user.uid,
          'email': user.email ?? 'No Email',
          'phone': user.phoneNumber ?? 'No Phone',
          'name': user.displayName ?? 'New Player',
          'createdAt': FieldValue.serverTimestamp(),
          'favTurf': [],
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('🔥 AuthRepository.ensureUserDocument: $e');
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Favorites stream for the current user
  Stream<List<String>> favoritesStream() {
    final user = currentUser;
    if (user == null) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return <String>[];
      final data = snap.data();
      if (data == null || !data.containsKey('favTurf')) return <String>[];
      return List<String>.from(data['favTurf']);
    });
  }

  // Toggle favorite
  Future<void> toggleFavorite(String turfId) async {
    final user = currentUser;
    if (user == null) return;

    final ref = _firestore.collection('users').doc(user.uid);
    final snap = await ref.get();
    final favs = snap.exists
        ? List<String>.from((snap.data()?['favTurf'] ?? []))
        : <String>[];

    if (favs.contains(turfId)) {
      await ref.update({
        'favTurf': FieldValue.arrayRemove([turfId]),
      });
    } else {
      await ref.set({
        'favTurf': FieldValue.arrayUnion([turfId]),
      }, SetOptions(merge: true));
    }
  }
}

// ── Riverpod Providers ───────────────────────────────────

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final favoritesProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(authRepositoryProvider).favoritesStream();
});
