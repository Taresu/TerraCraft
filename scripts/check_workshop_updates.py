#!/usr/bin/env python3
"""Checks Steam Workshop updates for 3D Terraria and Steam Achievement Fix.

Uses only the Python standard library so CI runners need no extra dependencies.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timedelta, timezone
import html
import json
from pathlib import Path
import re
import sys
import urllib.parse
import urllib.request

API_URL = "https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/"
CHANGELOG_URL = "https://steamcommunity.com/sharedfiles/filedetails/changelog/{mod_id}"
WATCHED_MODS = (
    ("3856027527", "3D Terraria"),
    ("3021379176", "Steam Achievement Fix"),
)
MAX_NOTES_LEN = 12000
BRT = timezone(timedelta(hours=-3))


def format_ts(epoch: int, tz: timezone) -> str:
    return datetime.fromtimestamp(epoch, tz=tz).strftime("%Y-%m-%d %H:%M")


def fetch_published_details(mod_ids: list[str], timeout: int = 15) -> dict[str, dict]:
    payload = {"itemcount": str(len(mod_ids))}
    for idx, mod_id in enumerate(mod_ids):
        payload[f"publishedfileids[{idx}]"] = mod_id
    data = urllib.parse.urlencode(payload).encode("utf-8")
    req = urllib.request.Request(
        API_URL,
        data=data,
        headers={"User-Agent": "TerraCraft-Workshop-Watcher/1.0"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = json.loads(resp.read().decode("utf-8"))
    items = raw.get("response", {}).get("publishedfiledetails", [])
    return {str(item["publishedfileid"]): item for item in items if item.get("result") == 1}


def extract_latest_changelog(page_html: str) -> str:
    blocks = re.split(
        r'<div class="detailBox workshopAnnouncement noFooter changeLogCtn">',
        page_html,
    )
    if len(blocks) < 2:
        return "_Could not parse changelog notes from Steam Workshop._"
    latest = blocks[1]
    end = latest.find('<div class="commentsLink changeLog">')
    if end != -1:
        latest = latest[:end]
    text = re.sub(r"<br\s*/?>", "\n", latest, flags=re.I)
    text = re.sub(r"</(?:div|p|li|h\d)>", "\n", text, flags=re.I)
    text = html.unescape(re.sub(r"<[^>]+>", "", text))
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    notes = "\n".join(lines)
    if len(notes) > MAX_NOTES_LEN:
        notes = notes[:MAX_NOTES_LEN].rstrip() + "\n\n... _(truncated — see full changelog link)_"
    return notes


def fetch_latest_changelog(mod_id: str, timeout: int = 15) -> str:
    url = CHANGELOG_URL.format(mod_id=mod_id)
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "Mozilla/5.0 (compatible; TerraCraft-Workshop-Watcher/1.0)"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        page_html = resp.read().decode("utf-8", errors="replace")
    return extract_latest_changelog(page_html)


def load_state(state_path: Path) -> dict[str, dict]:
    if not state_path.is_file():
        return {}
    return json.loads(state_path.read_text(encoding="utf-8"))


def save_state(state_path: Path, state: dict[str, dict]) -> None:
    state_path.write_text(json.dumps(state, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Check Steam Workshop updates for TerraCraft mods.")
    parser.add_argument(
        "--state-file",
        type=Path,
        default=Path(".3d-terraria-state.json"),
        help="Path to JSON state file tracking last seen time_updated values.",
    )
    parser.add_argument(
        "--report-out",
        type=Path,
        default=None,
        help="Optional path to write a structured JSON report.",
    )
    parser.add_argument(
        "--write-state",
        action="store_true",
        help="Update the state file when newer timestamps are detected.",
    )
    parser.add_argument(
        "--force-report",
        action="store_true",
        help="Fetch changelog notes even when no newer update exists (never marks changed=true).",
    )
    args = parser.parse_args()

    state = load_state(args.state_file)
    mod_ids = [mod_id for mod_id, _ in WATCHED_MODS]
    try:
        details = fetch_published_details(mod_ids)
    except Exception as exc:
        print(f"Error querying Steam Workshop API: {exc}", file=sys.stderr)
        return 1

    new_state: dict[str, dict] = dict(state)
    updated_mods: list[dict] = []
    report_mods: list[dict] = []

    for mod_id, fallback_title in WATCHED_MODS:
        item = details.get(mod_id)
        if not item:
            print(f"Warning: no valid API entry returned for {mod_id} ({fallback_title}).", file=sys.stderr)
            continue
        title = str(item.get("title") or fallback_title)
        remote_ts = int(item.get("time_updated") or 0)
        old_ts = int(state.get(mod_id, {}).get("time_updated") or 0)
        new_state[mod_id] = {"title": title, "time_updated": max(remote_ts, old_ts)}
        is_newer = remote_ts > old_ts
        print(
            f"[{mod_id}] {title}: saved={old_ts} ({format_ts(old_ts, timezone.utc) if old_ts else 'none'} UTC) "
            f"| workshop={remote_ts} ({format_ts(remote_ts, timezone.utc)} UTC) | newer={is_newer}"
        )
        if is_newer or args.force_report:
            changelog_url = CHANGELOG_URL.format(mod_id=mod_id)
            try:
                notes = fetch_latest_changelog(mod_id)
            except Exception as exc:
                notes = f"_Failed to fetch changelog page: {exc}_"
            entry = {
                "id": mod_id,
                "title": title,
                "old_time": old_ts,
                "new_time": remote_ts,
                "date_utc": format_ts(remote_ts, timezone.utc) + " UTC",
                "date_brt": format_ts(remote_ts, BRT) + " BRT",
                "changelog_url": changelog_url,
                "notes": notes,
            }
            report_mods.append(entry)
            if is_newer:
                updated_mods.append(entry)

    changed = bool(updated_mods)
    if args.write_state and changed:
        save_state(args.state_file, new_state)
        print(f"Updated state file: {args.state_file}")

    report = {
        "changed": changed,
        "updated_mods": updated_mods,
        "report_mods": report_mods,
        "state": new_state,
    }
    if args.report_out is not None:
        args.report_out.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
