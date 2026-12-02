import '../model/trip.dart';
import '../model/trip_details.dart';
import '../model/trip_lifecycle.dart';

/// Resolved active destination / current stop for navigation and arrival confirmation.
class ResolvedTargetStop {
  final int? detailId;
  final int? sequence;
  final int? stopId;
  final int? detailIndex;
  final double? lat;
  final double? lng;
  final String name;
  final String? plannedTimestamp;
  final String tripPhase;
  final bool isLastStop;

  const ResolvedTargetStop({
    this.detailId,
    this.sequence,
    required this.stopId,
    required this.detailIndex,
    required this.lat,
    required this.lng,
    required this.name,
    required this.plannedTimestamp,
    required this.tripPhase,
    required this.isLastStop,
  });

  bool get hasValidCoordinates => lat != null && lng != null;

  /// Canonical target identity so navigation only updates when the target stop actually changes.
  String get targetIdentityKey {
    if (detailId != null) {
      return 'detail:$detailId';
    }
    if (stopId != null) {
      return 'stop:$stopId';
    }
    if (detailIndex != null) {
      return 'idx:$detailIndex';
    }
    return 'coords:${lat?.toStringAsFixed(6)}:${lng?.toStringAsFixed(6)}';
  }
}

/// Pure, monotonic stop-resolution helper.
///
/// Server state (`TripLifecycle` and `Trip.plannedTripDetail`) remains authoritative.
/// Never falls back to `stops.first` or completed/departed/skipped stops when no valid target exists.
class StopProgressionHelper {
  StopProgressionHelper._();

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is num) return value.toDouble();
    final trimmed = value.toString().trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  /// Returns trip details sorted by canonical `sequence` when present,
  /// falling back to received order only when `sequence` is absent.
  static List<TripDetails> canonicalDetails(Trip trip) {
    final raw = trip.plannedTripDetail;
    if (raw == null || raw.isEmpty) return const [];
    final typed = raw.whereType<TripDetails>().toList(growable: false);
    if (typed.length <= 1) return typed;

    final hasSequence = typed.any((d) => d.sequence != null);
    if (!hasSequence) return typed;

    final indexed = <MapEntry<int, TripDetails>>[];
    for (int i = 0; i < typed.length; i++) {
      indexed.add(MapEntry(i, typed[i]));
    }
    indexed.sort((a, b) {
      final seqA = a.value.sequence ?? (1 << 30);
      final seqB = b.value.sequence ?? (1 << 30);
      final cmp = seqA.compareTo(seqB);
      if (cmp != 0) return cmp;
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList(growable: false);
  }

  static int? _findDetailIndexById(List<TripDetails> details, int? detailId) {
    if (detailId == null || details.isEmpty) return null;
    for (int i = 0; i < details.length; i++) {
      if (details[i].id == detailId) {
        return i;
      }
    }
    return null;
  }

  static int? _findDetailIndexForStopMap(
    List<TripDetails> details,
    Map<String, dynamic>? stopMap, {
    Set<int> completedDetailIds = const {},
    Set<int> completedStopIds = const {},
    int minIndex = 0,
  }) {
    if (stopMap == null || details.isEmpty) return null;
    final detailIdFromMap = _parseInt(stopMap['planned_trip_detail_id'] ?? stopMap['detail_id']);
    if (detailIdFromMap != null) {
      final byId = _findDetailIndexById(details, detailIdFromMap);
      if (byId != null) return byId;
    }

    final stopId = _parseInt(stopMap['id']);
    final stopName = stopMap['name']?.toString();
    final startIdx = minIndex < 0 ? 0 : minIndex;

    // Prefer a matching non-completed detail first (supports loop routes where the same stop appears twice).
    if (stopId != null) {
      for (int i = startIdx; i < details.length; i++) {
        final detail = details[i];
        final detailStopId = detail.stopId ?? detail.stop?.id;
        if (detailStopId == stopId &&
            !detail.isCompleted &&
            (detail.id == null || !completedDetailIds.contains(detail.id)) &&
            !completedStopIds.contains(stopId)) {
          return i;
        }
      }
      for (int i = startIdx; i < details.length; i++) {
        final detail = details[i];
        final detailStopId = detail.stopId ?? detail.stop?.id;
        if (detailStopId == stopId) {
          return i;
        }
      }
    }
    if (stopName != null && stopName.isNotEmpty) {
      for (int i = startIdx; i < details.length; i++) {
        if (details[i].stop?.name == stopName && !details[i].isCompleted) {
          return i;
        }
      }
      for (int i = startIdx; i < details.length; i++) {
        if (details[i].stop?.name == stopName) {
          return i;
        }
      }
    }
    return null;
  }

  static String effectivePhase(Trip trip, {TripLifecycle? lifecycleOverride}) {
    final lifecycle = lifecycleOverride ?? trip.lifecycle;
    if (trip.endedAt != null || (trip.cancelled ?? false)) {
      return 'completed';
    }
    if (lifecycle != null && lifecycle.tripPhase.isNotEmpty) {
      return lifecycle.tripPhase;
    }
    final details = canonicalDetails(trip);
    if (details.isNotEmpty && details.every((d) => d.isResolved)) {
      if (details.last.isSkipped && !details.last.isArrived) {
        return 'final_stop_skipped_requires_operations_review';
      }
      return 'completed';
    }
    if (trip.movementStartedAt != null || trip.startedAt != null) {
      final hasResolved = details.any((d) => d.isResolved);
      return hasResolved ? 'moving_between_stops' : 'moving_to_first_stop';
    }
    return 'not_started';
  }

  /// Numeric monotonic progress score: `detailIndex * 3 + subPhaseWeight`.
  /// Completed/cancelled trips return `1000000`.
  /// Final-stop skipped (awaiting Operations review) returns `999999`.
  static int computeProgressRank(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
  }) {
    final phase = effectivePhase(trip, lifecycleOverride: lifecycleOverride);
    if (phase == 'completed') {
      return 1000000;
    }
    if (phase == 'final_stop_skipped_requires_operations_review') {
      return 999999;
    }

    final lifecycle = lifecycleOverride ?? trip.lifecycle;
    final details = canonicalDetails(trip);

    int detailIdx = 0;
    final byCurrentDetailId = _findDetailIndexById(details, lifecycle?.currentDetailId);
    if (byCurrentDetailId != null) {
      detailIdx = byCurrentDetailId;
    } else if (lifecycle?.currentStop != null) {
      final matched = _findDetailIndexForStopMap(details, lifecycle!.currentStop);
      if (matched != null) {
        detailIdx = matched;
      } else if (details.isNotEmpty) {
        final firstUncompleted = details.indexWhere((d) => !d.isCompleted && !d.isArrived);
        detailIdx = firstUncompleted != -1 ? firstUncompleted : details.length - 1;
      }
    } else if (details.isNotEmpty) {
      if (phase == 'at_stop_waiting' || phase == 'arrived_at_final_stop') {
        final lastArrived = details.lastIndexWhere((d) => d.isArrived && !d.isCompleted);
        detailIdx = lastArrived != -1 ? lastArrived : 0;
      } else {
        final firstUnresolved = details.indexWhere((d) => !d.isResolved);
        detailIdx = firstUnresolved != -1 ? firstUnresolved : details.length - 1;
      }
    }

    int subWeight;
    switch (phase) {
      case 'not_started':
      case 'late_start_pending':
        subWeight = 0;
        break;
      case 'moving_to_first_stop':
      case 'moving_between_stops':
        subWeight = 1;
        break;
      case 'at_stop_waiting':
      case 'arrived_at_final_stop':
        subWeight = 2;
        break;
      default:
        subWeight = 1;
    }

    return detailIdx * 3 + subWeight;
  }

  /// Returns detail IDs that are definitively completed (departed, approved-skipped,
  /// or already arrived while no longer the active waiting stop).
  /// Strictly ID-based — never marks lower indices blindly.
  static Set<int> extractCompletedDetailIds(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
  }) {
    final completed = <int>{};
    final details = canonicalDetails(trip);
    if (details.isEmpty) return completed;

    final phase = effectivePhase(trip, lifecycleOverride: lifecycleOverride);
    final lifecycle = lifecycleOverride ?? trip.lifecycle;

    if (phase == 'completed' ||
        phase == 'final_stop_skipped_requires_operations_review') {
      for (final d in details) {
        if (d.id != null) completed.add(d.id!);
      }
      return completed;
    }

    final isWaitingPhase = phase == 'at_stop_waiting' || phase == 'arrived_at_final_stop';
    final currentDetailId = lifecycle?.currentDetailId;
    final currentStopId = _parseInt(lifecycle?.currentStop?['id']);

    for (final d in details) {
      final dId = d.id;
      if (dId == null) continue;

      if (d.isDeparted || d.isSkipped) {
        completed.add(dId);
        continue;
      }

      if (d.isArrived) {
        if (!isWaitingPhase) {
          // Moving / not waiting -> an already-arrived stop is behind us (legacy compatibility).
          if (currentDetailId == null || dId != currentDetailId) {
            completed.add(dId);
          }
        } else {
          // Waiting at a different stop -> this earlier arrived stop is completed.
          final dStopId = d.stopId ?? d.stop?.id;
          if (currentDetailId != null && dId != currentDetailId) {
            completed.add(dId);
          } else if (currentDetailId == null && currentStopId != null && dStopId != currentStopId) {
            completed.add(dId);
          }
        }
      }
    }

    return completed;
  }

  /// Returns stop IDs that are definitively completed, derived strictly by ID/status
  /// (never by blindly marking all lower indices).
  static Set<int> extractCompletedStopIds(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
  }) {
    final completed = <int>{};
    final details = canonicalDetails(trip);
    if (details.isEmpty) return completed;

    final completedDetails = extractCompletedDetailIds(
      trip,
      lifecycleOverride: lifecycleOverride,
    );

    final phase = effectivePhase(trip, lifecycleOverride: lifecycleOverride);
    final lifecycle = lifecycleOverride ?? trip.lifecycle;
    final isWaitingPhase = phase == 'at_stop_waiting' || phase == 'arrived_at_final_stop';
    final currentStopId = _parseInt(lifecycle?.currentStop?['id']);

    for (final d in details) {
      final stopId = d.stopId ?? d.stop?.id;
      if (stopId == null) continue;

      if (d.id != null && completedDetails.contains(d.id)) {
        // Only add stopId to completedStopIds if there is no OTHER uncompleted visit to the same stopId.
        final hasOtherUncompletedVisit = details.any(
          (other) =>
              other.id != d.id &&
              (other.stopId ?? other.stop?.id) == stopId &&
              !other.isCompleted &&
              (other.id == null || !completedDetails.contains(other.id)),
        );
        if (!hasOtherUncompletedVisit) {
          completed.add(stopId);
        }
      } else if (d.id == null) {
        if (d.isDeparted || d.isSkipped) {
          completed.add(stopId);
        } else if (d.isArrived && (!isWaitingPhase || (currentStopId != null && stopId != currentStopId))) {
          completed.add(stopId);
        }
      }
    }

    return completed;
  }

  static ResolvedTargetStop? _buildFromDetail(
    TripDetails d, {
    required int index,
    required int totalDetails,
    required String phase,
    Map<String, dynamic>? stopMapFallback,
  }) {
    final lat = _parseDouble(d.stop?.lat) ?? _parseDouble(stopMapFallback?['lat']);
    final lng = _parseDouble(d.stop?.lng) ?? _parseDouble(stopMapFallback?['lng']);
    if (lat == null || lng == null) {
      return null;
    }
    final name = (d.stop?.name?.trim().isNotEmpty ?? false)
        ? d.stop!.name!
        : (stopMapFallback?['name']?.toString() ?? 'المحطة القادمة');
    final plannedTs = d.plannedTimeStamp ?? stopMapFallback?['planned_timestamp']?.toString();

    return ResolvedTargetStop(
      detailId: d.id,
      sequence: d.sequence,
      stopId: d.stopId ?? d.stop?.id ?? _parseInt(stopMapFallback?['id']),
      detailIndex: index,
      lat: lat,
      lng: lng,
      name: name.isNotEmpty ? name : 'المحطة القادمة',
      plannedTimestamp: plannedTs,
      tripPhase: phase,
      isLastStop: index == totalDetails - 1,
    );
  }

  /// Resolves the current authoritative target stop, preferring `current_detail_id`,
  /// sorting details by `sequence`, and strictly rejecting departed or approved-skipped details.
  ///
  /// Returns `null` when the trip is completed/ended/cancelled, when the final stop
  /// was skipped awaiting Operations review, or when no uncompleted stop with
  /// valid coordinates exists. Never falls back to `stops.first` or `stops.last`.
  static ResolvedTargetStop? resolveAuthoritativeTargetStop(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
    Set<int> completedStopIds = const {},
    Set<int> completedDetailIds = const {},
    int minAllowedDetailIndex = 0,
  }) {
    final phase = effectivePhase(trip, lifecycleOverride: lifecycleOverride);
    if (phase == 'completed' ||
        phase == 'final_stop_skipped_requires_operations_review') {
      return null;
    }

    final lifecycle = lifecycleOverride ?? trip.lifecycle;
    final details = canonicalDetails(trip);
    final isWaitingPhase = phase == 'at_stop_waiting' || phase == 'arrived_at_final_stop';

    bool isDetailCompleted(TripDetails d) {
      if (d.isDeparted || d.isSkipped) return true;
      if (d.id != null && completedDetailIds.contains(d.id)) return true;
      final dStopId = d.stopId ?? d.stop?.id;
      if (d.id == null && dStopId != null && completedStopIds.contains(dStopId)) {
        return true;
      }
      if (completedDetailIds.isEmpty && dStopId != null && completedStopIds.contains(dStopId)) {
        return true;
      }
      return false;
    }

    // 1. Primary authoritative target (DP-1): lifecycle.currentDetailId
    if (lifecycle?.currentDetailId != null && details.isNotEmpty) {
      final idx = _findDetailIndexById(details, lifecycle!.currentDetailId);
      if (idx != null) {
        final d = details[idx];
        final isStillTarget = !isDetailCompleted(d) && (isWaitingPhase || !d.isArrived);
        if (isStillTarget) {
          final built = _buildFromDetail(
            d,
            index: idx,
            totalDetails: details.length,
            phase: phase,
            stopMapFallback: lifecycle.currentStop,
          );
          if (built != null) return built;
        }
      }
    }

    // 2. Next-preferred: lifecycle.currentStop
    ResolvedTargetStop? tryBuildFromStopMap(Map<String, dynamic>? stopMap) {
      if (stopMap == null) return null;
      final stopId = _parseInt(stopMap['id']);
      final matchedIdx = _findDetailIndexForStopMap(
        details,
        stopMap,
        completedDetailIds: completedDetailIds,
        completedStopIds: completedStopIds,
      );

      if (matchedIdx != null) {
        final d = details[matchedIdx];
        if (isDetailCompleted(d)) return null;
        if (!isWaitingPhase && d.isArrived) return null;
        return _buildFromDetail(
          d,
          index: matchedIdx,
          totalDetails: details.length,
          phase: phase,
          stopMapFallback: stopMap,
        );
      }

      if (stopId != null && completedStopIds.contains(stopId)) {
        return null;
      }
      final lat = _parseDouble(stopMap['lat']);
      final lng = _parseDouble(stopMap['lng']);
      if (lat == null || lng == null) return null;

      final name = stopMap['name']?.toString() ?? 'المحطة القادمة';
      return ResolvedTargetStop(
        detailId: _parseInt(stopMap['planned_trip_detail_id'] ?? stopMap['detail_id']),
        stopId: stopId,
        detailIndex: null,
        lat: lat,
        lng: lng,
        name: name.isNotEmpty ? name : 'المحطة القادمة',
        plannedTimestamp: stopMap['planned_timestamp']?.toString(),
        tripPhase: phase,
        isLastStop: false,
      );
    }

    final fromCurrent = tryBuildFromStopMap(lifecycle?.currentStop);
    if (fromCurrent != null) {
      return fromCurrent;
    }

    // 3. If waiting phase and currentDetailId/currentStop didn't resolve, pick arrived-not-departed detail
    if (isWaitingPhase && details.isNotEmpty) {
      for (int i = details.length - 1; i >= 0; i--) {
        final d = details[i];
        if (isDetailCompleted(d)) continue;
        if (d.isArrived) {
          final built = _buildFromDetail(
            d,
            index: i,
            totalDetails: details.length,
            phase: phase,
          );
          if (built != null) return built;
          break;
        }
      }
    }

    // 4. Scan canonical details forward for the first uncompleted, unarrived stop
    if (details.isNotEmpty) {
      for (int i = 0; i < details.length; i++) {
        final d = details[i];
        if (isDetailCompleted(d)) continue;
        if (!isWaitingPhase && d.isArrived) continue;
        final built = _buildFromDetail(
          d,
          index: i,
          totalDetails: details.length,
          phase: phase,
        );
        if (built != null) return built;
      }
    }

    // 5. Try lifecycle.nextDetailId / lifecycle.nextStop if still uncompleted
    if (lifecycle?.nextDetailId != null && details.isNotEmpty) {
      final idx = _findDetailIndexById(details, lifecycle!.nextDetailId);
      if (idx != null && !isDetailCompleted(details[idx])) {
        final built = _buildFromDetail(
          details[idx],
          index: idx,
          totalDetails: details.length,
          phase: phase,
          stopMapFallback: lifecycle.nextStop,
        );
        if (built != null) return built;
      }
    }

    final fromNext = tryBuildFromStopMap(lifecycle?.nextStop);
    if (fromNext != null) {
      return fromNext;
    }

    // Never fall back to stops.first or stops.last.
    return null;
  }

  /// Resolves display index monotonically using server state + completed IDs.
  static int resolveMonotonicStopIndex(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
    Set<int> completedStopIds = const {},
    Set<int> completedDetailIds = const {},
    int previousIndex = 0,
  }) {
    final details = canonicalDetails(trip);
    if (details.isEmpty) return previousIndex;

    final resolved = resolveAuthoritativeTargetStop(
      trip,
      lifecycleOverride: lifecycleOverride,
      completedStopIds: completedStopIds,
      completedDetailIds: completedDetailIds,
      minAllowedDetailIndex: previousIndex,
    );

    if (resolved?.detailIndex != null) {
      return resolved!.detailIndex! >= previousIndex ? resolved.detailIndex! : previousIndex;
    }

    final phase = effectivePhase(trip, lifecycleOverride: lifecycleOverride);
    if (phase == 'completed' ||
        phase == 'final_stop_skipped_requires_operations_review') {
      final lastIdx = details.length - 1;
      return lastIdx >= previousIndex ? lastIdx : previousIndex;
    }

    return previousIndex;
  }
}

