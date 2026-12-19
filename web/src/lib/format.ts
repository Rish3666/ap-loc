export type ConfidenceTier = 'good' | 'warn' | 'bad';

export const FLOOR_OPTIONS: ReadonlyArray<{ value: string; label: string; short: string }> = [
  { value: 'all', label: 'All Floors', short: 'All' },
  { value: '0', label: 'Ground Floor', short: 'Ground' },
  { value: '1', label: '1st Floor', short: '1' },
  { value: '2', label: '2nd Floor', short: '2' },
  { value: '3', label: '3rd Floor', short: '3' },
  { value: '4', label: '4th Floor', short: '4' },
];

export function formatFloorLabel(floor: string): string {
  const clean = floor.trim();
  if (clean === '0') return 'Ground';
  if (clean === '1') return 'Floor 1';
  if (clean === '2') return 'Floor 2';
  if (clean === '3') return 'Floor 3';
  if (clean === '4') return 'Floor 4';
  return `Floor ${clean}`;
}

export function formatFloorHeading(floor: string): string {
  const clean = floor.trim();
  if (clean === '0') return 'Ground Floor';
  if (clean === '1') return '1st Floor';
  if (clean === '2') return '2nd Floor';
  if (clean === '3') return '3rd Floor';
  if (clean === '4') return '4th Floor';
  return `Floor ${clean}`;
}

export function formatConfidencePercent(confidence: number): string {
  const clamped = Math.max(0, Math.min(1, confidence));
  return `${Math.round(clamped * 100)}%`;
}

export function confidenceTier(confidence: number): ConfidenceTier {
  if (confidence >= 0.8) return 'good';
  if (confidence >= 0.6) return 'warn';
  return 'bad';
}

export function formatFreshness(isoTimestamp: string, nowMs: number): string {
  const parsed = Date.parse(isoTimestamp);
  if (Number.isNaN(parsed)) return '—';
  const diffSec = Math.max(0, Math.floor((nowMs - parsed) / 1000));
  if (diffSec < 45) return 'Just now';
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDay = Math.floor(diffHr / 24);
  return `${diffDay}d ago`;
}

export function getDirectionsHint(building: string, floor: string, room: string): string {
  const lower = room.toLowerCase();
  if (floor === '0') {
    if (lower.includes('moot')) return `${building}, Ground Floor — main wing opposite reception.`;
    if (lower.includes('library') || lower.includes('e-013')) {
      return `${building}, Ground Floor — reading room corridor near E-014.`;
    }
    return `${building}, Ground Floor — enter from the main lobby.`;
  }
  const f = formatFloorHeading(floor);
  if (lower.includes('lab')) return `${building}, ${f} — take the central stairs or lift to the lab corridor.`;
  if (lower.includes('seminar')) return `${building}, ${f} — main corridor end near the auditorium bay.`;
  return `${building}, ${f} — follow room signage from the central stairwell.`;
}

export function getInitials(name: string): string {
  const cleaned = name.replace(/^(Dr\.|Prof\.|Mr\.|Ms\.|Mrs\.)\s*/i, '').trim();
  const parts = cleaned.split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'F';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}
