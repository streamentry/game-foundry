"""Isolated debug builds for the four Foundry 20 hosts. Never sign for distribution."""
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
GAMES = ("rain-garden", "stone-passage", "porcelain-studio", "pocket-atlas")
GODOT = os.getenv("GODOT", "godot")


def run(*args, cwd=None):
    result = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, check=False, timeout=600)
    if result.returncode or "ERROR:" in result.stdout or "FAIL " in result.stdout:
        raise RuntimeError(result.stdout[-5000:])
    return result.stdout


def configure_android(tmp):
    sdk = Path(os.environ["ANDROID_HOME"])
    java = Path(os.environ["JAVA_HOME"])
    store = tmp / "debug.keystore"
    run(java/"bin/keytool", "-genkeypair", "-keystore", store, "-storepass", "android",
        "-alias", "androiddebugkey", "-keypass", "android", "-keyalg", "RSA",
        "-dname", "CN=Android Debug,O=Android,C=US", "-validity", "365")
    cfg = tmp / "config" / "godot"
    cfg.mkdir(parents=True)
    os.environ["XDG_CONFIG_HOME"] = str(cfg.parent)
    version = ".".join(run(GODOT, "--version").strip().split(".")[:2])
    settings = cfg / ("editor_settings-" + version + ".tres")
    settings.write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
        f'export/android/android_sdk_path = "{sdk}"\n'
        f'export/android/java_sdk_path = "{java}"\n'
        f'export/android/debug_keystore = "{store}"\n'
        'export/android/debug_keystore_user = "androiddebugkey"\n'
        'export/android/debug_keystore_pass = "android"\n')
    return sorted((sdk/"build-tools").glob("*/apksigner"))[-1]


def build(platform, dest):
    if platform not in ("Android", "iOS"):
        raise ValueError(platform)
    dest.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        if platform == "Android":
            signer = configure_android(work)
        for slug in GAMES:
            print(f"Checking {slug} on {platform}", flush=True)
            game = work / slug
            shutil.copytree(ROOT/"games"/slug, game, ignore=shutil.ignore_patterns(
                ".godot", "*.import", "telemetry.cfg", "*.keystore", "android", "ios"))
            presets = game/"export_presets.cfg"
            contents = presets.read_text()
            if platform == "Android":
                contents = contents.replace("gradle_build/use_gradle_build=true",
                                            "gradle_build/use_gradle_build=false")
                contents = contents.replace("gradle_build/export_format=1","gradle_build/export_format=0")
                contents = contents.replace('gradle_build/target_sdk="36"', 'gradle_build/target_sdk=""')
                contents = contents.replace("architectures/x86_64=false", "architectures/x86_64=true")
            else:
                contents = contents.replace("application/export_project_only=false",
                                            "application/export_project_only=true")
                contents = contents.replace('application/app_store_team_id=""', 'application/app_store_team_id="UNSIGNED00"')
            presets.write_text(contents)
            run(GODOT, "--headless", "--import", cwd=game)
            test = "tests/catalog.gd" if slug == "pocket-atlas" else "tests/check.gd"
            log = run(GODOT, "--headless", "--fixed-fps", "120", "-s", test, cwd=game)
            if ("17 entries and returns passed" if slug == "pocket-atlas" else "24 clears, 0 failures") not in log:
                raise RuntimeError(log[-1500:])
            if slug == "pocket-atlas":
                for entry in range(4, 21):
                    result = run(GODOT, "--headless", "--fixed-fps", "120", "-s",
                                 "tests/rounds.gd", "--", str(entry), cwd=game)
                    if "12 stages / 0 failures" not in result:
                        raise RuntimeError(result[-1500:])
                    print(result.strip().splitlines()[-1], flush=True)
            if platform == "Android":
                apk = dest / (slug+".apk")
                run(GODOT, "--headless", "--export-debug", platform, apk, cwd=game)
                run(signer, "verify", apk)
            else:
                target = work / ("xcode-"+slug)
                target.mkdir()
                name = slug.replace("-", "")
                run(GODOT, "--headless", "--export-debug", platform, target/(name+".xcodeproj"), cwd=game)
                project = next(target.glob("*.xcodeproj"))
                out = target/"products"
                run("xcodebuild", "-project", project, "-target", project.stem,
                    "-configuration", "Debug", "-sdk", "iphoneos", "CODE_SIGNING_ALLOWED=NO",
                    "CODE_SIGNING_REQUIRED=NO", f"CONFIGURATION_BUILD_DIR={out}", "build", cwd=target)
                app = next(out.glob("*.app"))
                run("ditto", "-c", "-k", "--keepParent", app, dest/(slug+"-unsigned.zip"))


if __name__ == "__main__":
    build(sys.argv[1], Path(sys.argv[2]).resolve())