/// Stateful per-trip monotonic tracker that rejects out-of-order/stale snapshots
/// and prevents navigation from ever regressing to departed or approved-skipped stops.
/// Uses strictly ID-based completion (never marks lower indices blindly).
class StopProgressionTracker {
  final Set<int> completedDetailIds = <int>{};
  final Set<int> departedDetailIds = <int>{};
  final Set<int> completedStopIds = <int>{};
  int highestDetailIndex = 0;
  int highestRank = -1;
  int highestSequence = 0;

  /// Explicitly marks a detail as departed after a confirmed `POST depart-stop`
  /// so any subsequent stale `at_stop_waiting` snapshot for it is immediately rejected.
  void recordDepartedDetail(int detailId, {int? stopId}) {
    departedDetailIds.add(detailId);
    completedDetailIds.add(detailId);
    if (stopId != null) {
      completedStopIds.add(stopId);
    }
  }

  /// Checks whether an incoming trip snapshot is fresh enough to accept.
  ///
  /// Rejects responses whose async `requestSequence` is older than already applied state,
  /// whose active/waiting detail is already departed/completed,
  /// OR whose monotonic lifecycle progress (`computeProgressRank`) moved backwards.
  bool shouldAcceptUpdate({
    required Trip trip,
    TripLifecycle? lifecycleOverride,
    int? requestSequence,
  }) {
    if (requestSequence != null && requestSequence < highestSequence) {
      return false;
    }

    final lifecycle = lifecycleOverride ?? trip.lifecycle;
    final phase = StopProgressionHelper.effectivePhase(
      trip,
      lifecycleOverride: lifecycleOverride,
    );

    // Reject stale "at_stop_waiting at A" (or moving to A) after A was confirmed departed.
    if (departedDetailIds.isNotEmpty || completedDetailIds.isNotEmpty) {
      final int? claimedDetailId = lifecycle?.currentDetailId ??
          _resolveClaimedDetailId(trip, lifecycleOverride: lifecycleOverride);
      if (claimedDetailId != null) {
        if (departedDetailIds.contains(claimedDetailId)) {
          return false;
        }
        if ((phase == 'at_stop_waiting' || phase == 'arrived_at_final_stop') &&
            completedDetailIds.contains(claimedDetailId)) {
          return false;
        }
      }
    }

    final candidateRank = StopProgressionHelper.computeProgressRank(
      trip,
      lifecycleOverride: lifecycleOverride,
    );
    if (candidateRank < highestRank) {
      return false;
    }
    return true;
  }

