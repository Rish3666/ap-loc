import '../models/models.dart';

/// Readings older than 15 minutes are considered stale.
const Duration kStaleThreshold = Duration(minutes: 15);

/// Returns `true` when [updatedAt] is strictly older than [kStaleThreshold].
bool isStale(DateTime updatedAt, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  return reference.difference(updatedAt) > kStaleThreshold;
}

/// Formats a timestamp into a plain relative label (e.g. `"1 min ago"`).
String formatLastSeen(DateTime updatedAt, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final diff = reference.difference(updatedAt);
  if (diff.isNegative || diff.inSeconds < 45) return 'Just now';
  final minutes = diff.inMinutes;
  if (minutes <= 1) return '1 min ago';
  if (minutes < 60) return '$minutes min ago';
  final hours = diff.inHours;
  if (hours == 1) return '1 hr ago';
  if (hours < 24) return '$hours hr ago';
  final days = diff.inDays;
  return days == 1 ? '1 day ago' : '$days days ago';
}

/// Formats a location strictly obeying the honesty rule:
/// **never returns a room name unless `confidence == LocationConfidence.room`.**
String describeLocation(LocationEstimate? estimate) {
  if (estimate == null || estimate.confidence == LocationConfidence.unknown) {
    return 'Location uncertain';
  }
  final cleanBlock = estimate.block.trim();
  final cleanFloor = estimate.floor.trim();
  final cleanRoom = estimate.room?.trim() ?? '';

  switch (estimate.confidence) {
    case LocationConfidence.room:
      if (cleanRoom.isNotEmpty) return cleanRoom;
      if (cleanFloor.isNotEmpty && cleanBlock.isNotEmpty) {
        return 'Floor $cleanFloor · $cleanBlock';
      }
      return cleanBlock.isNotEmpty ? cleanBlock : 'Location uncertain';
    case LocationConfidence.floor:
      if (cleanFloor.isNotEmpty && cleanBlock.isNotEmpty) {
        return 'Floor $cleanFloor · $cleanBlock';
      }
      return cleanBlock.isNotEmpty ? cleanBlock : 'Location uncertain';
    case LocationConfidence.block:
      return cleanBlock.isNotEmpty ? cleanBlock : 'Location uncertain';
    case LocationConfidence.unknown:
      return 'Location uncertain';
  }
}

/// Maps [professor] and [estimate] into a shape-coded [StatusKind].
StatusKind resolveStatusKind({
  required Professor professor,
  required LocationEstimate? estimate,
  bool isOffline = false,
  DateTime? now,
}) {
  if (!professor.isSharing ||
      professor.isPaused ||
      professor.availability == Availability.offDuty ||
      estimate == null ||
      estimate.confidence == LocationConfidence.unknown) {
    return StatusKind.unavailable;
  }
  if (isOffline || isStale(estimate.updatedAt, now: now)) {
    return StatusKind.stale;
  }
  return StatusKind.live;
}

/// Plain-language summary of what students currently see.
/// Never reveals a room when sharing is off, paused, off duty, or below room confidence.
String describeStudentView({
  required Professor professor,
  required LocationEstimate? estimate,
  DateTime? now,
}) {
  if (!professor.isSharing) return 'Not sharing location';
  if (professor.isPaused) return 'Sharing paused';
  if (professor.availability == Availability.offDuty) return 'Off duty';
  if (estimate == null || estimate.confidence == LocationConfidence.unknown) {
    return 'Location uncertain';
  }
  final place = describeLocation(estimate);
  final suffix = isStale(estimate.updatedAt, now: now)
      ? ' (last seen ${formatLastSeen(estimate.updatedAt, now: now)})'
      : '';
  return '$place$suffix';
}

/// Formats a 24-hour clock value as `"6:00 PM"`.
String formatTimeOfDay(int hour, int minute) {
  final normalizedHour = hour % 24;
  final period = normalizedHour >= 12 ? 'PM' : 'AM';
  final displayHour = normalizedHour % 12 == 0 ? 12 : normalizedHour % 12;
  final displayMin = minute.toString().padLeft(2, '0');
  return '$displayHour:$displayMin $period';
}
