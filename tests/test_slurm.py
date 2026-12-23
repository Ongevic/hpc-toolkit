import subprocess

import pytest

SINFO = """cat <<'X'
node01 128/0/0/128 1024000 alloc
node05 0/128/0/128 1024000 idle
node07 64/64/0/128 1024000 mix
node07 64/64/0/128 1024000 mix
X
"""


def test_nodes_skips_unsafe_node_and_shows_queue(kit):
    # %N %C only, as tk nodes --best asks for
    kit.command("sinfo", SINFO)
    kit.command("squeue", 'echo "one job"\n')
    best = kit.tk("nodes", "--best")
    assert best.stdout.split()[:2] == ["node07", "64"]
    assert kit.tk("nodes", "--exclude").stdout.strip() == "node05"
    full = kit.tk("nodes")
    assert full.returncode == 0
    assert full.stdout.count("node07") == 1
    # printed last: with only a few jobs queued the script used to stop before this
    assert "--exclude=node05" in full.stdout


def test_nodes_reports_when_nothing_is_free(kit):
    kit.command("sinfo", "echo 'node01 128/0/0/128 1024000 alloc'\n")
    r = kit.tk("nodes", "--best")
    assert r.returncode == 1 and "no container-safe node" in r.stderr


def test_job_script_uses_site_settings(kit):
    out = kit.home / "j.sbatch"
    r = kit.tk("job", "--defaults", "-o", out)
    assert r.returncode == 0, r.stderr
    text = out.read_text()
    for line in ("#SBATCH --account=acct", "#SBATCH --qos=normal", "#SBATCH --partition=cpu",
                 "#SBATCH --exclude=node05"):
        assert line in text.splitlines()
    assert subprocess.run(["bash", "-n", out]).returncode == 0


def test_job_script_leaves_out_unset_settings(kit):
    kit.site("")
    (kit.root / "etc/nodes.conf").unlink()
    out = kit.home / "j.sbatch"
    assert kit.tk("job", "--defaults", "-o", out).returncode == 0
    for word in ("--account", "--qos", "--partition", "--exclude"):
        assert word not in out.read_text()


def test_environment_wins_over_site_file(kit):
    kit.env["TK_SLURM_ACCOUNT"] = "other"
    out = kit.home / "j.sbatch"
    kit.tk("job", "--defaults", "-o", out)
    assert "#SBATCH --account=other" in out.read_text()


def test_submit_creates_log_folder_first(kit):
    (kit.home / "job.sbatch").write_text("#!/bin/bash\n#SBATCH --output=logs/%x_%j.out\necho hi\n")
    kit.command("sbatch", '[ -d logs ] || exit 9\necho 4242\n')
    r = kit.tk("submit", "job.sbatch")
    assert r.returncode == 0, r.stderr
    assert "Submitted job 4242" in r.stdout


@pytest.mark.parametrize("reason,expected", [
    ("Priority", "ahead of you"),
    ("AssocMaxWallDurationPerJobLimit", "NEVER start"),
    ("DependencyNeverSatisfied", "scancel 77"),
])
def test_why(kit, reason, expected):
    kit.command("squeue", f"echo 'PENDING|{reason}|N/A|myjob'\n")
    assert expected in kit.tk("why", "77").stdout


def test_eff_spots_unused_cpus_and_memory(kit):
    kit.command("sacct", "echo '9|COMPLETED|01:00:00|01:00:00|8|16G|'\n"
                         "echo '9.batch|COMPLETED|01:00:00|01:00:00|8||2097152K'\n")
    out = kit.tk("eff", "9").stdout
    assert "used at most 1.0 of 8 CPUs" in out
    assert "--mem=3G" in out


def test_log_finds_array_task_file(kit):
    logs = kit.home / "logs"
    logs.mkdir()
    (logs / "sim_50_3.out").write_text("task three\n")
    kit.command("scontrol", f"echo 'JobId=53 ArrayJobId=50 ArrayTaskId=3 JobName=sim "
                            f"UserId=tester(1) StdOut={logs}/%x_%A_%a.out'\n")
    assert "task three" in kit.tk("log", "50_3").stdout


@pytest.mark.parametrize("age,seconds", [("45", 45), ("01:30", 90), ("08:09:10", 29350), ("2-01:00:00", 176400)])
def test_age_parsing(kit, age, seconds):
    r = kit.sh(f'source "{kit.root}/lib/hpctools.sh"; hpc_age_to_seconds {age}')
    assert r.stdout.strip() == str(seconds)


def test_node_prefix_comes_from_site_file(kit):
    kit.site(': "${TK_NODE_PREFIX:=c}"\n')
    r = kit.sh(f'export TK_ROOT="{kit.root}"; source "$TK_ROOT/lib/hpctools.sh"; _node_tokens 7 12')
    assert r.stdout.split() == ["c07", "c01", "c02"]
