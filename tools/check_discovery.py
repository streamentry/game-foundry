#!/usr/bin/env python3
"""Structural checks for Game Foundry's search-first portfolio. No network or credentials."""
from __future__ import annotations

import argparse
import csv
import json
import re
from datetime import date
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = "docs/keywords/portfolio-intents.csv"


def text(value):
    return isinstance(value, str) and bool(value.strip())


def https(value):
    if not text(value):
        return False
    parsed = urlparse(value)
    return parsed.scheme == "https" and bool(parsed.hostname) and parsed.hostname not in {"example.com", "localhost"}


def valid_date(value):
    try:
        return date.fromisoformat(value) <= date.today()
    except (TypeError, ValueError):
        return False


def limit_errors(data, platform):
    """Validate selected store fields. Locale drafts use flat fields."""
    errors = []
    if platform == "apple":
        apple = data.get("apple", data)
        fields = {"name": 30, "subtitle": 30, "description": 4000, "promotional_text": 170}
        keywords = apple.get("keywords")
        if not text(keywords):
            errors.append("missing Apple keywords")
        elif len(keywords.encode("utf-8")) > 100:
            errors.append("Apple keywords exceed 100 UTF-8 bytes")
        elif any(not p.strip() or p != p.strip() for p in keywords.split(",")):
            errors.append("Apple keywords must be comma-separated without surrounding spaces")
        elif len({p.casefold() for p in keywords.split(",")}) != len(keywords.split(",")):
            errors.append("duplicate Apple keyword phrase")
        required = {"subtitle", "description"} | ({"name"} if "apple" in data else set())
        obj = apple
    else:
        obj = data.get("google_play", data)
        fields = {"title": 30, "short_description": 80, "full_description": 4000} if "google_play" in data else {"short_description": 80, "description": 4000}
        required = set(fields)
    for key, maximum in fields.items():
        val = obj.get(key)
        if key in required and not text(val):
            errors.append("missing " + key)
        elif val is not None and (not isinstance(val, str) or len(val) > maximum):
            errors.append(f"{key} exceeds {maximum} characters or is not text")
    return errors


def inside(root, path):
    if not text(path):
        return None
    target = (root / path).resolve()
    return target if target.is_relative_to(root.resolve()) and target.is_file() else None


