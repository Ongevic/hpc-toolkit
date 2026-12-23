"""Run the tools in a copy of the repo, with stand-ins for the Slurm commands."""
import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[1]

SITE = """\
: "${TK_DATA_ROOT:=$HOME/bulk}"
: "${TK_SLURM_ACCOUNT:=acct}"
: "${TK_SLURM_QOS:=normal}"
: "${TK_SLURM_PARTITIONS:=cpu gpu}"
: "${TK_NODE_PREFIX:=node}"
"""
NODES = "# comment\nnode05\tno\tcontainers fail here\nnode01\tyes\tbusy\n"


class Kit:
    def __init__(self, tmp: Path):
        self.root, self.home, self.fake = tmp / "kit", tmp / "home", tmp / "fake"
        for name in ("bin", "lib", "etc"):
            shutil.copytree(REPO / name, self.root / name)
        self.home.mkdir()
        self.fake.mkdir()
        self.site(SITE)
        (self.root / "etc/nodes.conf").write_text(NODES)
        self.env = {
            "HOME": str(self.home), "USER": "tester", "LC_ALL": "C.UTF-8",
            "PATH": f"{self.fake}:{os.environ['PATH']}", "TK_PYTHON": sys.executable,
        }

    def site(self, text: str) -> None:
        (self.root / "etc/site.conf").write_text(text)

    def command(self, name: str, body: str) -> None:
        """Put a stand-in command on PATH."""
        p = self.fake / name
        p.write_text("#!/usr/bin/env bash\n" + body)
        p.chmod(0o755)

    def sh(self, script: str, **kw) -> subprocess.CompletedProcess:
        return subprocess.run(["bash", "-c", script], env=self.env, text=True,
                              capture_output=True, timeout=60, **kw)

    def tk(self, *args, **kw) -> subprocess.CompletedProcess:
        kw.setdefault("stdin", subprocess.DEVNULL)
        kw.setdefault("cwd", self.home)
        return subprocess.run(["bash", str(self.root / "bin/tk"), *map(str, args)],
                              env=self.env, text=True, capture_output=True, timeout=60, **kw)


@pytest.fixture
def kit(tmp_path):
    return Kit(tmp_path)
