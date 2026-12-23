---
title: "HPC Guide and Toolkit"
---

# HPC Guide and Toolkit

*How to use a Slurm cluster for climate and crop-model work, and a small set of commands that make it easier.*

By [Victor Ong'era](https://github.com/Ongevic). The code is on [GitHub](https://github.com/Ongevic/hpc-toolkit).

This site has two halves. The first teaches the cluster itself: the shell, environments and Slurm. The second is about `tk`, a toolkit that wraps the daily work in short commands.

| You want to | Go to |
|---|---|
| log in for the first time and find your way | [First steps in the shell](lessons/01-shell.md) |
| copy data without waiting all day | [Move and store data](lessons/02-data.md) |
| get Python or R working | [Environments](lessons/03-environments.md) |
| run your first job | [Slurm: run a job](lessons/04-slurm.md) |
| run the same thing 500 times | [Arrays and sizing](lessons/05-arrays.md) |
| get a job script now | [Job script builder](lessons/06-builder.md) |
| install `tk` | [Install and settings](lessons/07-install.md) |
| run DSSAT, APSIM or STICS at scale | [Run thousands of simulations](lessons/12-crop-models.md) |
| fix something that broke | [When something fails](lessons/14-failures.md) |

> [!note] Names in the examples
> Account, partition and node names such as `my_account`, `cpu` and `node07` are made up. Every cluster has its own. [Map your own cluster](lessons/15-map-your-cluster.md) shows how to find yours.
