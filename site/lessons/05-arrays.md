---
title: "Many jobs: arrays and sizing"
time: "25 min"
objectives:
  - Run many similar tasks from one script
  - Ask for the memory, time and cores you really need
  - Make a campaign you can stop and continue
---

# Many jobs: arrays and sizing

## One script, many tasks

```bash
#SBATCH --array=0-99%10
#SBATCH --output=logs/%x_%A_%a.out
```

This starts 100 tasks, numbered 0 to 99, with at most 10 running at once. Each task finds its own number in `$SLURM_ARRAY_TASK_ID`. In the log name, `%A` is the array number and `%a` the task number.

A simple way to give each task its own work is a list with one line per task:

```bash
SITE=$(sed -n "$((SLURM_ARRAY_TASK_ID + 1))p" sites.txt)
python run_site.py "$SITE"
```

There is a limit on the highest task number:

```bash
scontrol show config | grep MaxArraySize
```

## Put several runs in one task

If one run takes 20 seconds, do not start 5,000 tasks. Starting a task has a cost, and the scheduler is shared. Do about 20 runs in each task:

```bash
PER_TASK=20
START=$((SLURM_ARRAY_TASK_ID * PER_TASK + 1))
sed -n "${START},$((START + PER_TASK - 1))p" sites.txt | while read -r SITE; do
  [ -s "outputs/$SITE.csv" ] && continue      # already done
  timeout 600 python run_site.py "$SITE" < /dev/null || echo "$SITE" >> "failed_$SLURM_ARRAY_TASK_ID.txt"
done
```

Three details make this safe:

- **Already done?** Skip it. After a crash you submit the same script again, and only the gaps are filled.
- **`timeout`** stops one stuck run, so the other 19 still finish.
- **`< /dev/null`** keeps the program from eating the list that the loop reads.

Write each result to a temporary name first and rename it at the end. Then a half-written file never looks finished.

## Ask for the right size

Run **one** task first, then look at what it used:

```bash
sbatch --array=0 run.sbatch
sacct -j 12345 -o JobID,Elapsed,TotalCPU,AllocCPUS,ReqMem,MaxRSS --units=G
```

| Ask for | Rule |
|---|---|
| `--mem` | `MaxRSS` x 1.3 |
| `--time` | time of the slowest task x 1.5 |
| `--cpus-per-task` | `TotalCPU` / `Elapsed`, rounded up |

`tk eff` does this sum for you.

> [!important] More CPUs do not make a program faster
> Most Python scripts, R scripts and crop models use one core. If you ask for 8, seven sit idle and nobody else can use them. If your tasks disturb each other because they all read and write at once, lower the number after `%` instead.

Some libraries do the opposite and start one thread for every core they see. Tell them your limit:

```bash
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK
export OPENBLAS_NUM_THREADS=$SLURM_CPUS_PER_TASK
export MKL_NUM_THREADS=$SLURM_CPUS_PER_TASK
```

## Change it while it runs

```bash
scontrol update JobId=12345 ArrayTaskThrottle=5   # at most 5 at once from now on
scancel 12345_7                                   # stop only task 7
scancel 12345_[20-39]                             # stop a group
```

If hundreds of tasks are writing data, stop them in groups and wait a little between groups. Stopping all of them in the middle of writing can leave stuck processes, and Slurm may take the node out of service.

```quiz
Your R script uses one core. Your tasks slow each other down because they all read the same disk. What do you change?
- [ ] `--cpus-per-task=8`, to spread them out
- [ ] `--mem=64G`
- [x] A lower number after `%` in `--array`
- [ ] Nothing; Slurm handles it
```

Next: [Job script builder](06-builder.md).
