#!/usr/bin/env python3
"""Parse FET HTML teacher timetables and sync them to Supabase.

Uses Python standard library only (zero pip installs).

Modes:
  python scripts/import_timetable.py <file.html> --dry-run
  python scripts/import_timetable.py <file.html> --push
  python scripts/import_timetable.py --gmail

Environment variables:
  SUPABASE_URL         e.g. https://<project-ref>.supabase.co
  SUPABASE_SECRET_KEY  Supabase secret API key (sent only in `apikey` header)
  GMAIL_USER           Gmail address (for --gmail mode)
  GMAIL_APP_PASSWORD   Gmail app password (for --gmail mode)
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import email
import html
import imaplib
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

# Optional manual overrides: normalized HTML teacher name -> exact faculty_id.
NAME_ALIASES: dict[str, str] = {}

WEEKDAYS: dict[str, int] = {
    "monday": 0,
    "tuesday": 1,
    "wednesday": 2,
    "thursday": 3,
    "friday": 4,
    "saturday": 5,
    "sunday": 6,
}

WEEK_RANGE_RE = re.compile(
    r"week\s+of\s+"
    r"(\d{1,2})(?:st|nd|rd|th)?\s+([A-Za-z]+)\s+(\d{4})"
    r"\s+to\s+"
    r"(\d{1,2})(?:st|nd|rd|th)?\s+([A-Za-z]+)\s+(\d{4})",
    re.IGNORECASE,
)

SLOT_RE = re.compile(
    r"(\d{1,2})\s*:\s*(\d{2})\s*(AM|PM)\s*[-:]\s*(\d{1,2})\s*:\s*(\d{2})\s*(AM|PM)",
    re.IGNORECASE,
)

TABLE_RE = re.compile(
    r'<table\b[^>]*\bid\s*=\s*["\'](table_\d+)["\'][^>]*>(.*?)</table>',
    re.IGNORECASE | re.DOTALL,
)
CAPTION_RE = re.compile(r"<caption\b[^>]*>(.*?)</caption>", re.IGNORECASE | re.DOTALL)
NAME_SPAN_RE = re.compile(
    r'<span\b[^>]*\bclass\s*=\s*["\'][^"\']*\bname\b[^"\']*["\'][^>]*>(.*?)</span>',
    re.IGNORECASE | re.DOTALL,
)
THEAD_RE = re.compile(r"<thead\b[^>]*>(.*?)</thead>", re.IGNORECASE | re.DOTALL)
TBODY_RE = re.compile(r"<tbody\b[^>]*>(.*?)</tbody>", re.IGNORECASE | re.DOTALL)
TR_RE = re.compile(r"<tr\b[^>]*>(.*?)</tr>", re.IGNORECASE | re.DOTALL)
TH_XAXIS_RE = re.compile(
    r'<th\b[^>]*\bclass\s*=\s*["\'][^"\']*\bxAxis\b[^"\']*["\'][^>]*>(.*?)</th>',
    re.IGNORECASE | re.DOTALL,
)
TH_YAXIS_RE = re.compile(
    r'<th\b[^>]*\bclass\s*=\s*["\'][^"\']*\byAxis\b[^"\']*["\'][^>]*>(.*?)</th>',
    re.IGNORECASE | re.DOTALL,
)
TD_RE = re.compile(r"<td\b([^>]*)>(.*?)</td>", re.IGNORECASE | re.DOTALL)
COLSPAN_RE = re.compile(r'\bcolspan\s*=\s*["\']?(\d+)["\']?', re.IGNORECASE)
BR_RE = re.compile(r"<br\s*/?>", re.IGNORECASE)
COMMENT_RE = re.compile(r"<!--.*?-->", re.DOTALL)
TAG_RE = re.compile(r"<[^>]+>")
NON_CONTENT_RE = re.compile(r"^[-x\s]+$", re.IGNORECASE)
ROOM_RE = re.compile(r"^\s*room\s*(?:no\.?|number|#)?\s*[:\-]\s*(.+?)\s*$", re.IGNORECASE)
PREFIX_RE = re.compile(r"^(?:dr|prof|mr|mrs|ms)\.?\s+", re.IGNORECASE)
PUNCT_RE = re.compile(r"[^\w\s]", re.UNICODE)
WHITESPACE_RE = re.compile(r"\s+")
HYPHEN_SPACE_RE = re.compile(r"\s*-\s*")

STRIP_BLOCK_RE = re.compile(
    r"<(script|style)\b[^>]*>.*?</\1>",
    re.IGNORECASE | re.DOTALL,
)

USER_AGENT = "locopin-timetable-sync/1.0"
PREVIEW_CSV = "timetable_preview.csv"
POST_CHUNK_SIZE = 500


def strip_html(fragment: str) -> str:
    """Remove HTML comments/tags, unescape entities, and collapse whitespace."""
    text = COMMENT_RE.sub("", fragment)
    text = TAG_RE.sub(" ", text)
    text = html.unescape(text)
    return WHITESPACE_RE.sub(" ", text).strip()


def html_to_plain_text(raw_html: str) -> str:
    """Convert an HTML document to plain text (dropping style/script/head tags)."""
    cleaned = COMMENT_RE.sub("", raw_html)
    cleaned = STRIP_BLOCK_RE.sub(" ", cleaned)
    cleaned = TAG_RE.sub(" ", cleaned)
    cleaned = html.unescape(cleaned)
    return WHITESPACE_RE.sub(" ", cleaned).strip()


def _parse_date(day_str: str, month_str: str, year_str: str) -> dt.date:
    day = int(day_str)
    year = int(year_str)
    month_clean = month_str.strip()
    for fmt in ("%B", "%b"):
        try:
            month = dt.datetime.strptime(month_clean, fmt).month
            return dt.date(year, month, day)
        except ValueError:
            continue
    raise ValueError(f"Unrecognized month name: {month_str!r}")


def parse_week_range(raw_html: str) -> tuple[dt.date, dt.date]:
    """Extract (week_start, week_end) from plain HTML text (never stylesheet href)."""
    plain = html_to_plain_text(raw_html)
    match = WEEK_RANGE_RE.search(plain)
    if not match:
        raise ValueError(
            "Could not find 'week of <DD> <Month> <YYYY> to <DD> <Month> <YYYY>' in HTML text."
        )
    d1, m1, y1, d2, m2, y2 = match.groups()
    start = _parse_date(d1, m1, y1)
    end = _parse_date(d2, m2, y2)
    if end < start:
        raise ValueError(f"Parsed week_end ({end}) is before week_start ({start}).")
    return start, end


def _to_24h(hour_str: str, minute_str: str, meridiem: str) -> str:
    hour = int(hour_str)
    minute = int(minute_str)
    mer = meridiem.upper()
    if mer == "AM":
        hour = 0 if hour == 12 else hour
    else:
        hour = 12 if hour == 12 else hour + 12
    return f"{hour:02d}:{minute:02d}:00"


def parse_slot_header(text: str) -> tuple[str, str] | None:
    """Parse a slot header like '2:00PM : 3:00PM' or '4:00PM - 5 :00PM'."""
    match = SLOT_RE.search(text)
    if not match:
        return None
    h1, m1, ap1, h2, m2, ap2 = match.groups()
    return _to_24h(h1, m1, ap1), _to_24h(h2, m2, ap2)


def normalize_room(raw_room: str) -> str:
    """Normalize room codes like 'C- 007' -> 'C-007'."""
    collapsed = WHITESPACE_RE.sub(" ", raw_room).strip()
    return HYPHEN_SPACE_RE.sub("-", collapsed)


def normalize_name(name: str) -> str:
    """Lowercase, strip honorific prefix, remove punctuation, collapse spaces."""
    s = name.strip().lower()
    while True:
        updated = PREFIX_RE.sub("", s, count=1)
        if updated == s:
            break
        s = updated
    s = PUNCT_RE.sub(" ", s)
    return WHITESPACE_RE.sub(" ", s).strip()


def parse_cell_content(cell_html: str) -> tuple[str, str | None] | None:
    """Parse a single timetable cell into (course, room) or None if empty/ignored."""
    cleaned = COMMENT_RE.sub("", cell_html)
    parts = BR_RE.split(cleaned)
    lines: list[str] = []
    for part in parts:
        text = strip_html(part)
        if text:
            lines.append(text)

    if not lines:
        return None

    joined = " ".join(lines).strip()
    if not joined or NON_CONTENT_RE.fullmatch(joined):
        return None

    room: str | None = None
    non_room_lines: list[str] = []
    for line in lines:
        rm = ROOM_RE.match(line)
        if rm:
            room_val = normalize_room(rm.group(1))
            room = room_val if room_val else None
        else:
            non_room_lines.append(line)

    if not non_room_lines:
        return None

    course = non_room_lines[-1].strip()
    if not course or NON_CONTENT_RE.fullmatch(course):
        return None

    return course, room


def parse_timetable_html(raw_html: str) -> tuple[dt.date, dt.date, list[dict[str, Any]]]:
    """Parse all teacher timetable tables in a FET HTML document."""
    week_start, week_end = parse_week_range(raw_html)
    monday = week_start - dt.timedelta(days=week_start.weekday())
    rows: list[dict[str, Any]] = []

    for table_match in TABLE_RE.finditer(raw_html):
        table_html = table_match.group(2)

        caption_match = CAPTION_RE.search(table_html)
        if not caption_match:
            continue
        name_match = NAME_SPAN_RE.search(caption_match.group(1))
        if not name_match:
            continue
        teacher_name = strip_html(name_match.group(1))
        if not teacher_name:
            continue

        thead_match = THEAD_RE.search(table_html)
        if not thead_match:
            continue
        slots: list[tuple[str, str]] = []
        for th_match in TH_XAXIS_RE.finditer(thead_match.group(1)):
            slot_text = strip_html(th_match.group(1))
            parsed_slot = parse_slot_header(slot_text)
            if parsed_slot is not None:
                slots.append(parsed_slot)
        if not slots:
            continue

        tbody_match = TBODY_RE.search(table_html)
        if not tbody_match:
            continue

        for tr_match in TR_RE.finditer(tbody_match.group(1)):
            tr_html = tr_match.group(1)
            day_match = TH_YAXIS_RE.search(tr_html)
            if not day_match:
                continue
            day_name = strip_html(day_match.group(1)).lower()
            day_offset = WEEKDAYS.get(day_name)
            if day_offset is None:
                continue

            event_date = monday + dt.timedelta(days=day_offset)
            if not (week_start <= event_date <= week_end):
                continue

            col_idx = 0
            for td_match in TD_RE.finditer(tr_html):
                attrs, body = td_match.group(1), td_match.group(2)
                colspan_match = COLSPAN_RE.search(attrs)
                colspan = int(colspan_match.group(1)) if colspan_match else 1
                if colspan < 1:
                    colspan = 1

                cell_plain = strip_html(body)
                is_holiday = colspan >= len(slots) and "holiday" in cell_plain.lower()

                if not is_holiday and col_idx < len(slots):
                    parsed_cell = parse_cell_content(body)
                    if parsed_cell is not None:
                        course, room = parsed_cell
                        end_idx = min(col_idx + colspan - 1, len(slots) - 1)
                        rows.append(
                            {
                                "teacher_name": teacher_name,
                                "event_date": event_date.isoformat(),
                                "start_time": slots[col_idx][0],
                                "end_time": slots[end_idx][1],
                                "room": room,
                                "course": course,
                            }
                        )

                col_idx += colspan

    return week_start, week_end, rows


def _get_supabase_env() -> tuple[str, str]:
    url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    key = os.environ.get("SUPABASE_SECRET_KEY", "").strip()
    if not url or not key:
        raise RuntimeError(
            "Missing SUPABASE_URL or SUPABASE_SECRET_KEY environment variable."
        )
    return url, key


def _supabase_request(
    method: str,
    url: str,
    api_key: str,
    body: Any | None = None,
    extra_headers: dict[str, str] | None = None,
) -> Any:
    """Make a Supabase REST call using `apikey` only (never Bearer for sb_secret_)."""
    headers: dict[str, str] = {
        "apikey": api_key,
        "Accept": "application/json",
        "User-Agent": USER_AGENT,
    }
    if extra_headers:
        headers.update(extra_headers)

    data: bytes | None = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"

    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode("utf-8").strip()
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace").strip()
        raise RuntimeError(
            f"Supabase {method} {url} failed with HTTP {exc.code}: {detail}"
        ) from exc


def write_preview_csv(rows: list[dict[str, Any]], path: str = PREVIEW_CSV) -> None:
    fieldnames = ["teacher_name", "event_date", "start_time", "end_time", "room", "course"]
    with open(path, "w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        for row in rows:
            writer.writerow(row)


def run_dry_run(html_path: str) -> int:
    with open(html_path, "r", encoding="utf-8", errors="replace") as fh:
        raw_html = fh.read()
    week_start, week_end, rows = parse_timetable_html(raw_html)
    unique_teachers = sorted({r["teacher_name"] for r in rows})
    write_preview_csv(rows, PREVIEW_CSV)

    print(f"Week range: {week_start.isoformat()} to {week_end.isoformat()}")
    print(f"Total parsed rows: {len(rows)}")
    print(f"Unique teachers: {len(unique_teachers)}")
    print(f"Wrote preview CSV: {PREVIEW_CSV}")
    if rows:
        print("Sample rows:")
        for sample in rows[:5]:
            print(f"  {sample}")
    return 0


def push_parsed_timetable(
    week_start: dt.date,
    week_end: dt.date,
    rows: list[dict[str, Any]],
) -> bool:
    """Replace week rows in faculty_timetable with every parsed timetable row."""
    supabase_url, secret_key = _get_supabase_env()

    unique_teachers = sorted({r["teacher_name"] for r in rows})
    print(f"Week range: {week_start.isoformat()} to {week_end.isoformat()}")
    print(f"Parsed rows: {len(rows)} | Unique teachers: {len(unique_teachers)}")

    if not rows:
        print("ABORTING: 0 parsed rows — existing timetable data was NOT deleted.")
        return False

    payload: list[dict[str, Any]] = []
    for row in rows:
        teacher_norm = normalize_name(row["teacher_name"])
        payload.append(
            {
                "teacher_name": row["teacher_name"],
                "teacher_norm": teacher_norm,
                "faculty_id": NAME_ALIASES.get(teacher_norm),
                "event_date": row["event_date"],
                "start_time": row["start_time"],
                "end_time": row["end_time"],
                "room": row["room"],
                "course": row["course"],
            }
        )

    delete_query = urllib.parse.urlencode(
        [
            ("event_date", f"gte.{week_start.isoformat()}"),
            ("event_date", f"lte.{week_end.isoformat()}"),
        ]
    )
    delete_url = f"{supabase_url}/rest/v1/faculty_timetable?{delete_query}"
    _supabase_request("DELETE", delete_url, secret_key)

    insert_url = f"{supabase_url}/rest/v1/faculty_timetable"
    for start in range(0, len(payload), POST_CHUNK_SIZE):
        chunk = payload[start : start + POST_CHUNK_SIZE]
        _supabase_request(
            "POST",
            insert_url,
            secret_key,
            body=chunk,
            extra_headers={"Prefer": "return=minimal"},
        )

    print(
        f"Uploaded {len(payload)} rows across {len(unique_teachers)} unique teachers "
        f"for {week_start.isoformat()} to {week_end.isoformat()}."
    )
    return True


def run_push(html_path: str) -> int:
    with open(html_path, "r", encoding="utf-8", errors="replace") as fh:
        raw_html = fh.read()
    week_start, week_end, rows = parse_timetable_html(raw_html)
    ok = push_parsed_timetable(week_start, week_end, rows)
    return 0 if ok else 1


def _decode_attachment_text(part: email.message.Message) -> str:
    payload = part.get_payload(decode=True)
    if not payload:
        return ""
    charset = part.get_content_charset() or "utf-8"
    try:
        return payload.decode(charset, errors="replace")
    except LookupError:
        return payload.decode("utf-8", errors="replace")


def run_gmail_sync() -> int:
    gmail_user = os.environ.get("GMAIL_USER", "").strip()
    gmail_password = os.environ.get("GMAIL_APP_PASSWORD", "").strip()
    if not gmail_user or not gmail_password:
        raise RuntimeError(
            "Missing GMAIL_USER or GMAIL_APP_PASSWORD environment variable."
        )

    # Validate Supabase credentials early before reading inbox.
    _get_supabase_env()

    processed = 0
    failed = 0

    with imaplib.IMAP4_SSL("imap.gmail.com", 993) as imap:
        imap.login(gmail_user, gmail_password)
        status, _ = imap.select("INBOX")
        if status != "OK":
            raise RuntimeError("Failed to select Gmail INBOX.")

        status, msg_nums = imap.search(None, "UNSEEN")
        if status != "OK":
            raise RuntimeError("Failed to search UNSEEN Gmail messages.")

        ids = msg_nums[0].split() if msg_nums and msg_nums[0] else []
        # Process oldest-to-newest so revised timetables arriving later win.
        ids.sort(key=lambda raw_id: int(raw_id) if raw_id.isdigit() else 0)
        print(f"Found {len(ids)} UNSEEN message(s).")

        for msg_id in ids:
            status, fetched = imap.fetch(msg_id, "(BODY.PEEK[])")
            if status != "OK" or not fetched:
                continue

            raw_bytes: bytes | None = None
            for item in fetched:
                if isinstance(item, tuple) and len(item) >= 2:
                    raw_bytes = item[1]
                    break
            if not raw_bytes:
                continue

            message = email.message_from_bytes(raw_bytes)
            matching_attachments: list[tuple[str, str]] = []
            for part in message.walk():
                filename = part.get_filename()
                if not filename:
                    continue
                lower_name = filename.lower()
                if not (lower_name.endswith(".html") or lower_name.endswith(".htm")):
                    continue
                content = _decode_attachment_text(part)
                if "timetable for the week of" in content.lower():
                    matching_attachments.append((filename, content))

            if not matching_attachments:
                continue

            msg_all_ok = True
            for filename, content in matching_attachments:
                print(f"Processing attachment: {filename}")
                try:
                    week_start, week_end, rows = parse_timetable_html(content)
                    ok = push_parsed_timetable(week_start, week_end, rows)
                    if ok:
                        processed += 1
                    else:
                        msg_all_ok = False
                        failed += 1
                except Exception as exc:
                    print(f"ERROR processing {filename}: {exc}", file=sys.stderr)
                    msg_all_ok = False
                    failed += 1

            # Mark as \Seen ONLY after all matching attachments uploaded successfully.
            if msg_all_ok:
                imap.store(msg_id, "+FLAGS", r"(\Seen)")
                print(f"Marked message {msg_id.decode(errors='replace')} as \\Seen.")

    print(f"Gmail sync complete. Uploaded: {processed}, Failed: {failed}")
    return 1 if failed > 0 and processed == 0 else 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Parse FET HTML teacher timetables and sync to Supabase."
    )
    parser.add_argument(
        "html_file",
        nargs="?",
        help="Path to the FET HTML timetable file (required for --dry-run / --push).",
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--dry-run",
        action="store_true",
        help="Parse HTML and write timetable_preview.csv without calling Supabase.",
    )
    mode.add_argument(
        "--push",
        action="store_true",
        help="Parse HTML and upload matched rows to Supabase faculty_timetable.",
    )
    mode.add_argument(
        "--gmail",
        action="store_true",
        help="Poll Gmail UNSEEN messages for timetable HTML attachments and push.",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    try:
        if args.gmail:
            return run_gmail_sync()
        if not args.html_file:
            parser.error("html_file is required with --dry-run or --push.")
        if args.dry_run:
            return run_dry_run(args.html_file)
        if args.push:
            return run_push(args.html_file)
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
