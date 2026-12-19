#!/usr/bin/env python3
"""Write (or remove) the build-time telemetry config for Godot games.

Usage: TELEMETRY_ENDPOINT=https://telemetry.runlumi.app TELEMETRY_KEY=<ingestion key> [TELEMETRY_KID=v1] \\
           python3 tools/telemetry_config.py <slug> [<slug> ...] | --all  [--environment production] [--app id]
       python3 tools/telemetry_config.py <slug> ... | --all --remove
       python3 tools/telemetry_config.py --verify-env [--require]

Release builds (tools/store_catalog/build_all.sh) call this before exporting and --remove after. In CI the
values come from the GitHub Actions secrets of the same names; locally from the same environment variables
or from an existing games/<slug>/telemetry.cfg, which is git-ignored and must never be committed.

  TELEMETRY_ENDPOINT  base URL of the service, https only, e.g. https://telemetry.runlumi.app (a full
                      .../v1/ingest URL is accepted and trimmed; the client appends /v1/ingest)
  TELEMETRY_KEY       the shared client ingestion key: 32 random bytes as base64url, no padding (43 chars).
                      Never the operator/admin token.
  TELEMETRY_KID       key id the service maps to that key, 1-32 of A-Z a-z 0-9 _ -; default v1
The older names FOUNDRY_TELEMETRY_ENDPOINT / _KEY / _KID are still read when the new ones are unset.

The app id is the game's Android package name (else iOS bundle id), lowercase: one stable id per game.
The key is read from the environment and never printed. Without telemetry.cfg the game's telemetry is a
silent no-op, so a build without config sends nothing and stores nothing.
"""
from __future__ import annotations

import base64
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP_RE = re.compile(r"^[a-z0-9][a-z0-9._-]{0,127}$")
KID_RE = re.compile(r"^[A-Za-z0-9_-]{1,32}$")
ENVIRONMENTS = ("production", "staging", "development")
INGEST_PATH = "/v1/ingest"


class ConfigError(Exception):
    pass


def env_value(env: dict[str, str], name: str) -> str:
    return (env.get(f"TELEMETRY_{name}") or env.get(f"FOUNDRY_TELEMETRY_{name}") or "").strip()


def normalize_endpoint(endpoint: str) -> str:
    endpoint = endpoint.strip().rstrip("/")
    if endpoint.endswith(INGEST_PATH):
        endpoint = endpoint[: -len(INGEST_PATH)]
    return endpoint


def app_id_from_presets(game: Path) -> str:
    presets = game / "export_presets.cfg"
    if not presets.exists():
        raise ConfigError(f"{presets.relative_to(ROOT) if presets.is_relative_to(ROOT) else presets} not found; pass --app")
    text = presets.read_text()
    for key in ("package/unique_name", "application/bundle_identifier"):
        m = re.search(rf'^{re.escape(key)}="([^"]+)"', text, re.M)
        if m and m.group(1).strip():
            return m.group(1).strip().lower()
    raise ConfigError("no package/unique_name or bundle_identifier in export_presets.cfg; pass --app")


def validate_credentials(endpoint: str, key: str, kid: str) -> None:
    if not re.fullmatch(r"https://[A-Za-z0-9.-]+(:\d+)?(/[A-Za-z0-9._~/-]*)?", endpoint or ""):
        raise ConfigError("endpoint must be an https:// base URL such as https://telemetry.runlumi.app")
    if not KID_RE.match(kid):
        raise ConfigError("kid must be 1-32 characters of A-Z a-z 0-9 _ -")
    if not re.fullmatch(r"[A-Za-z0-9_-]+", key or ""):
        raise ConfigError("key must be a base64url string (A-Z a-z 0-9 - _, no padding)")
    try:
        raw = base64.urlsafe_b64decode(key + "=" * (-len(key) % 4))
    except ValueError as err:
        raise ConfigError("key is not valid base64url") from err
    if len(raw) != 32:
        raise ConfigError("key must decode to exactly 32 bytes (AES-256)")


def validate(endpoint: str, key: str, kid: str, app: str, environment: str) -> None:
    validate_credentials(endpoint, key, kid)
    if not APP_RE.match(app):
        raise ConfigError("app id must be lowercase [a-z0-9._-], starting with a letter or digit")
    if environment not in ENVIRONMENTS:
        raise ConfigError("environment must be one of " + ", ".join(ENVIRONMENTS))


def credentials(env: dict[str, str]) -> tuple[str, str, str]:
    endpoint = normalize_endpoint(env_value(env, "ENDPOINT"))
    key = env_value(env, "KEY")
    kid = env_value(env, "KID") or "v1"
    if not endpoint or not key:
        raise ConfigError("set TELEMETRY_ENDPOINT and TELEMETRY_KEY in the environment")
    validate_credentials(endpoint, key, kid)
    return endpoint, key, kid


def render(endpoint: str, key: str, kid: str, app: str, environment: str) -> str:
    return (
        "; Build-time telemetry config. Git-ignored. Never commit, never print, delete after export.\n"
        "[telemetry]\n"
        f'endpoint="{endpoint}"\nkey="{key}"\nkid="{kid}"\napp="{app}"\nenvironment="{environment}"\n'
    )


def write(game: Path, env: dict[str, str], kid: str | None, environment: str, app: str | None) -> Path:
    endpoint, key, env_kid = credentials(env)
    kid = kid or env_kid
    app = (app or app_id_from_presets(game)).lower()
    validate(endpoint, key, kid, app, environment)
    out = game / "telemetry.cfg"
    out.write_text(render(endpoint, key, kid, app, environment))
    out.chmod(0o600)
    return out


def store_games() -> list[str]:
    """Godot games that have native export presets (the ones that ship to the stores)."""
    return sorted(p.parent.name for p in (ROOT / "games").glob("*/export_presets.cfg")
                  if (p.parent / "project.godot").exists() and 'platform="Android"' in p.read_text())


def verify_env(env: dict[str, str], require: bool) -> int:
    if not env_value(env, "ENDPOINT") and not env_value(env, "KEY"):
        msg = "telemetry secrets are not set: release builds would ship without telemetry"
        print(("error: " if require else "warning: ") + msg)
        return 1 if require else 0
    try:
        endpoint, _key, kid = credentials(env)
    except ConfigError as err:
        print(f"error: {err}")
        return 1
    print(f"telemetry config ok: endpoint {endpoint}, kid {kid}, key valid (not shown)")
    return 0


def main(argv: list[str]) -> int:
    flags: dict[str, str] = {}
    rest: list[str] = []
    it = iter(argv)
    for a in it:
        if a in ("--kid", "--environment", "--app"):
            flags[a] = next(it, "")
        else:
            rest.append(a)
    if "--verify-env" in rest:
        return verify_env(dict(os.environ), "--require" in rest)
    slugs = store_games() if "--all" in rest else [a for a in rest if not a.startswith("--")]
    if not slugs or ("--app" in flags and len(slugs) != 1):
        print(__doc__)
        return 2
    failed = 0
    for slug in slugs:
        game = ROOT / "games" / slug
        if not (game / "project.godot").exists():
            print(f"{slug}: no project.godot")
            failed += 1
            continue
        if "--remove" in rest:
            (game / "telemetry.cfg").unlink(missing_ok=True)
            print(f"removed games/{slug}/telemetry.cfg")
            continue
        try:
            out = write(game, dict(os.environ), flags.get("--kid"), flags.get("--environment", "production"), flags.get("--app"))
        except ConfigError as err:
            print(f"{slug}: error: {err}")
            failed += 1
            continue
        print(f"wrote {out.relative_to(ROOT)} (key not shown)")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
