---
title: "Run thousands of simulations"
time: "30 min"
objectives:
  - Find what makes crop-model runs slow
  - Group runs so the start-up time is paid once
  - Check that a finished campaign is really complete
---

# Run thousands of simulations

One crop-model run is short. A study with many sites, years and scenarios is not. Most of the time is often not lost in the model, but in what happens around it: starting a container, starting the program, and writing small files.

## Start once, run many

| Model | What costs time | What helps |
|---|---|---|
| DSSAT | one start per call | put all seasons of a site in one batch file (`DSSBatch.v48`) |
| APSIM Next Generation | several seconds to start .NET | put many simulations in one `.apsimx` file |
| STICS | the container around it | run the program directly, if your build allows it |

Measured on one cluster, with the same 8 wheat simulations in APSIM:

| How | Total | Each |
|---|---|---|
| 8 separate calls | 91 s | 11.4 s |
| one file, 1 CPU | 42 s | 5.3 s |
| one file, 4 CPUs | 25 s | 3.1 s |
| one file, 8 CPUs | 28 s | 3.5 s |

One file is twice as fast on the same core. After 4 CPUs there is nothing more to win, because all runs write to the same database.

For STICS on the same cluster, one site took 52 s through the container and 3.3 s without it, with identical results. Measure yours, because clusters differ.

> [!important] Tell APSIM how many cores it may use
> `Models` uses every core it can see. On some clusters that is the whole node, even if you asked for one core. Always pass the number:
> ```bash
> Models run.apsimx --cpu-count "$SLURM_CPUS_PER_TASK"
> ```

## A pattern that works

1. **Group.** About 20 sites in one task, with a limit such as `--array=0-49%20`.
2. **Work on the node.** Use `/dev/shm` or `/tmp`, and copy one packed file back at the end.
3. **One core per task**, unless you measured that more helps.
4. **`timeout`** around each run. Write down the failure and go on.
5. **Skip what is done**, so you can submit again after a crash.
6. **Try one task first** and use its numbers to set `--mem` and `--time`.

[Many jobs](05-arrays.md) has the code for each step.

## Is it complete?

`COMPLETED` in Slurm says only that the script ended. Count the results:

```bash
wc -l < sites.txt                          # how many should there be
find outputs -name '*.csv' -size +0 | wc -l   # how many are there, not empty
cat failed_*.txt 2>/dev/null | wc -l       # how many wrote a failure
```

Then look at the results themselves:

- Compare with your **list of sites**, not with a list that the job made. A job cannot report what it never tried.
- Look at failures by node. If they are all on one node, the node is the problem.
- Check a few yields against something you know. Zero everywhere, or the same number everywhere, is not a result.

> [!tip] If you change the input and the yield does not move
> Then the model probably did not read your change. Look in the model's own output for the value it used, before you explain the result.

Next: [Folder layout](13-layout.md).
