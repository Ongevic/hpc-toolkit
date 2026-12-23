---
title: "Slurm: run a job"
time: "25 min"
objectives:
  - Write a job script and submit it
  - See if it waits, runs or failed, and why
  - Avoid the job that dies without a log
---

# Slurm: run a job

Slurm shares the compute nodes between everyone. You describe what you need in a script. Slurm finds a node and runs it.

## A first job

Save this as `hello.sbatch`:

```bash
#!/bin/bash
#SBATCH --job-name=hello
#SBATCH --output=logs/%x_%j.out
#SBATCH --time=00:10:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G

set -eo pipefail
echo "running on $(hostname)"
date
```

```bash
mkdir -p logs            # first!
sbatch hello.sbatch
```

> [!warning] Create the log folder before you submit
> Slurm opens the log file before your script starts. If `logs/` does not exist, the job fails and there is no log to tell you why. A `mkdir` inside the script comes too late. `tk submit` does this step for you.

In file names, `%x` is the job name and `%j` the job number.

## What each line asks for

| Line | Meaning |
|---|---|
| `--time=04:00:00` | stop the job after 4 hours; `2-00:00:00` is two days |
| `--cpus-per-task=1` | cores for your program |
| `--mem=2G` | memory for the job on each node |
| `--partition=cpu` | which group of nodes |
| `--account=my_account` | which project the time is charged to |
| `--exclude=node05` | do not use this node |

Your partitions, and the accounts you may use:

```bash
sinfo -s
sacctmgr show assoc user=$USER format=account,partition,qos,maxwall
```

## Watch it

```bash
squeue --me              # waiting and running jobs
scancel 12345            # stop one
sacct -j 12345 -X        # what happened to it, also after it ended
```

`squeue` forgets a job soon after it ends. `sacct` remembers. If a job "disappeared", ask `sacct`.

| State | Meaning | Do this |
|---|---|---|
| `PENDING` | waiting | see the reason, below |
| `RUNNING` | running | follow the log |
| `COMPLETED` | the script ended without an error code | still check the results |
| `FAILED` | an error code | read the end of the log |
| `TIMEOUT` | reached `--time` | ask for more time, or split the work |
| `OUT_OF_MEMORY` | used more than allowed | raise `--mem` |
| `NODE_FAIL` | the node broke | submit again |

## Why is it waiting?

The last column of `squeue` gives the reason. `tk why` explains it in words.

| Reason | Meaning |
|---|---|
| `Priority` | others are ahead of you; wait |
| `Resources` | you are next, but nothing is free; ask for less to start sooner |
| `AssocMaxWallDurationPerJobLimit` | `--time` is longer than your account allows: it will **never** start |
| `DependencyNeverSatisfied` | the job it waits for failed: it will **never** start |
| `ReqNodeNotAvail` | a node you asked for is down or reserved |

## Run one job after another

```bash
first=$(sbatch --parsable prepare.sbatch)
sbatch --dependency=afterok:$first analyse.sbatch
```

`afterok` starts the second job only if the first one succeeded. `afterany` starts it in any case.

> [!tip] COMPLETED does not mean correct
> Slurm looks only at the exit code. A script that ends with `echo done` counts as completed, even if the model crashed in the middle. `set -eo pipefail` at the top makes the script stop at the first error. Also count your output files.

```quiz
Your job failed at once and there is no log file. What do you check first?
- [ ] The memory request
- [x] Whether the folder in `--output` existed when you submitted
- [ ] The Python version
- [ ] The network
```

Next: [Many jobs: arrays and sizing](05-arrays.md).
