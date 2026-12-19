import { useEffect, useState } from 'react';
import { isSupabaseConfigured, supabase } from '../lib/supabase';
import { PREVIEW_FACULTY_LOCATIONS } from '../data/previewFaculty';
import type { ConnectionMode, FacultyLocation } from '../types';

interface UseFacultyLocationsResult {
  locations: FacultyLocation[];
  mode: ConnectionMode;
  loading: boolean;
  error: string | null;
}

function sortLocations(rows: FacultyLocation[]): FacultyLocation[] {
  return [...rows].sort((a, b) => {
    if (a.is_live !== b.is_live) return a.is_live ? -1 : 1;
    const tA = Date.parse(a.updated_at) || 0;
    const tB = Date.parse(b.updated_at) || 0;
    if (tA !== tB) return tB - tA;
    return a.faculty_name.localeCompare(b.faculty_name);
  });
}

/**
 * Subscribes to `public.faculty_locations` via Supabase Realtime `postgres_changes`
 * over WebSockets. Performs a single initial SELECT on mount (NO polling intervals).
 * Falls back cleanly to Preview Mode when Supabase env vars are not configured.
 */
export function useFacultyLocations(): UseFacultyLocationsResult {
  const [locations, setLocations] = useState<FacultyLocation[]>(() =>
    isSupabaseConfigured ? [] : sortLocations(PREVIEW_FACULTY_LOCATIONS)
  );
  const [mode, setMode] = useState<ConnectionMode>(
    isSupabaseConfigured ? 'reconnecting' : 'preview'
  );
  const [loading, setLoading] = useState<boolean>(isSupabaseConfigured);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!isSupabaseConfigured || !supabase) {
      setMode('preview');
      setLoading(false);
      return;
    }

    let cancelled = false;
    const client = supabase;

    // Single initial hydrate from public.faculty_locations.
    client
      .from('faculty_locations')
      .select(
        'faculty_id,faculty_name,department,building,floor,room,confidence,is_live,updated_at,source_device'
      )
      .then(({ data, error: fetchError }) => {
        if (cancelled) return;
        if (fetchError) {
          setError(fetchError.message);
          setMode('error');
          setLoading(false);
          return;
        }
        setLocations(sortLocations((data as FacultyLocation[] | null) ?? []));
        setError(null);
        setLoading(false);
      });

    // Live WebSocket subscription — zero polling.
    const channel = client
      .channel('public:faculty_locations')
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'faculty_locations' },
        (payload) => {
          if (cancelled) return;
          setLocations((prev) => {
            if (payload.eventType === 'DELETE') {
              const oldRow = payload.old as Partial<FacultyLocation>;
              if (!oldRow.faculty_id) return prev;
              return prev.filter((item) => item.faculty_id !== oldRow.faculty_id);
            }
            const nextRow = payload.new as FacultyLocation;
            if (!nextRow || !nextRow.faculty_id) return prev;
            const exists = prev.some((item) => item.faculty_id === nextRow.faculty_id);
            const updated = exists
              ? prev.map((item) =>
                  item.faculty_id === nextRow.faculty_id ? nextRow : item
                )
              : [...prev, nextRow];
            return sortLocations(updated);
          });
        }
      )
      .subscribe((status) => {
        if (cancelled) return;
        if (status === 'SUBSCRIBED') {
          setMode('live');
          setError(null);
        } else if (status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') {
          setMode('reconnecting');
        } else if (status === 'CLOSED') {
          setMode('reconnecting');
        }
      });

    return () => {
      cancelled = true;
      void client.removeChannel(channel);
    };
  }, []);

  return { locations, mode, loading, error };
}
