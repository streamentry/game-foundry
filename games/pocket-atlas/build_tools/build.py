"""Build and test each Pocket Atlas game in its own isolated Godot content pack."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED

ROOT=Path(__file__).resolve().parents[1]
GODOT=os.getenv("GODOT","godot")
TITLES=json.loads(re.search(r"const GAMES = (.*)",(ROOT/"scripts/start.gd").read_text()).group(1))


def run(cwd,home,*args):
    job=subprocess.run([GODOT,"--headless","--fixed-fps","120",*args],
                       cwd=cwd,env=dict(os.environ,XDG_DATA_HOME=str(home)),
                       stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=180)
    if job.returncode or any(mark in job.stdout for mark in ("ERROR:", "FAIL ", "SCRIPT ERROR")):
        raise RuntimeError(job.stdout)
    return job.stdout


def build(dest):
    dest.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        path=Path(temp)
        run(ROOT,path,"--import")
        run(ROOT,path,"-s","build_tools/pack.gd","--",path)
        assert len(TITLES)==len(list(path.glob("*.pck")))==17
        for n,title in enumerate(TITLES,4):
            pack=path/(title.replace(" ","")+".pck")
            run(path,path,"--main-pack",pack,"--quit-after","6")
            result=run(path,path,"--main-pack",pack,"-s",ROOT/"tests/rounds.gd","--",str(n),"pack")
            if "12 stages / 0 failures" not in result:
                raise RuntimeError(result)
            print(result.strip().splitlines()[-1],flush=True)
        with ZipFile(dest/"PocketAtlas.zip","w",ZIP_DEFLATED) as z:
            for pack in sorted(path.glob("*.pck")):
                z.write(pack,pack.name)
            z.write(ROOT/"README.md","PocketAtlas.md")


if __name__=="__main__":
    build(Path(sys.argv[1]).resolve())
