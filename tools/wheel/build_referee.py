"""Create a private deploy directory from the same rules and data as the Web export."""
from pathlib import Path
import argparse
import os
import shutil
import subprocess


def build(src, target, godot):
    base = Path(__file__).resolve().parent
    target.mkdir(parents=True, exist_ok=False)
    for name in ("online.py", "rooms.py", "referee.py"):
        shutil.copyfile(base/name, target/name)
    project = target / "project"
    (project/"core").mkdir(parents=True)
    (project/"data/cards").mkdir(parents=True)
    (project/"tools/wheel/engine").mkdir(parents=True)
    for folder, pattern in [(src/"core","*.gd"), (src/"data/cards","*.json"), (src/"data/cards","*.gd")]:
        for item in folder.glob(pattern):
            if not item.name.startswith("Star"):
                shutil.copyfile(item, project/item.relative_to(src))
    for item in (base/"engine").glob("*.gd"):
        shutil.copyfile(item, project/"tools/wheel/engine"/item.name)
    (project/"project.godot").write_text('''config_version=5
[application]
config/name="WheelReferee"
config/features=PackedStringArray("4.7")
[rendering]
renderer/rendering_method="gl_compatibility"
[debug]
file_logging/enable_file_logging=false
''')
    result = subprocess.run([godot, "--headless", "--path", project, "--import"],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    if result.returncode or b"SCRIPT ERROR" in result.stdout or b"ERROR:" in result.stdout:
        raise SystemExit(result.stdout.decode(errors="replace")[-3000:])
    cache = project/".godot/global_script_class_cache.cfg"
    if not cache.is_file():
        raise SystemExit("class table missing")
    for path in (project/".godot").iterdir():
        if path != cache:
            if path.is_dir():
                shutil.rmtree(path)
            else:
                path.unlink()
    print("Godot referee", len(list(project.rglob("*.gd"))), "scripts")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("web_src", type=Path)
    parser.add_argument("dest", type=Path)
    parser.add_argument("--godot", default=os.environ.get("GODOT","godot"))
    args = parser.parse_args()
    build(args.web_src, args.dest, args.godot)
