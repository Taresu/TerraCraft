#!/usr/bin/env python3
"""Checks Steam Workshop updates for 3D Terraria and Steam Achievement Fix.

Uses only the Python standard library so CI runners need no extra dependencies.
All remote Steam Workshop content is treated as untrusted data and sanitized
before being logged, written to JSON, or embedded in GitHub Issues.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timedelta, timezone
import html
import json
from pathlib import Path
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

API_URL = "https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/"
CHANGELOG_URL = "https://steamcommunity.com/sharedfiles/filedetails/changelog/{mod_id}"
ALLOWED_HOSTS = frozenset({"api.steampowered.com", "steamcommunity.com"})
WATCHED_MODS = (
    ("3856027527", "3D Terraria"),
    ("3021379176", "Steam Achievement Fix"),
)
MAX_API_BYTES = 262_144
MAX_HTML_BYTES = 2_097_152
MAX_NOTES_LEN = 12_000
BRT = timezone(timedelta(hours=-3))

_ANSI_RE = re.compile(r"\x1b\[[0-9;?]*[ -/]*[@-~]")
_BIDI_ZERO_WIDTH_RE = re.compile(r"[\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff\u00ad]")
_CONTROL_RE = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f]")
_BACKTICK_RUN_RE = re.compile(r"`{3,}")
_TILDE_RUN_RE = re.compile(r"~{3,}")


class _SafeRedirectHandler(urllib.request.HTTPRedirectHandler):
    """Rejects HTTP downgrades and redirects outside the Steam allowlist."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        parsed = urllib.parse.urlparse(newurl)
        host = (parsed.hostname or "").lower()
        if parsed.scheme != "https" or host not in ALLOWED_HOSTS:
            raise urllib.error.HTTPError(
                newurl,
                code,
                f"Blocked unsafe redirect to {parsed.scheme}://{host}",
                headers,
                fp,
            )
        return super().redirect_request(req, fp, code, msg, headers, newurl)


_OPENER = urllib.request.build_opener(_SafeRedirectHandler)


def sanitize_untrusted_text(text: str) -> str:
    """Removes terminal/Unicode spoofing chars and neutralizes Markdown fences."""
    cleaned = _ANSI_RE.sub("", text)
    cleaned = _BIDI_ZERO_WIDTH_RE.sub("", cleaned)
    cleaned = _CONTROL_RE.sub("", cleaned)
    # Prevent breaking out of triple-backtick / tilde fenced code blocks in GitHub Issues.
    cleaned = _BACKTICK_RUN_RE.sub(lambda m: " ".join("`" for _ in m.group(0)), cleaned)
    cleaned = _TILDE_RUN_RE.sub(lambda m: " ".join("~" for _ in m.group(0)), cleaned)
    return cleaned


def _read_bounded(resp, max_bytes: int) -> bytes:
    data = resp.read(max_bytes + 1)
    if len(data) > max_bytes:
        raise ValueError(f"Response exceeded {max_bytes} bytes limit")
    return data


def _validate_mod_id(mod_id: str) -> str:
    allowed = {mid for mid, _ in WATCHED_MODS}
    if not re.fullmatch(r"\d+", mod_id) or mod_id not in allowed:
        raise ValueError(f"Disallowed Workshop mod ID: {mod_id}")
    return mod_id


def format_ts(epoch: int, tz: timezone) -> str:
    return datetime.fromtimestamp(epoch, tz=tz).strftime("%Y-%m-%d %H:%M")


def fetch_published_details(mod_ids: list[str], timeout: int = 15) -> dict[str, dict]:
    safe_ids = [_validate_mod_id(mod_id) for mod_id in mod_ids]
    payload = {"itemcount": str(len(safe_ids))}
    for idx, mod_id in enumerate(safe_ids):
        payload[f"publishedfileids[{idx}]"] = mod_id
    data = urllib.parse.urlencode(payload).encode("utf-8")
    req = urllib.request.Request(
        API_URL,
        data=data,
        headers={"User-Agent": "TerraCraft-Workshop-Watcher/1.0"},
        method="POST",
    )
    with _OPENER.open(req, timeout=timeout) as resp:
        raw = json.loads(_read_bounded(resp, MAX_API_BYTES).decode("utf-8"))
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
    text = sanitize_untrusted_text(text)
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    notes = "\n".join(lines)
    if len(notes) > MAX_NOTES_LEN:
        notes = notes[:MAX_NOTES_LEN].rstrip() + "\n\n... _(truncated — see full changelog link)_"
    return notes


def fetch_latest_changelog(mod_id: str, timeout: int = 15) -> str:
    safe_id = _validate_mod_id(mod_id)
    url = CHANGELOG_URL.format(mod_id=safe_id)
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "Mozilla/5.0 (compatible; TerraCraft-Workshop-Watcher/1.0)"},
    )
    with _OPENER.open(req, timeout=timeout) as resp:
        page_html = _read_bounded(resp, MAX_HTML_BYTES).decode("utf-8", errors="replace")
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

    for mod_id, allowlisted_title in WATCHED_MODS:
        item = details.get(mod_id)
        if not item:
            print(f"Warning: no valid API entry returned for {mod_id} ({allowlisted_title}).", file=sys.stderr)
            continue
        # Always use the local allowlisted title — never propagate untrusted remote titles
        # into commit messages, Issue titles, or Markdown headings.
        title = allowlisted_title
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
                notes = f"_Failed to fetch changelog page: {sanitize_untrusted_text(str(exc))}_"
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
