---
title: "Map your own cluster"
time: "15 min"
---

# Map your own cluster

Spend 15 minutes on this before your first big campaign. The answers go into `etc/site.conf` and into your job scripts. All of these commands only read.

## Names and limits

| Question | Command |
|---|---|
| Which partitions are there, and how long may a job run? | `sinfo -o "%P %l %D %c %m"` |
| Which accounts may I use? | `sacctmgr show assoc user=$USER format=account,partition,qos,maxwall` |
| How large may an array be? | `scontrol show config \| grep MaxArraySize` |
| Is a node out of service, and why? | `sinfo -R` |
| Where is there space? | `df -h` |
| Which programs can I load? | `module avail` |

## What the cluster does not protect you from

```bash
scontrol show config | grep -E "SelectTypeParameters|UnkillableStepTimeout|HealthCheckProgram"
```

| You see | What it means for you |
|---|---|
| `SelectTypeParameters` without `Memory` | Slurm does not count memory when it places jobs. Two big jobs can land on one node and both run out |
| `HealthCheckProgram = (null)` | nothing looks for sick nodes, so you may notice first, when your job fails there |

Inside a small job, see how many cores your program can see:

```bash
srun --cpus-per-task=1 --time=00:02:00 nproc
```

If you asked for 1 and it prints the whole node, the limit is only a promise. Set thread numbers yourself, as in [Many jobs](05-arrays.md).

## Login node and compute node are not always the same

```bash
ldd --version | head -1                              # on the login node
srun --time=00:02:00 bash -c 'ldd --version | head -1'   # on a compute node
```

If the login node shows a higher number, compile your models inside a job. A program built on the login node may not start on the compute nodes.

## Write it down

Keep a page like this for yourself, with a date. Clusters change, and an old note can be worse than none.

```text
Cluster:                       Checked on:
Partition I use:               Longest job:
Account:                       Largest array:
Work folder:                   Backed up?  yes / no
Container module:
Nodes to avoid, and why:       Checked again on:
```

> [!warning] Keep it private
> Addresses, user names and node problems do not belong on a public page.