def read_record(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError("expected JSON object")
    return data


def validate_manifest(data, slug, root, release=False):
    errors = []
    if data.get("schema_version") != 1 or data.get("game_slug") != slug:
        errors.append("schema_version/game_slug mismatch")
    if data.get("stage") not in {"draft", "reviewed"}:
        errors.append("invalid stage")
    intents = data.get("intents")
    if not isinstance(intents, list) or not intents:
        return errors + ["intents must be a nonempty list"]
    if release:
        for key in ("player_job", "distinctness", "stop_test"):
            if not text(data.get(key)):
                errors.append("missing " + key)
        if data.get("stage") != "reviewed":
            errors.append("manifest is not reviewed")
    for i, row in enumerate(intents):
        label = f"intent[{i}]"
        if not isinstance(row, dict):
            errors.append(label + " must be an object")
            continue
        if row.get("platform") not in {"apple", "google_play"}:
            errors.append(label + " invalid platform")
        if not re.fullmatch(r"[A-Z]{2}", str(row.get("market", ""))):
            errors.append(label + " invalid market")
        if not text(row.get("locale")):
            errors.append(label + " missing locale")
        evidence = row.get("evidence")
        if not isinstance(evidence, dict) or evidence.get("status") not in {"unknown", "outside_coverage", "observed", "measured"}:
            errors.append(label + " invalid evidence status")
            continue
        if evidence["status"] in {"unknown", "outside_coverage"} and evidence.get("value") is not None:
            errors.append(label + " unmeasured intent cannot carry a numeric value")
        if release:
            if not text(row.get("primary_query")):
                errors.append(label + " missing primary query")
            if evidence["status"] != "measured":
                errors.append(label + " demand not measured")
            for field in ("source", "metric", "coverage", "competitor_audit", "gap"):
                if not text(evidence.get(field)):
                    errors.append(label + " missing evidence." + field)
            value = evidence.get("value")
            if isinstance(value, bool) or not isinstance(value, (int, float)) or value <= 0:
                errors.append(label + " missing positive observed demand value")
            if not valid_date(evidence.get("observed_on")):
                errors.append(label + " invalid observation date")
            review = row.get("native_review", {})
            if not isinstance(review, dict) or not text(review.get("reviewer")) or not valid_date(review.get("date")) or not text(review.get("evidence")):
                errors.append(label + " native/market review not evidenced")
            path = inside(root, row.get("metadata_file"))
            if path is None:
                errors.append(label + " metadata file missing or invalid path")
            elif row.get("platform") in {"apple", "google_play"}:
                try:
                    errors.extend(label + " " + e for e in limit_errors(read_record(path), row["platform"]))
                except (ValueError, OSError, AttributeError, TypeError) as exc:
                    errors.append(label + " invalid metadata: " + str(exc))
    if release:
        trace = data.get("claim_trace")
        if not isinstance(trace, list) or not trace or any(not isinstance(row, dict) or not all(text(row.get(k)) for k in ("claim", "build_evidence", "test_evidence")) for row in trace):
            errors.append("missing claim-to-build/test trace")
        web = data.get("web", {})
        if not isinstance(web, dict) or web.get("status") != "reviewed" or not https(web.get("canonical_url")) or not valid_date(web.get("reviewed_on")) or not text(web.get("reviewer")) or not text(web.get("evidence")):
            errors.append("public product/support page review missing")
        measurement = data.get("measurement", {})
        if not isinstance(measurement, dict):
            return errors + ["measurement must be an object"]
        for key in ("d7_min_percent", "min_cohort", "organic_installs_60d"):
            val = measurement.get(key)
            if isinstance(val, bool) or not isinstance(val, (int, float)) or not val > 0 or (key == "d7_min_percent" and val > 100) or (key != "d7_min_percent" and not isinstance(val, int)):
                errors.append("invalid predeclared threshold " + key)
        try:
            date.fromisoformat(measurement.get("review_date"))
        except (ValueError, TypeError):
            errors.append("invalid review_date")
        if not text(measurement.get("attribution_limitations")):
            errors.append("missing attribution limitations")
    return errors


def check(root=ROOT, release=None):
    errors, missing, seen = [], [], {}
    with (root / REGISTRY).open(encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    slugs = [row["game_slug"] for row in rows]
    if len(slugs) != len(set(slugs)):
        errors.append("duplicate game_slug in portfolio registry")
    dirs = {p.name for p in (root / "games").iterdir() if p.is_dir() and not p.name.startswith(".")}
    if set(slugs) != dirs:
        errors.append("registry coverage mismatch: missing=" + str(sorted(dirs - set(slugs))) + " stale=" + str(sorted(set(slugs) - dirs)))
    for row in rows:
        if row["evidence_status"] not in {"hypothesis", "unassigned", "researched"}:
            errors.append(row["game_slug"] + " invalid registry evidence status")
        if row["evidence_status"] == "hypothesis" and not all(text(row.get(k)) for k in ("family", "seed_query", "market", "locale")):
            errors.append(row["game_slug"] + " incomplete research seed")
    if release and release not in dirs:
        errors.append("unknown release game " + release)
    for slug in sorted(dirs):
        path = root / "games" / slug / "docs" / "discovery.json"
        if not path.exists():
            missing.append(slug)
            if slug == release:
                errors.append(slug + " missing discovery manifest")
            continue
        try:
            data = read_record(path)
            errors.extend(slug + ": " + e for e in validate_manifest(data, slug, root, slug == release))
            for intent in data.get("intents", []):
                if not isinstance(intent, dict) or not text(intent.get("primary_query")):
                    continue
                key = tuple(str(intent.get(k, "")).strip().casefold() for k in ("platform", "market", "locale", "primary_query"))
                if key in seen:
                    errors.append(f"duplicate primary intent {key}: {seen[key]} and {slug}; consolidate or reassign")
                else:
                    seen[key] = slug
        except (ValueError, OSError, AttributeError, TypeError) as exc:
            errors.append(slug + ": invalid manifest: " + str(exc))
    return errors, missing


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", metavar="SLUG", help="require reviewed per-title evidence and selected metadata")
    args = parser.parse_args()
    errors, missing = check(release=args.release)
    print(f"Missing discovery manifests (legacy/backfill, not release-ready): {len(missing)}")
    for slug in missing:
        print("  " + slug)
    for err in errors:
        print("ERROR: " + err)
    print("Structural discovery check: " + ("FAIL" if errors else "PASS (not a release approval)"))
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
