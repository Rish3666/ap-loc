import { useEffect, useRef } from 'react';
import {
  Building2,
  Clock,
  Compass,
  Layers,
  MapPin,
  Radio,
  Smartphone,
  X,
} from 'lucide-react';
import type { FacultyLocation } from '../types';
import {
  confidenceTier,
  formatConfidencePercent,
  formatFloorHeading,
  formatFreshness,
  getDirectionsHint,
  getInitials,
} from '../lib/format';

interface FacultySheetProps {
  faculty: FacultyLocation | null;
  nowMs: number;
  isPreview: boolean;
  onClose: () => void;
}

/**
 * Native `<dialog>` bottom sheet styled after CAMU-Plus `CamuSheet`:
 * 32px top radius, 36x5px grabber pill, 32px circular close button,
 * CSS `overscroll-behavior: contain` (no body scroll lock).
 */
export function FacultySheet({ faculty, nowMs, isPreview, onClose }: FacultySheetProps) {
  const dialogRef = useRef<HTMLDialogElement | null>(null);

  useEffect(() => {
    const dialog = dialogRef.current;
    if (!dialog) return;

    if (faculty) {
      if (!dialog.open) {
        dialog.showModal();
      }
    } else if (dialog.open) {
      dialog.close();
    }
  }, [faculty]);

  const tier = faculty ? confidenceTier(faculty.confidence) : 'good';
  const tierColor =
    tier === 'good' ? 'var(--good)' : tier === 'warn' ? 'var(--warn)' : 'var(--bad)';
  const tierBg =
    tier === 'good' ? 'var(--good-bg)' : tier === 'warn' ? 'var(--warn-bg)' : 'var(--bad-bg)';

  return (
    <dialog
      ref={dialogRef}
      className="camu-sheet"
      aria-labelledby="faculty-sheet-title"
      // Progressive enhancement: click outside or Esc/back dismisses cleanly.
      // eslint-disable-next-line react/no-unknown-property
      {...({ closedby: 'any' } as Record<string, string>)}
      onClose={() => {
        if (dialogRef.current) {
          dialogRef.current.returnValue = '';
        }
        onClose();
      }}
      onClick={(event) => {
        if (event.target === dialogRef.current) {
          dialogRef.current?.close();
        }
      }}
    >
      {faculty && (
        <div className="px-5 pt-2.5 pb-[calc(env(safe-area-inset-bottom,0px)+28px)]">
          {/* Grabber + circular close button matching CAMU-Plus Sheet.kt */}
          <div className="relative flex h-12 items-center justify-center">
            <div
              className="h-[5px] w-9 rounded-full"
              style={{ backgroundColor: 'var(--ink-faint)' }}
              aria-hidden="true"
            />
            <button
              type="button"
              onClick={() => dialogRef.current?.close()}
              aria-label="Close"
              className="absolute right-0 flex h-8 w-8 items-center justify-center rounded-full transition-transform active:scale-90"
              style={{ backgroundColor: 'var(--ink-faint)', color: 'var(--ink-soft)' }}
            >
              <X className="h-[18px] w-[18px]" strokeWidth={2.2} />
            </button>
          </div>

          {/* Identity header */}
          <div className="mt-1 flex items-center gap-3.5">
            <div
              className="flex h-12 w-12 shrink-0 items-center justify-center rounded-[16px] text-sm font-bold tracking-tight"
              style={{
                backgroundColor: faculty.is_live ? 'var(--good-bg)' : 'var(--glass-fill)',
                color: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)',
                border: '1px solid var(--glass-edge-hi)',
              }}
            >
              {getInitials(faculty.faculty_name)}
            </div>
            <div className="min-w-0 flex-1">
              <div className="flex items-center gap-2">
                <h2
                  id="faculty-sheet-title"
                  className="truncate text-[21px] leading-[26px] font-semibold tracking-[-0.015em]"
                >
                  {faculty.faculty_name}
                </h2>
              </div>
              <p className="truncate text-[13px]" style={{ color: 'var(--ink-soft)' }}>
                {faculty.department || 'Faculty'}
                {isPreview ? ' · Preview' : ''}
              </p>
            </div>
          </div>

          {/* Primary room card */}
          <div className="glass-inner mt-5 p-4">
            <div className="flex items-center justify-between gap-2">
              <span
                className="inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[12px] font-medium"
                style={{
                  backgroundColor: faculty.is_live ? 'var(--good-bg)' : 'var(--glass-fill)',
                  color: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)',
                }}
              >
                <span
                  className="h-1.5 w-1.5 rounded-full"
                  style={{
                    backgroundColor: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)',
                  }}
                />
                {faculty.is_live ? 'Live now' : 'Last seen'}
              </span>
              <span
                className="tabular-mono inline-flex items-center gap-1 text-[12px]"
                style={{ color: 'var(--ink-soft)' }}
              >
                <Clock className="h-3.5 w-3.5" />
                {formatFreshness(faculty.updated_at, nowMs)}
              </span>
            </div>

            <div className="mt-3 flex items-start gap-2.5">
              <MapPin
                className="mt-0.5 h-5 w-5 shrink-0"
                style={{ color: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)' }}
              />
              <div className="min-w-0">
                <p className="text-[20px] leading-[25px] font-semibold tracking-[-0.015em]">
                  {faculty.room}
                </p>
                <p className="mt-1 flex flex-wrap items-center gap-x-3 gap-y-1 text-[13px]" style={{ color: 'var(--ink-soft)' }}>
                  <span className="inline-flex items-center gap-1">
                    <Building2 className="h-3.5 w-3.5" />
                    {faculty.building}
                  </span>
                  <span className="inline-flex items-center gap-1">
                    <Layers className="h-3.5 w-3.5" />
                    {formatFloorHeading(faculty.floor)}
                  </span>
                </p>
              </div>
            </div>
          </div>

          {/* Signal match bar */}
          <div className="glass-inner mt-3 p-4">
            <div className="flex items-center justify-between gap-2">
              <span
                className="inline-flex items-center gap-1.5 text-[13px] font-medium"
                style={{ color: 'var(--ink-soft)' }}
              >
                <Radio className="h-4 w-4" style={{ color: tierColor }} />
                Signal match
              </span>
              <span
                className="tabular-mono rounded-full px-2.5 py-0.5 text-[13px] font-semibold"
                style={{ backgroundColor: tierBg, color: tierColor }}
              >
                {formatConfidencePercent(faculty.confidence)}
              </span>
            </div>
            <div
              className="mt-3 h-2 w-full overflow-hidden rounded-full"
              style={{ backgroundColor: 'var(--ink-faint)' }}
            >
              <div
                className="h-full rounded-full transition-all duration-300"
                style={{
                  width: `${Math.round(Math.max(0, Math.min(1, faculty.confidence)) * 100)}%`,
                  backgroundColor: tierColor,
                }}
              />
            </div>
            {faculty.source_device && (
              <p
                className="mt-2.5 inline-flex items-center gap-1.5 text-[12px]"
                style={{ color: 'var(--ink-soft)' }}
              >
                <Smartphone className="h-3.5 w-3.5" />
                {faculty.source_device}
              </p>
            )}
          </div>

          {/* Directions note */}
          <div className="glass-inner mt-3 flex items-start gap-2.5 p-4">
            <Compass className="mt-0.5 h-4 w-4 shrink-0" style={{ color: 'var(--ink-soft)' }} />
            <p className="text-[13px] leading-[19px]" style={{ color: 'var(--ink-soft)' }}>
              {getDirectionsHint(faculty.building, faculty.floor, faculty.room)}
            </p>
          </div>
        </div>
      )}
    </dialog>
  );
}
