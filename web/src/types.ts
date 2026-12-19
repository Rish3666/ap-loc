/**
 * Exact row shape matching `public.faculty_locations` in
 * `supabase/migrations/20261219000000_faculty_locations.sql`.
 */
export interface FacultyLocation {
  faculty_id: string;
  faculty_name: string;
  department: string;
  building: string;
  floor: string;
  room: string;
  confidence: number;
  is_live: boolean;
  updated_at: string;
  source_device: string | null;
}

export type ConnectionMode = 'live' | 'reconnecting' | 'preview' | 'error';

export type ThemeMode = 'dark' | 'light';

export type NavTab = 'live' | 'floors' | 'app';
