import 'dart:async';
import 'dart:ui';

/// Manages navigation camera auto-follow state without fighting user pan gestures.
///
/// Behavior (D-22):
/// - Auto-follow is enabled by default on guidance start / destination change.
/// - Manual user pan pauses auto-follow immediately and starts an inactivity timer.
/// - After [autoRestoreDelay] (default 5s) with no further manual pan, auto-follow resumes
///   by calling [onRestoreFollow].
/// - Explicit recenter cancels any pending timer and restores follow immediately.
class CameraFollowCoordinator {
  final Duration autoRestoreDelay;
  final VoidCallback onRestoreFollow;

  Timer? _restoreTimer;
  bool _isFollowing = true;
  bool _isPausedByUser = false;
  bool _isDisposed = false;

  CameraFollowCoordinator({
    this.autoRestoreDelay = const Duration(seconds: 5),
    required this.onRestoreFollow,
  });

  bool get isFollowing => _isFollowing;
  bool get isPausedByUser => _isPausedByUser;
  bool get hasPendingRestoreTimer => _restoreTimer?.isActive ?? false;

  /// Called when the user starts panning/dragging the map manually (`gesture == true`),
  /// or when the SDK notifies that follow mode stopped externally.
  void onUserPanStarted() {
    if (_isDisposed) return;
    _isFollowing = false;
    _isPausedByUser = true;
    _scheduleRestoreTimer();
  }

  /// Called when the camera settles after a gesture (`onCameraIdle`), refreshing the
  /// countdown so the 5-second delay is measured after the user finishes dragging.
  void onUserPanEnded() {
    if (_isDisposed || !_isPausedByUser) return;
    _scheduleRestoreTimer();
  }

  /// Called when the SDK confirms it resumed following location.
  void onFollowingStarted() {
    if (_isDisposed) return;
    _restoreTimer?.cancel();
    _restoreTimer = null;
    _isFollowing = true;
    _isPausedByUser = false;
  }

  /// Immediately restores camera follow (e.g., guidance start, destination switch,
  /// or manual recenter button press).
  void recenterNow() {
    if (_isDisposed) return;
    _restoreTimer?.cancel();
    _restoreTimer = null;
    _isFollowing = true;
    _isPausedByUser = false;
    onRestoreFollow();
  }

  void _scheduleRestoreTimer() {
    _restoreTimer?.cancel();
    _restoreTimer = Timer(autoRestoreDelay, () {
      if (_isDisposed) return;
      _restoreTimer = null;
      _isFollowing = true;
      _isPausedByUser = false;
      onRestoreFollow();
    });
  }

  void dispose() {
    _isDisposed = true;
    _restoreTimer?.cancel();
    _restoreTimer = null;
  }
}
