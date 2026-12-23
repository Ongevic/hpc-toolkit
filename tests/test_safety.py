"""The commands that delete, overwrite or publish."""
import os
import time

import pytest

DAY = 86400


@pytest.fixture
def scratch(kit):
    s = kit.home / "bulk/scratch"
    (s / "old/deep").mkdir(parents=True)
    (s / "live/deep").mkdir(parents=True)
    (s / "old/deep/f").write_text("x")
    (s / "live/deep/f").write_text("x")
    past = time.time() - 30 * DAY
    for top in ("old", "live"):
        for p in (s / top / "deep/f", s / top / "deep", s / top):
            os.utime(p, (past, past))
    # a running job rewrites a file deep inside: the folder dates stay old
    now = time.time()
    os.utime(s / "live/deep/f", (now, now))
    return s


def running_since(kit, when):
    kit.command("squeue", f'case "$*" in *StartTime*) echo "{when}" ;; *) echo job ;; esac\n')


def test_clean_is_a_dry_run_by_default(kit, scratch):
    kit.command("squeue", "")
    r = kit.tk("clean")
    assert r.returncode == 0 and "dry run" in r.stdout
    assert (scratch / "old").exists()


def test_clean_keeps_what_a_running_job_touched_deep_inside(kit, scratch):
    running_since(kit, time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(time.time() - 3600)))
    r = kit.tk("clean", "--yes", "--all")
    assert r.returncode == 0, r.stderr
    assert (scratch / "live/deep/f").exists()
    assert not (scratch / "old").exists()


def test_clean_keeps_a_folder_it_cannot_read_fully(kit, scratch):
    # e.g. a job removes a file while find is walking: find prints what it saw and fails
    kit.command("squeue", "")
    kit.command("find", '/usr/bin/find "$@"; case "$*" in *printf*) exit 1 ;; esac\n')
    r = kit.tk("clean", "--yes")
    assert r.returncode == 0 and "total" in r.stdout, "stopped without a message"
    assert (scratch / "old/deep/f").exists()


def test_clean_refuses_when_start_time_is_unreadable(kit, scratch):
    running_since(kit, "Unknown")
    r = kit.tk("clean", "--yes", "--all")
    assert r.returncode == 1 and "refusing" in r.stderr
    assert (scratch / "old").exists()


def test_clean_refuses_when_slurm_does_not_answer(kit, scratch):
    kit.command("squeue", "exit 1\n")
    r = kit.tk("clean", "--yes", "--all")
    assert r.returncode == 1 and "refusing" in r.stderr
    assert (scratch / "old").exists()


def test_new_creates_the_layout(kit):
    r = kit.tk("new", "demo", "--no-git", "--packages", "xarray pandas")
    assert r.returncode == 0, r.stderr
    root = kit.home / "bulk/projects/demo"
    assert (kit.home / "demo").resolve() == root.resolve()
    assert (root / "logs").is_dir() and (root / "data/climate").is_symlink()
    assert "#SBATCH --exclude=node05" in (root / "scripts/job.sbatch").read_text()
    yaml = pytest.importorskip("yaml")
    cfg = yaml.safe_load((root / "configs/project.yaml").read_text())
    assert cfg["slurm"] == {"account": "acct", "partition": "cpu", "qos": "normal", "exclude": "node05"}
    assert cfg["env"]["packages"] == ["xarray", "pandas"]


def test_new_dry_run_writes_nothing(kit):
    assert kit.tk("new", "demo", "--dry-run").returncode == 0
    assert not (kit.home / "bulk").exists() and not (kit.home / "demo").exists()


@pytest.mark.parametrize("name", ["../up", "a b", "x;touch y"])
def test_new_rejects_unsafe_names(kit, name):
    assert kit.tk("new", name, "--no-git").returncode == 1
    assert not (kit.home / "bulk").exists()


def test_new_never_replaces_something_in_home(kit):
    (kit.home / "demo").mkdir()
    assert kit.tk("new", "demo", "--no-git").returncode == 1
    assert not (kit.home / "bulk").exists()


# tk push, with a stand-in git that records what it was asked to do
def fake_git(kit, branch="work", patterns=True):
    log = kit.home / "git.log"
    kit.command("git", f"""echo "$*" >> "{log}"
case "$*" in
  *"rev-parse --abbrev-ref HEAD") echo {branch} ;;
  *"symbolic-ref"*) echo origin/main ;;
  *"--get-all secrets.patterns") {'echo p' if patterns else 'exit 1'} ;;
  *"config user."*|*"remote get-url"*) echo x ;;
  *"log -p"*) echo "PATCH TEXT" ;;
esac
""")
    kit.env["TK_GIT_LOG"] = str(log)
    return log


def fake_scanner(kit, body="cat >/dev/null\n"):
    kit.command("git-secrets", body)


def pushes(log):
    return [ln for ln in log.read_text().splitlines() if " push " in f" {ln} "]


def test_push_sends_a_clean_branch_without_force(kit):
    log = fake_git(kit)
    fake_scanner(kit)
    r = kit.tk("push")
    assert r.returncode == 0, r.stderr
    assert len(pushes(log)) == 1 and pushes(log)[0].endswith("push --set-upstream origin work")


def test_push_stops_when_the_files_hold_a_secret(kit):
    log = fake_git(kit)
    fake_scanner(kit, 'case "$*" in *"-r ."*) exit 1 ;; esac\n')
    assert kit.tk("push").returncode == 1
    assert not pushes(log)


def test_push_stops_when_an_unpushed_commit_holds_a_secret(kit):
    log = fake_git(kit)
    fake_scanner(kit, 'case "$*" in "--scan -") ! grep -q "PATCH TEXT" ;; esac\n')
    assert kit.tk("push").returncode == 1
    assert not pushes(log)


def test_push_sets_patterns_when_the_repo_has_none(kit):
    log = fake_git(kit, patterns=False)
    fake_scanner(kit)
    kit.tk("push", "--dry-run")
    assert "config --add secrets.patterns ghp_" in log.read_text()


@pytest.mark.parametrize("args,branch", [(["-b", "main"], "work"), (["-b", "main"], "main"), ([], "master")])
def test_push_refuses_the_default_branch(kit, args, branch):
    log = fake_git(kit, branch=branch)
    fake_scanner(kit)
    assert kit.tk("push", *args).returncode == 1
    assert not pushes(log)


def test_push_from_main_goes_to_a_new_branch(kit):
    log = fake_git(kit, branch="main")
    fake_scanner(kit)
    assert kit.tk("push").returncode == 0
    assert "origin hpc/" in pushes(log)[0]
