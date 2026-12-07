"""Run findings/save regression in a separate project; never touch player saves."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--capture", action="store_true")
    args = parser.parse_args()
    root = Path(__file__).resolve().parent.parent
    checks = root / ".studioigor" / "checks"
    checks.mkdir(parents=True, exist_ok=True)
    target = Path(tempfile.mkdtemp(prefix="findings-", dir=checks))
    for pattern in ("*.gd", "*.tscn"):
        for source in root.glob(pattern):
            shutil.copyfile(source, target / source.name)
    asset_dir = target / "assets" / "cookies"
    asset_dir.mkdir(parents=True, exist_ok=True)
    for source in (root / "assets" / "cookies").glob("*.glb"):
        shutil.copyfile(source, asset_dir / source.name)
    config = (root / "project.godot").read_text(encoding="utf-8")
    original_name = 'config/name="Fortune Crack"'
    if original_name not in config:
        raise RuntimeError("Project name changed; review test save isolation")
    (target / "project.godot").write_text(
        config.replace(original_name, 'config/name="Fortune Crack Checks"'),
        encoding="utf-8",
    )
    state_file = target / "fortune_state.gd"
    state = state_file.read_text(encoding="utf-8")
    original_path = 'const SAVE_PATH = "user://fortune_crack_v1.cfg"'
    if original_path not in state:
        raise RuntimeError("Save path changed; review test save isolation")
    state_file.write_text(
        state.replace(original_path, 'const SAVE_PATH = "res://verification-save.cfg"'),
        encoding="utf-8",
    )
    shutil.copyfile(root / "tests" / "findings_check.gd", target / "findings_check.gd")
    log = target / "check.log"
    command = [str(args.godot), "--path", str(target), "--script",
               "res://findings_check.gd", "--log-file", str(log)]
    if not args.capture:
        command.insert(1, "--headless")
    imported = subprocess.run(
        [str(args.godot), "--headless", "--path", str(target), "--editor", "--import",
         "--log-file", str(target / "import.log")],
        timeout=60, capture_output=True,
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    if imported.returncode:
        print(imported.stderr.decode("utf-8", errors="replace"))
        return 1
    result = subprocess.run(command, timeout=60, capture_output=True,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    output = log.read_text(encoding="utf-8") if log.exists() else "Missing engine log"
    print(output)
    print("Evidence:", target)
    if result.returncode or "FINDINGS_CHECK" not in output or '"failures":0' not in output:
        return 1
    # GPU cache creation is unavailable in the sandbox; other errors fail verification.
    errors = [line for line in output.splitlines() if line.startswith(("ERROR:", "SCRIPT ERROR:"))]
    if any("Can't create shader cache folder" not in line for line in errors):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
