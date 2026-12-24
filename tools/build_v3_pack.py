"""Build an isolated Thokocar Godot 4.8 resource pack without imported demos."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRESET = """[preset.0]
name="V3 check"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
[preset.0.options]
binary_format/architecture="x86_64"
"""


def build(godot):
    output = ROOT / ".godot" / "Thokocar-V3.pck"
    output.parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as folder:
        stage = Path(folder) / "game"
        stage.mkdir()
        for name in ("project.godot", "icon.svg", "icon.svg.import"):
            shutil.copy2(ROOT / name, stage)
        for name in ("autoload", "assets"):
            shutil.copytree(ROOT / name, stage / name)
        (stage / "scenes").mkdir()
        for path in (ROOT / "scenes").iterdir():
            if path.is_file() and not path.name.startswith(("vehicle", "main-environment")):
                shutil.copy2(path, stage / "scenes")
        (stage / "audio").mkdir()
        for clip in ("engine", "skid", "impact"):
            for suffix in (".ogg", ".ogg.import"):
                shutil.copy2(ROOT / "audio" / (clip + suffix), stage / "audio")
        (stage / "export_presets.cfg").write_text(PRESET, encoding="utf-8")
        candidate = Path(folder) / output.name
        for args in (["--import"], ["--export-pack", "V3 check", str(candidate)],
                     ["--main-pack", str(candidate), "--quit-after", "45"]):
            run = subprocess.run([godot, "--headless", *args], cwd=stage,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 encoding="utf-8", errors="replace", timeout=180)
            if run.returncode or "ERROR:" in run.stdout:
                raise SystemExit(run.stdout)
        candidate.replace(output)
    print(f"Verified {output} ({output.stat().st_size:,} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("godot", help="Godot 4.8 console executable or command on PATH")
    build(parser.parse_args().godot)
