# data

Wi-Fi fingerprint CSV schema documentation and synthetic sample for `ap-loc`.

## Privacy Rule

**Never commit raw campus Wi-Fi dumps** (or any file containing real campus BSSIDs, SSIDs, or survey exports). `data/.gitignore` and the root `.gitignore` ignore all `*.csv` files except `sample_schema.csv`.

## Exact CSV Schema

All survey exports from `mobile/` use this exact 11-column header:

```csv
scan_id,timestamp_ms,device_model,building,floor,room,spot,ssid,bssid,rssi_dbm,freq_mhz
```

| Column | Type | Description |
| --- | --- | --- |
| `scan_id` | string | Unique ID shared by all AP rows captured during a single scan tap |
| `timestamp_ms` | integer | Unix epoch timestamp in milliseconds when the scan completed |
| `device_model` | string | Android device model used for the scan (helps account for radio offset) |
| `building` | string | Building label (sticky across scans) |
| `floor` | string | Floor identifier (sticky across scans) |
| `room` | string | Room identifier |
| `spot` | string | Optional sub-room position (e.g., `center`, `door`, `corner`) |
| `ssid` | string | Broadcast network name (may be empty for hidden SSIDs) |
| `bssid` | string | Access point MAC address (`XX:XX:XX:XX:XX:XX`) |
| `rssi_dbm` | integer | Received signal strength in dBm (e.g., `-54`) |
| `freq_mhz` | integer | Center frequency in MHz (e.g., `2437` for 2.4 GHz, `5180` for 5 GHz) |

## Why `scan_id` Grouping Matters

Every tap of `Scan` appends one row per visible access point, all tagged with the same `scan_id`. That single flat format supports both phases without migration:

- **Strongest-AP lookup (Phase 1/2 baseline):** Filter or rank rows by `rssi_dbm` within a `scan_id` (preferring 5 GHz APs for tighter room locality) to map a BSSID directly to a building, floor, and room.
- **k-NN fingerprinting (Phase 2+):** Pivot rows sharing a `scan_id` into a single RSSI vector `{bssid -> rssi_dbm}` paired with `(building, floor, room, spot)` for distance-based matching.

## Synthetic Sample

See [`sample_schema.csv`](sample_schema.csv) for two clearly synthetic rows sharing `scan-0001` (one 5 GHz AP at `5180` MHz and one 2.4 GHz AP at `2437` MHz) using placeholder BSSIDs (`02:00:00:00:00:01`, `02:00:00:00:00:02`).
