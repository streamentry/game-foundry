"""Build and test all three desktop content packs, then publish one local zip."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
NAMES = ("Tidewheel", "LanternQuarry", "PearlDiver")


def run(*args):
    process = subprocess.run([os.environ.get("GODOT", "godot"), "--headless", *args],
                             cwd=ROOT, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=150)
    print(process.stdout, end="", flush=True)
    if process.returncode or "ERROR:" in process.stdout or "FAIL " in process.stdout:
        raise SystemExit(1)
    return process.stdout


def release(destination):
    destination.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        run("--import")
        run("-s", "tests/rules.gd")
        run("-s", "tests/play.gd")
        run("--fixed-fps", "120", "-s", "tests/sweep.gd")
        run("-s", "build_tools/pack.gd", "--", scratch)
        for mode, name in enumerate(NAMES):
            pack = Path(scratch) / (name + ".pck")
            run("--main-pack", pack, "--quit-after", "10")
            result = run("--main-pack", pack, "-s", ROOT / "tests/pack_round.gd", "--", str(mode))
            if "Pack round passed" not in result:
                raise SystemExit(f"Missing packaged round result for {name}")
        archive = destination / "RicochetCove.zip"
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as out:
            out.write(ROOT / "build_tools/Play.txt", "Play.txt")
            for name in NAMES:
                out.write(Path(scratch) / (name + ".pck"), name + ".pck")
        with zipfile.ZipFile(archive) as packed:
            if packed.testzip() is not None:
                raise SystemExit("Archive verification failed")
        print(archive)


if __name__ == "__main__":
    release(Path(sys.argv[1]).resolve())
