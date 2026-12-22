#!/usr/bin/env python3
"""Creates a user-level XDG override for Caelestia's Quickshell config.

- Converts `//@ pragma DefaultEnv` to `//@ pragma Env` in shell.qml so it works
  with both upstream quickshell-git and CachyOS's noctalia-qs fork.
- Enables the native "Pantalla" (Display) page inside Caelestia Settings (Nexus)
  if the upstream TODO block is present in PageRegistry.qml / PageCompRegistry.qml.
- Handles both caelestia-shell 2.5.x and 2.6.x+ directory layouts dynamically.
"""

from __future__ import annotations

import argparse
import re
import shutil
import sys
from pathlib import Path

SRC_DIR = Path("/etc/xdg/quickshell/caelestia")
DST_DIR = Path.home() / ".config" / "quickshell" / "caelestia"

DISPLAY_PAGE_ENTRY = """        // Connectivity
        {
            label: "Pantalla",
            icon: "monitor",
            description: "Resolución, Hz, posición y proyección",
            category: "connectivity"
        },"""

DISPLAY_PAGE_COMP = """        // Connectivity
        Component {
            // Display
            StackPage {
                Component {
                    DisplayPage {}
                }
            }
        },
        Component {
            // Network"""


def patch_shell_qml(content: str) -> str:
    return re.sub(r"^(//@ pragma )DefaultEnv\b", r"\1Env", content, flags=re.MULTILINE)


def patch_page_registry(content: str) -> tuple[str, bool]:
    # Already enabled?
    if re.search(r'^\s*icon:\s*"monitor"', content, flags=re.MULTILINE):
        return content, False

    pattern = re.compile(
        r"^[ \t]*// Connectivity\s*\n"
        r"[ \t]*// TODO\s*\n"
        r"(?:[ \t]*//[^\n]*\n){1,8}",
        flags=re.MULTILINE,
    )
    new_content, count = pattern.subn(DISPLAY_PAGE_ENTRY + "\n", content, count=1)
    return new_content, count > 0


def patch_page_comp_registry(content: str) -> tuple[str, bool]:
    if "DisplayPage" in content:
        return content, False

    pattern = re.compile(
        r"^[ \t]*// Connectivity\s*\n[ \t]*Component\s*\{\s*\n[ \t]*// Network",
        flags=re.MULTILINE,
    )
    new_content, count = pattern.subn(DISPLAY_PAGE_COMP, content, count=1)
    return new_content, count > 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Set up user-level Caelestia Quickshell override.")
    parser.add_argument("display_page", type=Path, help="Path to DisplayPage.qml")
    parser.add_argument("--dry-run", action="store_true", help="Verify patching without writing files")
    args = parser.parse_args()

    if not (SRC_DIR / "shell.qml").is_file():
        print(f"ERROR: No se encontró {SRC_DIR / 'shell.qml'}", file=sys.stderr)
        return 1
    if not args.display_page.is_file():
        print(f"ERROR: No se encontró {args.display_page}", file=sys.stderr)
        return 1

    shell_qml = patch_shell_qml((SRC_DIR / "shell.qml").read_text(encoding="utf-8"))
    nexus_src = SRC_DIR / "modules" / "nexus"
    has_nexus = nexus_src.is_dir()

    page_reg_patched = None
    page_comp_patched = None
    if has_nexus:
        pr_path = nexus_src / "PageRegistry.qml"
        pc_path = nexus_src / "PageCompRegistry.qml"
        if not pr_path.is_file() or not pc_path.is_file():
            print("ERROR: Faltan PageRegistry.qml o PageCompRegistry.qml en Nexus", file=sys.stderr)
            return 1
        page_reg_patched, pr_ok = patch_page_registry(pr_path.read_text(encoding="utf-8"))
        page_comp_patched, pc_ok = patch_page_comp_registry(pc_path.read_text(encoding="utf-8"))
        if not pr_ok and 'icon: "monitor"' not in page_reg_patched:
            print("ERROR: No se pudo parchear PageRegistry.qml", file=sys.stderr)
            return 1
        if not pc_ok and "DisplayPage" not in page_comp_patched:
            print("ERROR: No se pudo parchear PageCompRegistry.qml", file=sys.stderr)
            return 1

        if args.dry_run:
            print(f"DRY-RUN OK: shell.qml parcheado, Nexus presente (PageRegistry patched={pr_ok}, PageCompRegistry patched={pc_ok})")
            return 0
    else:
        if args.dry_run:
            print("DRY-RUN OK: shell.qml parcheado (sin módulo Nexus en esta versión)")
            return 0

    # Rebuild DST_DIR cleanly so stale symlinks from older caelestia-shell versions never linger
    if DST_DIR.exists() or DST_DIR.is_symlink():
        if DST_DIR.is_symlink() or DST_DIR.is_file():
            DST_DIR.unlink()
        else:
            shutil.rmtree(DST_DIR)
    DST_DIR.mkdir(parents=True, exist_ok=True)

    # Top-level items (symlink everything except shell.qml and modules)
    for item in SRC_DIR.iterdir():
        if item.name in ("shell.qml", "modules"):
            continue
        (DST_DIR / item.name).symlink_to(item)

    (DST_DIR / "shell.qml").write_text(shell_qml, encoding="utf-8")

    # modules/
    modules_src = SRC_DIR / "modules"
    modules_dst = DST_DIR / "modules"
    modules_dst.mkdir(parents=True, exist_ok=True)
    for item in modules_src.iterdir():
        if has_nexus and item.name == "nexus":
            continue
        (modules_dst / item.name).symlink_to(item)

    # modules/nexus/
    if has_nexus and page_reg_patched is not None and page_comp_patched is not None:
        nexus_dst = modules_dst / "nexus"
        nexus_dst.mkdir(parents=True, exist_ok=True)
        for item in nexus_src.iterdir():
            if item.name in ("PageRegistry.qml", "PageCompRegistry.qml", "pages"):
                continue
            (nexus_dst / item.name).symlink_to(item)

        (nexus_dst / "PageRegistry.qml").write_text(page_reg_patched, encoding="utf-8")
        (nexus_dst / "PageCompRegistry.qml").write_text(page_comp_patched, encoding="utf-8")

        pages_src = nexus_src / "pages"
        pages_dst = nexus_dst / "pages"
        pages_dst.mkdir(parents=True, exist_ok=True)
        for item in pages_src.iterdir():
            if item.name == "DisplayPage.qml":
                continue
            (pages_dst / item.name).symlink_to(item)
        shutil.copy2(args.display_page, pages_dst / "DisplayPage.qml")

    print(f"OK: Override configurado en {DST_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
