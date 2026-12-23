---
title: "The daily job loop"
time: "15 min"
objectives:
  - Submit, watch and check a job with short commands
  - Use what one job used to size the next one
---

# The daily job loop

| Command | What it does |
|---|---|
| `tk job` | asks a few questions and writes a job script |
| `tk submit FILE` | creates the log folder, then submits |
| `tk queue` | your jobs and why they wait; `--watch` refreshes |
| `tk why` | explains the waiting reason and how to fix it |
| `tk log` | finds the log and shows the end; `-f` follows, `-e` shows errors |
| `tk eff` | what the job used, next to what it asked for |
| `tk recent --failed` | what failed in the last 24 hours |
| `tk kill job 12345` | stops a job |
| `tk stale` | your jobs older than a day |

For `why`, `log` and `eff` you can leave out the job number. They take your most recent job. For one task of an array, write `12345_3`.

## Example: a job that never starts

```bash
tk why 12345
```

```text
== 12345 (dssat_run): PENDING, reason: AssocMaxWallDurationPerJobLimit
   --time is longer than your account/partition allows. This will NEVER start.
   Use the right --account, or lower the limit:  scontrol update job=12345 TimeLimit=1-00:00:00
```

## Example: a job that asked for too much

```bash
tk eff 12345
```

```text
== 12345
JOBID              STATE             ELAPSED  CPUS   CPU%   REQMEM   MAXRSS   MEM%
12345              COMPLETED         1:00:00     8    12%    16.0G     2.0G    12%
tip: used at most 1.0 of 8 CPUs -> --cpus-per-task=1 would do ...
tip: peak memory 2.0G of 16.0G requested -> --mem=3G leaves 30% headroom
```

Next time, ask for 1 CPU and 3 GB. The job starts sooner, and other people can use the rest.

## Without `tk`

Each command is also a shell function: `submitjob`, `myqueue`, `whyjob`, `joblog`, `jobeff`, `recentjobs`. `hpchelp` lists them all.

Next: [Nodes and containers](09-nodes-and-containers.md).
