#!/usr/bin/env python3
"""Check the site and build it into docs/, the folder GitHub Pages shows.

Uses mdforge: the MDFORGE variable, then PATH, then a bin/ folder above this one.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SITE, OUT = ROOT / "site", ROOT / "docs"


def find_mdforge() -> str:
    found = os.environ.get("MDFORGE") or shutil.which("mdforge")
    if found:
        return found
    for parent in ROOT.parents:
        if (parent / "bin/mdforge.exe").is_file():
            return str(parent / "bin/mdforge.exe")
    raise SystemExit("mdforge not found; set MDFORGE to its path")


def main() -> int:
    exe = find_mdforge()
    subprocess.run([exe, "-C", str(SITE), "check"], check=True)
    # docs/ holds only built pages, so start clean: a removed lesson must not stay online
    if OUT.exists():
        if not (OUT / ".nojekyll").exists():
            raise SystemExit(f"{OUT} was not made by this script; not touching it")
        shutil.rmtree(OUT)
    subprocess.run([exe, "-C", str(SITE), "build", "--publish", "--out", str(OUT)], check=True)
    (OUT / ".nojekyll").touch()
    return 0


if __name__ == "__main__":
    sys.exit(main())
