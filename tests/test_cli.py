import subprocess

import pytest
from conftest import REPO


def bash_files():
    files = [*(REPO / "bin").iterdir(), *(REPO / "lib").glob("*.sh"), REPO / "etc/tk-completion.bash"]
    return [f for f in files if f.is_file() and (f.suffix in (".sh", ".bash") or "bash" in f.read_text().split("\n")[0])]


@pytest.mark.parametrize("path", bash_files(), ids=lambda p: p.name)
def test_bash_syntax(path):
    r = subprocess.run(["bash", "-n", str(path)], capture_output=True, text=True)
    assert r.returncode == 0, r.stderr


def test_every_listed_command_exists(kit):
    names = [ln.split("\t")[0] for ln in (REPO / "etc/core.tsv").read_text().splitlines() if ln]
    out = kit.tk().stdout
    for n in names:
        assert (REPO / f"bin/tk-{n}").is_file(), n
        assert n in out


def test_index_describes_and_groups_every_command(kit):
    r = kit.tk("index", "--rebuild")
    assert r.returncode == 0 and "no description" not in r.stdout
    out = kit.tk("all").stdout
    for name in ("submit", "peek", "clip_to_domain.py", "secrets"):
        assert name in out


def test_unknown_command_suggests(kit):
    r = kit.tk("que")
    assert r.returncode == 1
    assert "queue" in r.stderr


@pytest.mark.parametrize("name", ["clean", "job", "new", "nodes", "peek", "climate", "push",
                                  "secrets", "kill", "log", "eff", "why", "submit", "recent"])
def test_help(kit, name):
    r = kit.tk("help", name)
    assert r.returncode == 0, r.stderr
    assert r.stdout.strip()
