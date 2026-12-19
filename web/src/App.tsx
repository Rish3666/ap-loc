import { useEffect, useMemo, useState } from 'react';
import {
  Building2,
  Clock,
  Download,
  Layers,
  MapPin,
  Moon,
  Radio,
  Search,
  Share,
  Smartphone,
  Sun,
  WifiOff,
  X,
} from 'lucide-react';
import { FacultySheet } from './components/FacultySheet';
import { useFacultyLocations } from './hooks/useFacultyLocations';
import { useInstallPrompt } from './hooks/useInstallPrompt';
import {
  FLOOR_OPTIONS,
  confidenceTier,
  formatConfidencePercent,
  formatFloorHeading,
  formatFloorLabel,
  formatFreshness,
  getInitials,
} from './lib/format';
import type { ConnectionMode, FacultyLocation, NavTab, ThemeMode } from './types';

function readInitialTheme(): ThemeMode {
  if (typeof document === 'undefined') return 'dark';
  return document.documentElement.getAttribute('data-theme') === 'light' ? 'light' : 'dark';
}

const NAV_ITEMS: ReadonlyArray<{ id: NavTab; label: string; icon: typeof Radio }> = [
  { id: 'live', label: 'Live', icon: Radio },
  { id: 'floors', label: 'Floors', icon: Layers },
  { id: 'app', label: 'App', icon: Smartphone },
];

