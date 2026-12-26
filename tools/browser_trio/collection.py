"""Build the original twenty browser-inspired games, then launch every archived PCK."""
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / "games/pocket-atlas"
GODOT = os.environ.get("GODOT", "godot")


def assemble(first, others, output):
    names = []
    with TemporaryDirectory() as work:
        tmp = Path(work)
        archive = tmp / "Foundry20.zip"
        with ZipFile(archive, "w", ZIP_DEFLATED) as dest:
            for path, count in [(first, 3), (others, 17)]:
                with ZipFile(path) as src:
                    packs = [p for p in src.namelist() if p.endswith(".pck")]
                    if len(packs) != count or any(Path(p).name != p for p in packs):
                        raise ValueError(path)
                    for name in packs:
                        names.append(name)
                        dest.writestr(name, src.read(name))
            if len(set(names)) != 20:
                raise ValueError("Duplicate filenames")
            guide = """GAME FOUNDRY   /   20 OFFLINE GAMES

Extract this folder and use Godot 4.8 Standard for desktop.
https://godotengine.org/download/

Open a terminal in the extracted folder. Run ONE line below to play.
If godot is not on PATH, use the full path to the executable instead.
For example, on macOS with Godot in Applications:
/Applications/Godot.app/Contents/MacOS/Godot --main-pack RainGarden.pck

"""
            guide += "\n".join(f"godot --main-pack {name}" for name in names)
            guide += """

Use ? for instructions and pause for options. Each game saves progress locally.
Stage counts: 24 for each of the first three games, 12 for each of the others.
The accompanying guides cover the controls and rules.
These are English desktop playtests. No account or server is needed.
"""
            dest.writestr("START-HERE.txt", guide)
            dest.write(ROOT / "tools/browser_trio/Play.txt", "First-three.txt")
            dest.write(ATLAS / "DESIGN.md", "Other-seventeen.md")
        with ZipFile(archive) as src:
            if src.testzip():
                raise RuntimeError("Bad ZIP member")
            src.extractall(tmp / "games")
        for name in names:
            result = subprocess.run([GODOT, "--headless", "--main-pack", name, "--quit-after", "10"],
                                    cwd=tmp / "games", env=dict(os.environ, XDG_DATA_HOME=str(tmp / "user")),
                                    capture_output=True, text=True, timeout=60)
            if result.returncode or "ERROR:" in result.stdout+result.stderr:
                raise RuntimeError((name, result.stdout, result.stderr))
            print("Launched", name, flush=True)
        output.mkdir(parents=True, exist_ok=True)
        (output / archive.name).write_bytes(archive.read_bytes())


if __name__ == "__main__":
    target = Path(sys.argv[1]).resolve()
    with TemporaryDirectory() as scratch:
        for builder in [ROOT / "tools/browser_trio/build.py", ATLAS / "build_tools/build.py"]:
            subprocess.run([sys.executable, builder, scratch], check=True)
        assemble(Path(scratch)/"GardenStonePorcelain.zip", Path(scratch)/"PocketAtlas.zip", target)
