#!/usr/bin/env python3
"""Write (or remove) the build-time telemetry config for one Godot game.

Usage: FOUNDRY_TELEMETRY_ENDPOINT=https://... FOUNDRY_TELEMETRY_KEY=<ingestion key> \\
           python3 tools/telemetry_config.py <slug> [--kid v1] [--environment production] [--app id]
       python3 tools/telemetry_config.py <slug> --remove

Writes games/<slug>/telemetry.cfg, which is git-ignored and must never be committed. The key is the
shared client ingestion key (not the operator token). It is read from the environment, never printed.
The app id comes from export_presets.cfg (Android package name, else iOS bundle id), lowercase, unless
--app overrides it on purpose. Delete the file after exporting (use --remove). Without this file the
game's telemetry node is a silent no-op.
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


class ConfigError(Exception):
    pass


def app_id_from_presets(game: Path) -> str:
    presets = game / "export_presets.cfg"
    if not presets.exists():
        raise ConfigError(f"{presets} not found; pass --app")
    text = presets.read_text()
    for key in ("package/unique_name", "application/bundle_identifier"):
        m = re.search(rf'^{re.escape(key)}="([^"]+)"', text, re.M)
        if m and m.group(1).strip():
            return m.group(1).strip().lower()
    raise ConfigError("no package/unique_name or bundle_identifier in export_presets.cfg; pass --app")


def validate(endpoint: str, key: str, kid: str, app: str, environment: str) -> None:
    if not endpoint.startswith("https://") or " " in endpoint or '"' in endpoint:
        raise ConfigError("endpoint must be an https:// URL")
    if not KID_RE.match(kid):
        raise ConfigError("kid must be 1-32 characters of A-Z a-z 0-9 _ -")
    if not re.fullmatch(r"[A-Za-z0-9_-]+", key or ""):
        raise ConfigError("key must be a base64url string")
    try:
        raw = base64.urlsafe_b64decode(key + "=" * (-len(key) % 4))
    except ValueError as err:
        raise ConfigError("key is not valid base64url") from err
    if len(raw) != 32:
        raise ConfigError("key must decode to exactly 32 bytes (AES-256)")
    if not APP_RE.match(app):
        raise ConfigError("app id must be lowercase [a-z0-9._-], starting with a letter or digit")
    if environment not in ENVIRONMENTS:
        raise ConfigError("environment must be one of " + ", ".join(ENVIRONMENTS))


def render(endpoint: str, key: str, kid: str, app: str, environment: str) -> str:
    return (
        "; Build-time telemetry config. Git-ignored. Never commit, never print, delete after export.\n"
        "[telemetry]\n"
        f'endpoint="{endpoint}"\nkey="{key}"\nkid="{kid}"\napp="{app}"\nenvironment="{environment}"\n'
    )


def write(game: Path, env: dict[str, str], kid: str, environment: str, app: str | None) -> Path:
    endpoint = env.get("FOUNDRY_TELEMETRY_ENDPOINT", "")
    key = env.get("FOUNDRY_TELEMETRY_KEY", "")
    if not endpoint or not key:
        raise ConfigError("set FOUNDRY_TELEMETRY_ENDPOINT and FOUNDRY_TELEMETRY_KEY in the environment")
    app = (app or app_id_from_presets(game)).lower()
    validate(endpoint, key, kid, app, environment)
    out = game / "telemetry.cfg"
    out.write_text(render(endpoint, key, kid, app, environment))
    out.chmod(0o600)
    return out


def main(argv: list[str]) -> int:
    args = [a for a in argv if not a.startswith("--")]
    flags = {}
    it = iter(argv)
    for a in it:
        if a in ("--kid", "--environment", "--app"):
            flags[a] = next(it, "")
    slugs = [a for a in args if a not in flags.values()]
    if len(slugs) != 1:
        print(__doc__)
        return 2
    game = ROOT / "games" / slugs[0]
    if not (game / "project.godot").exists():
        print(f"{slugs[0]}: no project.godot")
        return 2
    if "--remove" in argv:
        (game / "telemetry.cfg").unlink(missing_ok=True)
        print(f"removed games/{slugs[0]}/telemetry.cfg")
        return 0
    try:
        out = write(game, dict(os.environ), flags.get("--kid", "v1"), flags.get("--environment", "production"), flags.get("--app"))
    except ConfigError as err:
        print(f"error: {err}")
        return 1
    print(f"wrote {out.relative_to(ROOT)} (key not shown). Include it in the export preset's include_filter, "
          "set permissions/internet=true for Android, export, then run with --remove.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