export default function App() {
  const { locations, mode, loading, error } = useFacultyLocations();
  const { canPrompt, installed, isIos, promptInstall } = useInstallPrompt();

  const [theme, setTheme] = useState<ThemeMode>(readInitialTheme);
  const [activeTab, setActiveTab] = useState<NavTab>('live');
  const [query, setQuery] = useState('');
  const [floorFilter, setFloorFilter] = useState('all');
  const [selectedFaculty, setSelectedFaculty] = useState<FacultyLocation | null>(null);
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [installNotice, setInstallNotice] = useState<string | null>(null);

  // Local UI clock tick only (zero database polling!).
  useEffect(() => {
    const id = window.setInterval(() => setNowMs(Date.now()), 30_000);
    return () => window.clearInterval(id);
  }, []);

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    const meta = document.getElementById('theme-color-meta');
    if (meta) meta.setAttribute('content', theme === 'light' ? '#E9EEF1' : '#000000');
    try {
      localStorage.setItem('campus-locator-theme', theme);
    } catch {
      // Ignore storage errors in restricted contexts.
    }
  }, [theme]);

  const liveCount = useMemo(
    () => locations.filter((item) => item.is_live).length,
    [locations]
  );

  const filteredLocations = useMemo(() => {
    const needle = query.trim().toLowerCase();
    return locations.filter((item) => {
      if (floorFilter !== 'all' && item.floor !== floorFilter) return false;
      if (!needle) return true;
      return (
        item.faculty_name.toLowerCase().includes(needle) ||
        item.department.toLowerCase().includes(needle) ||
        item.room.toLowerCase().includes(needle) ||
        item.building.toLowerCase().includes(needle)
      );
    });
  }, [locations, query, floorFilter]);

  const groupedByFloor = useMemo(() => {
    const map = new Map<string, FacultyLocation[]>();
    for (const item of locations) {
      const list = map.get(item.floor) ?? [];
      list.push(item);
      map.set(item.floor, list);
    }
    return Array.from(map.entries()).sort((a, b) => Number(a[0]) - Number(b[0]));
  }, [locations]);

  const activeNavIndex = Math.max(
    0,
    NAV_ITEMS.findIndex((item) => item.id === activeTab)
  );

  const handleInstallClick = async () => {
    if (canPrompt) {
      const accepted = await promptInstall();
      setInstallNotice(accepted ? 'Added to your home screen.' : null);
    } else if (isIos) {
      setInstallNotice('Tap Share, then "Add to Home Screen".');
    } else {
      setInstallNotice('Use browser menu → Install app / Add to Home Screen.');
    }
  };

  return (
    <div className="min-h-dvh">
      {/* Atmospheric field matching CAMU-Plus AmbientField */}
      <div className="ambient-field" aria-hidden="true" />

      {/* Progressive edge blurs matching TopEdgeBlur / BottomEdgeBlur */}
      <div className="edge-blur-top" aria-hidden="true" />
      <div className="edge-blur-bottom" aria-hidden="true" />

      {/* Persistent centered heavy wordmark header (50px height, 900 weight, +0.05em tracking) */}
      <header className="fixed top-0 right-0 left-0 z-30 pt-[env(safe-area-inset-top,0px)]">
        <div className="mx-auto flex h-[50px] max-w-[600px] items-center justify-between px-4">
          <button
            type="button"
            onClick={() => setTheme((prev) => (prev === 'dark' ? 'light' : 'dark'))}
            aria-label={theme === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'}
            className="flex h-10 w-10 items-center justify-center rounded-full transition-transform active:scale-90"
            style={{ color: 'var(--ink-soft)' }}
          >
            {theme === 'dark' ? <Sun className="h-[19px] w-[19px]" /> : <Moon className="h-[19px] w-[19px]" />}
          </button>

          <h1 className="text-[22px] leading-none font-black tracking-[0.05em] select-none">
            CAMPUS+
          </h1>

          <div className="flex min-w-[40px] justify-end">
            <StatusBadge mode={mode} />
          </div>
        </div>
      </header>

      {/* Main scrollable content */}
      <main className="mx-auto max-w-[600px] px-4 pt-[calc(env(safe-area-inset-top,0px)+60px)] pb-[calc(env(safe-area-inset-bottom,0px)+110px)]">
        {activeTab === 'live' && (
          <section aria-label="Live faculty locations">
            {/* Compact live summary strip */}
            <div className="glass-inner flex items-center justify-between gap-3 px-4 py-3">
              <div className="flex min-w-0 items-center gap-2.5">
                <span
                  className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full"
                  style={{
                    backgroundColor: mode === 'error' ? 'var(--bad-bg)' : 'var(--good-bg)',
                    color: mode === 'error' ? 'var(--bad)' : 'var(--good)',
                  }}
                >
                  {mode === 'error' ? (
                    <WifiOff className="h-4 w-4" />
                  ) : (
                    <Radio className="h-4 w-4" />
                  )}
                </span>
                <div className="min-w-0">
                  <p className="truncate text-[14px] font-semibold">
                    <span className="tabular-mono">{liveCount}</span> live now · Law-block
                  </p>
                  <p className="truncate text-[12px]" style={{ color: 'var(--ink-soft)' }}>
                    {mode === 'preview'
                      ? 'Preview data — connect Supabase for live updates'
                      : mode === 'live'
                        ? 'Realtime WebSocket connected'
                        : mode === 'error'
                          ? error ?? 'Unable to load faculty locations'
                          : 'Connecting to live stream…'}
                  </p>
                </div>
              </div>
              {canPrompt && !installed && (
                <button
                  type="button"
                  onClick={() => void handleInstallClick()}
                  className="shrink-0 rounded-full px-3 py-1.5 text-[12px] font-semibold transition-transform active:scale-95"
                  style={{ backgroundColor: 'var(--good-bg)', color: 'var(--good)' }}
                >
                  Install
                </button>
              )}
            </div>

            {/* Instant search input */}
            <div className="glass-inner mt-3 flex items-center gap-2.5 px-3.5 py-2.5">
              <Search className="h-[18px] w-[18px] shrink-0" style={{ color: 'var(--ink-soft)' }} />
              <input
                type="search"
                value={query}
                onChange={(event) => setQuery(event.target.value)}
                placeholder="Search faculty, department, or room"
                aria-label="Search faculty, department, or room"
                className="w-full bg-transparent text-[15px] placeholder:opacity-70 focus:outline-none"
                style={{ color: 'var(--ink)' }}
              />
              {query.length > 0 && (
                <button
                  type="button"
                  onClick={() => setQuery('')}
                  aria-label="Clear search"
                  className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full"
                  style={{ backgroundColor: 'var(--ink-faint)', color: 'var(--ink-soft)' }}
                >
                  <X className="h-3.5 w-3.5" />
                </button>
              )}
            </div>

            {/* Floor filter capsules */}
            <div
              className="no-scrollbar mt-3 flex gap-2 overflow-x-auto pb-1"
              role="group"
              aria-label="Filter by floor"
            >
              {FLOOR_OPTIONS.map((option) => {
                const active = floorFilter === option.value;
                return (
                  <button
                    key={option.value}
                    type="button"
                    aria-pressed={active}
                    onClick={() => setFloorFilter(option.value)}
                    className="min-h-[38px] shrink-0 rounded-full px-3.5 text-[13px] font-medium transition-all active:scale-95"
                    style={{
                      backgroundColor: active ? 'var(--ink)' : 'var(--glass-fill)',
                      color: active ? 'var(--canvas)' : 'var(--ink-soft)',
                      border: `1px solid ${active ? 'transparent' : 'var(--glass-edge-hi)'}`,
                    }}
                  >
                    {option.short}
                  </button>
                );
              })}
            </div>

            {/* Faculty cards */}
            <div className="mt-3 flex flex-col gap-3">
              {loading ? (
                <div className="glass-card p-6 text-center text-[14px]" style={{ color: 'var(--ink-soft)' }}>
                  Loading faculty locations…
                </div>
              ) : filteredLocations.length === 0 ? (
                <div className="glass-card p-8 text-center">
                  <MapPin className="mx-auto h-7 w-7" style={{ color: 'var(--ink-soft)' }} />
                  <p className="mt-2.5 text-[16px] font-semibold">No matching faculty</p>
                  <p className="mt-1 text-[13px]" style={{ color: 'var(--ink-soft)' }}>
                    Try another name, room, or floor filter.
                  </p>
                </div>
              ) : (
                filteredLocations.map((faculty) => (
                  <FacultyCard
                    key={faculty.faculty_id}
                    faculty={faculty}
                    nowMs={nowMs}
                    onSelect={() => setSelectedFaculty(faculty)}
                  />
                ))
              )}
            </div>
          </section>
        )}

        {activeTab === 'floors' && (
          <section aria-label="Law-block floor directory" className="flex flex-col gap-4">
            <div className="px-1">
              <h2 className="text-[24px] leading-[30px] font-semibold tracking-[-0.025em]">
                Law-block
              </h2>
              <p className="text-[13px]" style={{ color: 'var(--ink-soft)' }}>
                Grouped by floor · Tap any faculty member for room details
              </p>
            </div>

            {groupedByFloor.length === 0 ? (
              <div className="glass-card p-8 text-center text-[14px]" style={{ color: 'var(--ink-soft)' }}>
                No faculty records yet.
              </div>
            ) : (
              groupedByFloor.map(([floor, rows]) => {
                const floorLive = rows.filter((r) => r.is_live).length;
                return (
                  <div key={floor} className="glass-card p-4">
                    <div className="mb-3 flex items-center justify-between px-1">
                      <div className="flex items-center gap-2">
                        <Building2 className="h-4 w-4" style={{ color: 'var(--ink-soft)' }} />
                        <h3 className="text-[16px] font-semibold tracking-[-0.01em]">
                          {formatFloorHeading(floor)}
                        </h3>
                      </div>
                      <span
                        className="tabular-mono rounded-full px-2.5 py-0.5 text-[12px] font-medium"
                        style={{
                          backgroundColor: floorLive > 0 ? 'var(--good-bg)' : 'var(--glass-fill)',
                          color: floorLive > 0 ? 'var(--good)' : 'var(--ink-soft)',
                        }}
                      >
                        {floorLive} live
                      </span>
                    </div>
                    <div className="flex flex-col gap-2">
                      {rows.map((faculty) => (
                        <button
                          key={faculty.faculty_id}
                          type="button"
                          onClick={() => setSelectedFaculty(faculty)}
                          className="glass-inner flex w-full items-center justify-between gap-3 px-3.5 py-3 text-left transition-transform active:scale-[0.99]"
                        >
                          <div className="min-w-0">
                            <p className="truncate text-[14px] font-semibold">
                              {faculty.faculty_name}
                            </p>
                            <p className="truncate text-[12px]" style={{ color: 'var(--ink-soft)' }}>
                              {faculty.room}
                            </p>
                          </div>
                          <span
                            className="tabular-mono shrink-0 text-[12px] font-medium"
                            style={{
                              color: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)',
                            }}
                          >
                            {faculty.is_live ? formatConfidencePercent(faculty.confidence) : 'Away'}
                          </span>
                        </button>
                      ))}
                    </div>
                  </div>
                );
              })
            )}
          </section>
        )}

        {activeTab === 'app' && (
          <section aria-label="Install and status" className="flex flex-col gap-3">
            <div className="glass-card p-5">
              <div className="flex items-start gap-3.5">
                <div
                  className="flex h-12 w-12 shrink-0 items-center justify-center rounded-[16px]"
                  style={{ backgroundColor: 'var(--good-bg)', color: 'var(--good)' }}
                >
                  <Download className="h-5 w-5" />
                </div>
                <div className="min-w-0 flex-1">
                  <h2 className="text-[19px] font-semibold tracking-[-0.015em]">
                    Add to Home Screen
                  </h2>
                  <p className="mt-1 text-[13px] leading-[19px]" style={{ color: 'var(--ink-soft)' }}>
                    {installed
                      ? 'CAMPUS+ is installed on this device.'
                      : isIos
                        ? 'On iPhone Safari, tap Share and choose Add to Home Screen.'
                        : 'Install as a lightweight app for one-tap Law-block faculty lookup.'}
                  </p>
                </div>
              </div>

              {!installed && (
                <button
                  type="button"
                  onClick={() => void handleInstallClick()}
                  className="mt-4 flex min-h-[48px] w-full items-center justify-center gap-2 rounded-[16px] text-[15px] font-semibold transition-transform active:scale-[0.98]"
                  style={{ backgroundColor: 'var(--ink)', color: 'var(--canvas)' }}
                >
                  {isIos ? <Share className="h-4 w-4" /> : <Download className="h-4 w-4" />}
                  {canPrompt ? 'Install App' : isIos ? 'Show iPhone Steps' : 'How to Install'}
                </button>
              )}

              {installNotice && (
                <p className="mt-3 text-center text-[12px]" style={{ color: 'var(--good)' }}>
                  {installNotice}
                </p>
              )}
            </div>

            <div className="glass-card p-5">
              <h3 className="text-[15px] font-semibold">Connection</h3>
              <dl className="mt-3 flex flex-col gap-2.5 text-[13px]">
                <div className="flex items-center justify-between gap-2">
                  <dt style={{ color: 'var(--ink-soft)' }}>Stream mode</dt>
                  <dd className="tabular-mono font-medium">
                    {mode === 'live'
                      ? 'WebSocket Live'
                      : mode === 'preview'
                        ? 'Preview Mode'
                        : mode === 'error'
                          ? 'Error'
                          : 'Reconnecting'}
                  </dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt style={{ color: 'var(--ink-soft)' }}>Table</dt>
                  <dd className="tabular-mono">public.faculty_locations</dd>
                </div>
                <div className="flex items-center justify-between gap-2">
                  <dt style={{ color: 'var(--ink-soft)' }}>Theme</dt>
                  <dd>
                    <button
                      type="button"
                      onClick={() => setTheme((prev) => (prev === 'dark' ? 'light' : 'dark'))}
                      className="inline-flex items-center gap-1.5 rounded-full px-3 py-1 text-[12px] font-medium"
                      style={{
                        backgroundColor: 'var(--glass-fill)',
                        border: '1px solid var(--glass-edge-hi)',
                      }}
                    >
                      {theme === 'dark' ? (
                        <>
                          <Moon className="h-3.5 w-3.5" /> OLED Dark
                        </>
                      ) : (
                        <>
                          <Sun className="h-3.5 w-3.5" /> Morning Glass
                        </>
                      )}
                    </button>
                  </dd>
                </div>
              </dl>
            </div>
          </section>
        )}
      </main>

      {/* Floating liquid-glass capsule nav bar matching CAMU-Plus GlassNavBar (66px height) */}
      <nav
        aria-label="Primary"
        className="fixed right-0 bottom-0 left-0 z-30 flex justify-center px-4 pb-[calc(env(safe-area-inset-bottom,0px)+14px)]"
      >
        <div className="glass-chrome relative flex h-[66px] w-full max-w-[360px] items-center rounded-full p-1.5">
          {/* Sliding liquid-glass lens */}
          <div
            aria-hidden="true"
            className="glass-lens pointer-events-none absolute top-1.5 bottom-1.5 left-1.5 rounded-full"
            style={{
              width: `calc((100% - 12px) / ${NAV_ITEMS.length})`,
              transform: `translateX(${activeNavIndex * 100}%)`,
            }}
          />
          {NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const selected = activeTab === item.id;
            return (
              <button
                key={item.id}
                type="button"
                aria-current={selected ? 'page' : undefined}
                onClick={() => setActiveTab(item.id)}
                className="relative z-10 flex h-full flex-1 flex-col items-center justify-center gap-0.5 rounded-full transition-colors active:scale-95"
                style={{ color: selected ? 'var(--ink)' : 'var(--ink-soft)' }}
              >
                <Icon className="h-[22px] w-[22px]" strokeWidth={selected ? 2.2 : 1.8} />
                <span className="text-[11px] leading-[13px] font-medium">{item.label}</span>
              </button>
            );
          })}
        </div>
      </nav>

      {/* Detail bottom sheet */}
      <FacultySheet
        faculty={selectedFaculty}
        nowMs={nowMs}
        isPreview={mode === 'preview'}
        onClose={() => setSelectedFaculty(null)}
      />
    </div>
  );
}

