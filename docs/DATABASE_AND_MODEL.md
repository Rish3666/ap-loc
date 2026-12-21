# Database Schema & Localization Model

Live state inspected read-only on **2026-12-20** against Supabase project **`pro loc tra`** (`mneisdmohpqxtxcajzgc`, Postgres 17, `eu-west-1`).

---

## 1. Live Tables & Views (`public` schema)

| Object | Kind | Notes |
| --- | --- | --- |
| `public.survey_scans` | Table | Single raw telemetry table (`2,088` rows inspected 2026-12-19, 11 survey cols + `id`) |
| `public.access_points` | View | Live SQL view (`security_invoker = true`) derived directly from `survey_scans` |
| `public.faculty_locations` | Table | Live professor location feed (Realtime enabled, **12 columns**, `1` row currently present) |

> **Routines check:** `set_faculty_locations_updated_at` and **`public.locate_room(p_scans jsonb)`** now exist in `public`. `locate_room` implements `Cent-Med Cosine powed_e` over `public.survey_scans` (migration `20261220000005_locate_room_rpc.sql`, executable by `authenticated`/`anon`, read-only). `KNOCK` calls the RPC and falls back to the bundled offline `RoomLocalizer` when offline.

### `public.faculty_locations` (Exact Live Schema)

| Column | Type | Nullable | Default | Used by `KNOCK`? | Used by `KNOCKIT`? |
| --- | --- | --- | --- | --- | --- |
| `faculty_id` | `text` (PK) | NO | — | Yes (`auth.uid`) | Yes |
| `faculty_name` | `text` | NO | — | Yes | Yes |
| `department` | `text` | NO | `''` | Yes | Yes |
| `building` | `text` | **YES** | `null` | Yes (`null` when off) | Yes (`String?` — hidden state) |
| `floor` | `text` | **YES** | `null` | Yes (`null` when off) | Yes (`String?` — hidden state) |
| `room` | `text` | **YES** | `null` | Yes (`null` when off) | Yes (`String?` — `Location hidden`) |
| `confidence` | `double precision` | NO | `0.0` | Yes | Yes |
| `is_live` | `boolean` | NO | `false` | Yes | Yes |
| `updated_at` | `timestamptz` | NO | `now()` | Yes (trigger) | Yes |
| `source_device` | `text` | YES | `null` | Yes (`"android"`) | Yes |
| `availability` | `text` | **YES** | `null` | Yes | Yes (status chip) |
| `note` | `text` | **YES** | `null` | Yes | Yes (optional note) |

**Live RLS Policies on `public.faculty_locations`:**
- `faculty_locations_public_read` — `SELECT` for `{anon, authenticated}`
- `faculty_locations_owner_insert` — `INSERT` for `{authenticated}`
- `faculty_locations_owner_update` — `UPDATE` for `{authenticated}`
- `faculty_locations_owner_delete` — `DELETE` for `{authenticated}`
- `faculty_locations_service_write` — `ALL` for `{service_role}`

**Realtime Publication:** `public.faculty_locations` is included in `supabase_realtime`.

**Latest live row shape (non-PII fields checked):** `building: null, floor: null, room: null, confidence: 0, is_live: false, source_device: "android"`.

---

## 2. Winning Localization Algorithm — `Cent-Med Cosine powed_e`

