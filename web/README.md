# CAMPUS+ — Student Faculty Locator PWA

Offline-installable live web dashboard for finding faculty across Law-block rooms, built with **React + TypeScript + Vite + Tailwind CSS v4** and **Supabase Realtime (`postgres_changes`)**. Styled after the `CAMU-Plus` glass aesthetic (OLED Dark + Morning Glass light theme).

## Setup

```bash
cd web
npm install
cp .env.example .env.local
```

Set your public Supabase credentials in `web/.env.local` (never commit `.env.local`):

```env
VITE_SUPABASE_URL=https://<project>.supabase.co
VITE_SUPABASE_ANON_KEY=<anon-key>
```

When those variables are unset, the app runs automatically in **Preview Mode** with sample Law-block faculty rows.

## Scripts

```bash
npm run dev       # Local dev server
npm run typecheck # TypeScript check (tsc --noEmit)
npm run build     # Production build to dist/
npm run preview   # Preview built app locally
```

## Realtime Contract

Subscribes via WebSockets to `postgres_changes` on `public.faculty_locations` (`faculty_id`, `faculty_name`, `department`, `building`, `floor`, `room`, `confidence`, `is_live`, `updated_at`, `source_device`). No database polling loops are used.

## Install on Phone (PWA)

Deploy `web/dist/` over HTTPS (e.g., Vercel, Netlify, or Cloudflare Pages) and share the URL or QR code:

- **Android (Chrome):** Open the URL and tap **Install** (or browser menu → **Add to Home screen**).
- **iPhone (Safari):** Open the URL, tap **Share**, then **Add to Home Screen**.