function StatusBadge({ mode }: { mode: ConnectionMode }) {
  const config =
    mode === 'live'
      ? { label: 'Live', color: 'var(--good)', bg: 'var(--good-bg)' }
      : mode === 'preview'
        ? { label: 'Preview', color: 'var(--warn)', bg: 'var(--warn-bg)' }
        : mode === 'error'
          ? { label: 'Offline', color: 'var(--bad)', bg: 'var(--bad-bg)' }
          : { label: 'Sync…', color: 'var(--ink-soft)', bg: 'var(--glass-fill)' };

  return (
    <span
      className="inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-semibold tracking-tight whitespace-nowrap"
      style={{ backgroundColor: config.bg, color: config.color }}
    >
      <span
        className="h-1.5 w-1.5 rounded-full"
        style={{ backgroundColor: config.color }}
      />
      {config.label}
    </span>
  );
}

function FacultyCard({
  faculty,
  nowMs,
  onSelect,
}: {
  faculty: FacultyLocation;
  nowMs: number;
  onSelect: () => void;
}) {
  const tier = confidenceTier(faculty.confidence);
  const tierColor =
    tier === 'good' ? 'var(--good)' : tier === 'warn' ? 'var(--warn)' : 'var(--bad)';
  const tierBg =
    tier === 'good' ? 'var(--good-bg)' : tier === 'warn' ? 'var(--warn-bg)' : 'var(--bad-bg)';

  return (
    <button
      type="button"
      onClick={onSelect}
      className="glass-card w-full p-4 text-left transition-transform active:scale-[0.985]"
    >
      <div className="flex items-start justify-between gap-3">
        <div className="flex min-w-0 items-center gap-3">
          <div
            className="flex h-11 w-11 shrink-0 items-center justify-center rounded-[14px] text-[13px] font-bold"
            style={{
              backgroundColor: faculty.is_live ? 'var(--good-bg)' : 'var(--glass-fill)',
              color: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)',
              border: '1px solid var(--glass-edge-lo)',
            }}
          >
            {getInitials(faculty.faculty_name)}
          </div>
          <div className="min-w-0">
            <p className="truncate text-[16px] leading-[21px] font-semibold tracking-[-0.01em]">
              {faculty.faculty_name}
            </p>
            <p className="truncate text-[13px]" style={{ color: 'var(--ink-soft)' }}>
              {faculty.department || 'Faculty'}
            </p>
          </div>
        </div>
        <span
          className="tabular-mono shrink-0 rounded-full px-2.5 py-0.5 text-[12px] font-semibold"
          style={{
            backgroundColor: faculty.is_live ? tierBg : 'var(--glass-fill)',
            color: faculty.is_live ? tierColor : 'var(--ink-soft)',
          }}
        >
          {faculty.is_live ? formatConfidencePercent(faculty.confidence) : 'Away'}
        </span>
      </div>

      <div
        className="mt-3.5 flex flex-wrap items-center justify-between gap-2 border-t pt-3"
        style={{ borderColor: 'var(--ink-faint)' }}
      >
        <div className="flex min-w-0 items-center gap-1.5">
          <span
            className="h-2 w-2 shrink-0 rounded-full"
            style={{ backgroundColor: faculty.is_live ? 'var(--good)' : 'var(--ink-soft)' }}
          />
          <span className="truncate text-[14px] font-medium">{faculty.room}</span>
          <span
            className="shrink-0 rounded-full px-2 py-0.5 text-[11px] font-medium"
            style={{ backgroundColor: 'var(--glass-fill)', color: 'var(--ink-soft)' }}
          >
            {formatFloorLabel(faculty.floor)}
          </span>
        </div>

        <span
          className="tabular-mono inline-flex shrink-0 items-center gap-1 text-[12px]"
          style={{ color: 'var(--ink-soft)' }}
        >
          <Clock className="h-3.5 w-3.5" />
          {formatFreshness(faculty.updated_at, nowMs)}
        </span>
      </div>
    </button>
  );
}