Based on Torres-Sospedra et al. (2015, [arXiv:1509.04843](https://arxiv.org/abs/1509.04843)):

1. **Filter to campus SSIDs only:** `WoUniversity Mgmt`, `WoUniversity Students`, `WOU_SMgmt`, `WoU_Students` (drops personal phone hotspots).
2. **Group virtual SSIDs by radio prefix:** `bssid.strip().lower()[:16]`, keeping **max RSSI** per `(scan, ap_key)` across both **2.4 GHz and 5 GHz**.
3. **Normalize labels:** `Law-Block` → `Law-block`, `Computer lab` → `Computer Lab`, `Tutotial room 1` → `Tutorial room 1`.
4. **Build room centroids:** Per room, compute **median RSSI in dBm** across training scans (imputing missing APs to `-100.0 dBm`).
5. **Transform via `powed` (`β = e`):**
   ```text
   p(x) = ((x + 100) / 100) ^ e    (0 when missing or x <= -100 dBm)
   ```
   Weak noise near `-92 dBm` shrinks close to `0`; strong nearby APs dominate cleanly.
6. **Score live scan:** Return the room with highest **cosine similarity** between `p(live)` and `p(room)`.

### Verified Strict Leak-Free LOSO Leaderboard (`102` scans, `34` rooms)

| Method | Grouping | Room Acc | Floor Acc | Top-3 | vs Base (`p`) | ±6 dB Bias | 5G Dropped |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Cent-Med Cosine `powed_e`** *(dBm med → `powed_e`)* | `bssid16` | **96/102 (94.1%)** | **101/102 (99.0%)** | 101/102 (99.0%) | **+5/-0** (`0.062`) | **95.9±0.3** | 90/102 |
| Cent-Med Sørensen shifted *(obs, -100)* | `bssid16` | 95/102 (93.1%) | 99/102 (97.1%) | 97/102 (95.1%) | +6/-2 (`0.289`) | 92.6±1.2 | **94/102** |
| Ensemble RRF *(L1 + Sørensen + WKNN)* | `bssid16` | 95/102 (93.1%) | 99/102 (97.1%) | **102/102 (100%)** | +6/-2 (`0.289`) | 93.6±0.8 | 92/102 |
| Baseline: Cent-Med L1 *(imp, -100)* | `bssid16` | 91/102 (89.2%) | 98/102 (96.1%) | 97/102 (95.1%) | base | 87.4±2.0 | 85/102 |

*(All heavy ML/probabilistic models trailed: Horus NB `86–93/102`, RBF-SVC `90/102`, LogReg `59–88/102`, Shrinkage-LDA `66–87/102`, ExtraTrees `78–86/102`, RandomForest `85/102`, MLP `82/102`, Ridge `72–74/102`, Canberra `66–72/102`.)*

### Statistical Caveat & Offline Artifact
- At `n = 102`, McNemar exact test vs baseline is `p = 0.062` (strong directional gain; collect more scans for `p < 0.05`).
- Exported artifact: [room_model.json](../mobile/assets/room_model.json) (`73` rooms across `Law-block` + `New-block`, zero PII/raw scans), reproducible via [export_model.py](../scripts/export_model.py).
- Verified Dart ↔ Python parity ([room_localizer.dart](../mobile/lib/services/room_localizer.dart)): `mismatches = 0`, `max_score_diff = 3.331e-16`.
- `KNOCK` now bundles the same offline model at `knock/assets/room_model.json` with [room_localizer.dart](../knock/lib/core/services/room_localizer.dart) as fallback for the live `locate_room` RPC.

---

## 3. Re-Scan Priorities (Persistent Failures Across All Models)

> **Status:** Still pending — requires field scans on Android phones (P1 item 7 in [KNOCKIT_PLAN.md](./KNOCKIT_PLAN.md)). Read-side normalization (`Law-Block` → `Law-block`, `Tutotial room 1` → `Tutorial room 1`, canonical display names) is already applied in `scripts/export_model.py`, the RPC, and the offline model; rewriting stored raw labels still needs explicit confirmation before a DB write.

Add 2–3 fresh scans per room across **`center` + `door` spots**:
1. **Floor 4 — `Tutorial room 2`** *(confused with F3 `Classroom 303` / F4 `Seminar hall` / `Tutorial room 1`)*
2. **Floor 2 — `Classroom 205`** *(confused with `204` / `206`)*
3. **Floor 0 — `E-013 (Library)` ↔ `E-014 (Admin & Exam)`**
4. **Floor 2 — `Classroom 206`** *(confused with `205`)*
