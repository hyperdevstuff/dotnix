"""Move the old Niri profile's Noctalia templates to Umbriel and Luciole."""

import os
from pathlib import Path
import sys
from tempfile import NamedTemporaryFile

import tomlkit


def migrate(path: Path) -> None:
    if path.is_symlink() or not path.is_file():
        return

    original = path.read_text()
    try:
        settings = tomlkit.parse(original)
    except tomlkit.exceptions.ParseError as error:
        print(f"Skipping Noctalia template migration for {path}: {error}", file=sys.stderr)
        return

    templates = settings.get("theme", {}).get("templates", {})
    enabled = templates.get("builtin_ids", [])
    if "niri" not in enabled:
        return

    # The old Niri template targets a different session. Foot and Kitty are
    # managed by Home Manager, and there is no standalone Cava config here.
    previous_profile_templates = {"niri", "foot", "kitty", "cava"}
    templates["builtin_ids"] = list(
        dict.fromkeys(
            [template for template in enabled if template not in previous_profile_templates]
            + ["umbriel", "luciole"]
        )
    )

    with NamedTemporaryFile(
        "w", dir=path.parent, prefix=f"{path.name}.pre-umbriel.", delete=False
    ) as backup:
        backup.write(original)
    with NamedTemporaryFile("w", dir=path.parent, delete=False) as staged:
        staged.write(tomlkit.dumps(settings))
    try:
        if path.read_text() == original:
            os.replace(staged.name, path)
            print(f"Previous Noctalia settings saved to {backup.name}")
    finally:
        Path(staged.name).unlink(missing_ok=True)


if __name__ == "__main__":
    migrate(Path(sys.argv[1]))
