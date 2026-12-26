import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// ─────────────────────────────────────────────────────────
/// Global Error Handler
/// Sets up FlutterError.onError and PlatformDispatcher
/// error handlers. Shows non-obtrusive snackbar notifications.
/// ─────────────────────────────────────────────────────────

final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class ErrorHandler {
  static void init() {
    // Flutter framework errors (layout, rendering, etc.)
    FlutterError.onError = (FlutterErrorDetails details) {
      debugPrint('🔴 [FlutterError] ${details.exceptionAsString()}');
      FlutterError.presentError(details);
      _showErrorSnackbar(details.exceptionAsString());
    };

    // Dart platform / async errors not caught by framework
    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('🔴 [PlatformError] $error');
      _showErrorSnackbar(error.toString());
      return true; // prevent crash
    };
  }

  static void _showErrorSnackbar(String message) {
    // Truncate very long messages
    final display = message.length > 120
        ? '${message.substring(0, 120)}…'
        : message;

    try {
      rootScaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: Colors.white, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  display,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFFF4D00),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          duration: const Duration(seconds: 4),
          dismissDirection: DismissDirection.horizontal,
        ),
      );
    } catch (_) {
      // Scaffold messenger not yet available; ignore silently
    }
  }
}

/// Convenience wrapper to run async operations with error handling
/// and optional loading-state management.
Future<T?> guardedAsync<T>(
  Future<T> Function() action, {
  String? fallbackMessage,
}) async {
  try {
    return await action();
  } catch (e, st) {
    debugPrint('🔴 [GuardedAsync] $e\n$st');
    ErrorHandler._showErrorSnackbar(
        fallbackMessage ?? 'Something went wrong. Please try again.');
    return null;
  }
}
