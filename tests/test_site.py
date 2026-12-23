"""The guide: links, menu, and the job script builder."""
import json
import re
import shutil
import subprocess

import pytest
from conftest import REPO

SITE = REPO / "site"
PAGES = sorted([SITE / "index.md", *(SITE / "lessons").glob("*.md")])
JS = SITE / "builder/builder.js"


def test_every_lesson_is_in_the_menu_once():
    linked = re.findall(r"\((lessons/[^)]+)\)", (SITE / "SUMMARY.md").read_text(encoding="utf-8"))
    assert sorted(linked) == [f"lessons/{p.name}" for p in PAGES if p.name != "index.md"]


@pytest.mark.parametrize("page", PAGES, ids=lambda p: p.name)
def test_local_links_exist(page):
    text = re.sub(r"(`{3,}).*?\1", "", page.read_text(encoding="utf-8"), flags=re.S)
    for link in re.findall(r"\]\(([^)#]+)", text):
        assert link.startswith("http") or (page.parent / link).is_file(), link


def test_commands_in_the_guide_exist():
    text = "\n".join(p.read_text(encoding="utf-8") for p in PAGES)
    names = set(re.findall(r"(?:^|`)tk ([a-z_.]+)", text, flags=re.M))
    assert len(names) > 15
    for name in names - {"all", "help", "index"}:
        assert (REPO / f"bin/tk-{name}").is_file() or (REPO / "bin" / name).is_file(), name


def node(expr):
    if not shutil.which("node"):
        pytest.skip("node is not installed")
    r = subprocess.run(["node", "-e", f"const b=require({json.dumps(str(JS))});console.log(JSON.stringify({expr}))"],
                       capture_output=True, text=True, timeout=30)
    assert r.returncode == 0, r.stderr
    return json.loads(r.stdout)


FORM = {"name": "a", "partition": "cpu", "account": "", "time": "04:00:00", "cpus": "1", "mem": "4G",
        "array": "0-9%2", "exclude": "", "modules": "R singularity", "env": "climate", "command": "python x.py"}


@pytest.mark.parametrize("array,log", [("0-9%2", "%x_%A_%a"), ("", "%x_%j")])
def test_builder_writes_a_valid_script(array, log):
    text = node(f"b.script({json.dumps({**FORM, 'array': array})})")
    assert f"#SBATCH --output=logs/{log}.out" in text
    assert "--account" not in text and ("--array" in text) == bool(array)
    assert "module load R\nmodule load singularity\n" in text
    assert subprocess.run(["bash", "-n"], input=text, text=True).returncode == 0


def test_builder_warns_about_wrong_values():
    assert node(f"b.problems({json.dumps(FORM)})") == []
    bad = {**FORM, "time": "4 hours", "cpus": "8", "mem": "lots", "array": "0-"}
    assert len(node(f"b.problems({json.dumps(bad)})")) == 4
