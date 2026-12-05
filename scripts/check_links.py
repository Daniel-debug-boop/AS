#!/usr/bin/env python3
"""Resolve every https URL in manifests/ and report the ones that are dead.

Scans the structured URL fields (`url`, `api_docs_url`, `homepage`, `endpoints[]`)
and any https URL that appears inside `agent_instructions`, `example_request`,
`notes`, and `optimization_steps[].command`, substitutes documented templates
({uid}, {asset_id}, {assetId}, {query}, {page}), then probes each unique URL.

Classification
--------------
OK       2xx / 3xx                the URL resolves
REFUSED  400, 401, 403, 405, 406, 415, 422, 429
                                  the host answered and rejected this request
                                  (missing parameters, session or rate limit)
SERVER   5xx                      reachable, upstream is unhealthy right now
NET      000                      DNS or connect failure from this machine
DEAD     404, 410, other 4xx      the URL does not exist
TEM template                      documented {placeholder}; not probed

Exit status is 1 when anything is DEAD, or when --strict is set and anything is
not OK. REFUSED / SERVER / NET are reported but do not fail the run, because
none of them prove the URL is wrong.

Usage
-----
    python3 scripts/check_links.py
    python3 scripts/check_links.py --strict --json
    python3 scripts/check_links.py --only-urls   # skip inline prose URLs
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_MANIFEST_DIR = REPO_ROOT / "manifests"

TEMPLATES = {
    "{uid}": "00000000000000000000000000000000",
    "{asset_id}": "asphalt_02",
    "{assetId}": "Asphalt012",
    "{query}": "door",
    "{page}": "1",
}

URL_RE = re.compile(r"https://[^\s'\"<>)|\\]+")
STRUCTURED_FIELDS = ("url", "api_docs_url", "homepage")
PROSE_FIELDS = ("agent_instructions", "example_request", "notes")

OK, REFUSED, SERVER, NET, DEAD = "OK", "REFUSED", "SERVER", "NET", "DEAD"
REFUSED_CODES = {400, 401, 403, 405, 406, 415, 422, 429}


def classify(status: int) -> str:
    if status == 0:
        return NET
    if 200 <= status < 400:
        return OK
    if status in REFUSED_CODES:
        return REFUSED
    if 500 <= status < 600:
        return SERVER
    return DEAD


def collect(manifest_dir: Path, include_prose: bool) -> tuple[dict[str, set[str]], dict[str, set[str]]]:
    """Return (probeable URLs, templated URLs), each mapped to where it appears."""
    found: dict[str, set[str]] = {}
    templated: dict[str, set[str]] = {}

    def add(raw: str, where: str) -> None:
        url = raw.rstrip(".,;:")
        if any(token in url for token in TEMPLATES) or "{" in url:
            templated.setdefault(url, set()).add(where)
            return
        found.setdefault(url, set()).add(where)

    for path in sorted(manifest_dir.glob("*.json")):
        doc = json.loads(path.read_text(encoding="utf-8"))
        for entry in doc.get("entries", []):
            eid = entry.get("id", "?")
            for field in STRUCTURED_FIELDS:
                value = entry.get(field)
                if isinstance(value, str):
                    add(value, f"{path.name}:{eid}:{field}")
            for value in entry.get("endpoints") or []:
                if isinstance(value, str):
                    add(value, f"{path.name}:{eid}:endpoints")
            for step in entry.get("optimization_steps") or []:
                for token in URL_RE.findall(str(step.get("command", ""))):
                    add(token, f"{path.name}:{eid}:optimization_steps")
            if include_prose:
                for field in PROSE_FIELDS:
                    for token in URL_RE.findall(str(entry.get(field, ""))):
                        add(token, f"{path.name}:{eid}:{field}")

    return found, templated


def probe(url: str, timeout: float) -> tuple[str, int, str]:
    request = urllib.request.Request(
        url,
        method="GET",
        headers={
            "User-Agent": "open-world-manifest-linkcheck/1.0 (+https://github.com/Daniel-debug-boop/AS)",
            "Accept": "*/*",
            "Range": "bytes=0-2048",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return url, response.status, ""
    except urllib.error.HTTPError as exc:
        return url, exc.code, str(exc.reason)
    except urllib.error.URLError as exc:
        return url, 0, str(exc.reason)
    except OSError as exc:  # timeouts, resets, DNS
        return url, 0, str(exc)


def main() -> int:
    parser = argparse.ArgumentParser(description="Check that every manifest URL resolves.")
    parser.add_argument("--manifest-dir", default=str(DEFAULT_MANIFEST_DIR))
    parser.add_argument("--timeout", type=float, default=20.0, help="seconds per request")
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--strict", action="store_true", help="fail on anything that is not OK")
    parser.add_argument("--only-urls", action="store_true", help="skip URLs written inside prose")
    parser.add_argument("--json", action="store_true", help="machine-readable report")
    args = parser.parse_args()

    manifest_dir = Path(args.manifest_dir).resolve()
    if not manifest_dir.is_dir():
        sys.stderr.write(f"ERROR: manifest directory not found: {manifest_dir}\n")
        return 2

    found, templated = collect(manifest_dir, include_prose=not args.only_urls)
    if not found:
        sys.stderr.write("ERROR: no URLs found to check\n")
        return 2

    urls = sorted(found)
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        results = list(pool.map(lambda u: probe(u, args.timeout), urls))

    rows = []
    for url, status, detail in results:
        rows.append(
            {
                "url": url,
                "status": status,
                "state": classify(status),
                "detail": detail,
                "referenced_by": sorted(found[url]),
            }
        )

    dead = [r for r in rows if r["state"] == DEAD]
    other = [r for r in rows if r["state"] not in (OK, DEAD)]

    if args.json:
        print(json.dumps({"count": len(rows), "dead": dead, "unverified": other,
                          "templated": sorted(templated)}, indent=2))
    else:
        order = {OK: 0, REFUSED: 1, SERVER: 2, NET: 3, DEAD: 4}
        for row in sorted(rows, key=lambda r: (order[r["state"]], r["url"])):
            print(f"{row['state']:<7} {row['status']:>3}  {row['url']}")
            if row["state"] != OK:
                print(f"             <- {row['referenced_by'][0]}")
        for url in sorted(templated):
            print(f"TEMPLATE     -  {url}")
        print(f"\n  urls checked: {len(rows)}   ok: {len(rows) - len(dead) - len(other)}   "
              f"unverified: {len(other)}   templated: {len(templated)}   dead: {len(dead)}")

    if dead:
        print(f"\nFAILED: {len(dead)} dead URL(s). Fix or remove them before shipping.\n")
        for row in dead:
            print(f"  DEAD  {row['status']}  {row['url']}  ({', '.join(row['referenced_by'][:3])})")
        return 1
    if other and args.strict:
        print(f"\nFAILED (--strict): {len(other)} URL(s) could not be verified.\n")
        return 1
    print("\nOK: no dead URLs.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