  int? _resolveClaimedDetailId(Trip trip, {TripLifecycle? lifecycleOverride}) {
    final lifecycle = lifecycleOverride ?? trip.lifecycle;
    if (lifecycle?.currentDetailId != null) return lifecycle!.currentDetailId;
    final details = StopProgressionHelper.canonicalDetails(trip);
    if (details.isEmpty) return null;
    if (lifecycle?.currentStop != null) {
      final stopId = StopProgressionHelper._parseInt(lifecycle!.currentStop!['id']);
      if (stopId != null) {
        for (final d in details) {
          if ((d.stopId ?? d.stop?.id) == stopId) {
            return d.id;
          }
        }
      }
    }
    return null;
  }

  /// Records progress from an accepted trip snapshot and returns the authoritative target stop.
  /// If an out-of-order/stale snapshot is passed, does not regress monotonic bounds.
  ResolvedTargetStop? recordAndResolve({
    required Trip trip,
    TripLifecycle? lifecycleOverride,
    int? requestSequence,
  }) {
    final accepted = shouldAcceptUpdate(
      trip: trip,
      lifecycleOverride: lifecycleOverride,
      requestSequence: requestSequence,
    );

    if (accepted) {
      if (requestSequence != null && requestSequence > highestSequence) {
        highestSequence = requestSequence;
      }
      final candidateRank = StopProgressionHelper.computeProgressRank(
        trip,
        lifecycleOverride: lifecycleOverride,
      );
      if (candidateRank > highestRank) {
        highestRank = candidateRank;
      }

      for (final d in StopProgressionHelper.canonicalDetails(trip)) {
        if (d.isDeparted && d.id != null) {
          departedDetailIds.add(d.id!);
          completedDetailIds.add(d.id!);
        } else if (d.isSkipped && d.id != null) {
          completedDetailIds.add(d.id!);
        }
      }

      completedDetailIds.addAll(
        StopProgressionHelper.extractCompletedDetailIds(
          trip,
          lifecycleOverride: lifecycleOverride,
        ),
      );
      completedStopIds.addAll(
        StopProgressionHelper.extractCompletedStopIds(
          trip,
          lifecycleOverride: lifecycleOverride,
        ),
      );
    }

    final target = StopProgressionHelper.resolveAuthoritativeTargetStop(
      trip,
      lifecycleOverride: lifecycleOverride,
      completedStopIds: completedStopIds,
      completedDetailIds: completedDetailIds,
      minAllowedDetailIndex: highestDetailIndex,
    );

    if (accepted && target?.detailIndex != null && target!.detailIndex! > highestDetailIndex) {
      highestDetailIndex = target.detailIndex!;
    }

    return target;
  }

  void reset() {
    completedDetailIds.clear();
    departedDetailIds.clear();
    completedStopIds.clear();
    highestDetailIndex = 0;
    highestRank = -1;
    highestSequence = 0;
  }
}
