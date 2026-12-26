"""Build independent content packs and exercise the packaged scenes."""
import os
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GAMES = ['rain-garden','stone-passage','porcelain-studio']


def run(folder,*args):
    p = subprocess.run([os.getenv("GODOT","godot"),"--headless","--fixed-fps","120",*args],
                       cwd=folder,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                       timeout=180,text=True)
    print(p.stdout,flush=True)
    if p.returncode or "ERROR:" in p.stdout or "FAIL " in p.stdout:
        raise SystemExit(1)
    return p.stdout


def build(output):
    output.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        for slug in GAMES:
            game = ROOT / "games" / slug
            dest = Path(scratch) / (slug.title().replace("-","")+".pck")
            run(game,"--import")
            run(game,"-s",HERE/"pack.gd","--",dest)
            run(scratch,"--main-pack",dest,"--quit-after","5")
            log = run(scratch,"--main-pack",dest,"-s",game/"tests/check.gd","--","packed")
            if "Packaged icon check:" not in log or "24 clears, 0 failures" not in log or "3000 randomized taps" not in log:
                raise SystemExit("Missing test evidence")
        zipname=output/"GardenStonePorcelain.zip"
        with ZipFile(zipname,"w",ZIP_DEFLATED) as z:
            for p in sorted(Path(scratch).glob("*.pck")):
                z.write(p,p.name)
            z.write(HERE/"Play.txt","Play.txt")
        with ZipFile(zipname) as z:
            if z.testzip() or len(z.namelist())!=4:
                raise SystemExit("Invalid archive")
        print(zipname)


if __name__=="__main__":
    build(Path(sys.argv[1]).resolve())
