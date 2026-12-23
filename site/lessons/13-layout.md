---
title: "Folder layout"
---

# Folder layout

`tk new` creates this layout, and the other tools expect it.

## Two places

| Where | Use for |
|---|---|
| home | code, settings, docs: small files, in git |
| the parallel filesystem (`TK_DATA_ROOT`) | data, outputs, logs and containers |

The project lives in the second place. A link in your home points to it:

```text
~/myproject -> $TK_DATA_ROOT/projects/myproject
```

## One project

```text
projects/myproject/
├── data/           links to shared raw data, never copies
├── scripts/        code only: no logs, no results
├── configs/        settings and project.yaml
├── outputs/        model results
├── logs/           Slurm logs
├── intermediates/  can be made again, so can be deleted
└── docs/
```

## Shared raw data

```text
data/raw/
├── climate/<dataset>/<region>/<model>/<scenario>/<variable>/
├── geo/
├── soil/
└── domains/<region>/domain.yaml
```

- Keep one copy of each dataset. Two copies drift apart, and then nobody knows which is right.
- The region is a level inside the dataset. One script can then go through every dataset in the same way.
- Make a dataset read-only only when it is finished. Before that, you break the jobs that still write to it.

## Before you delete

1. Is a job using it? Look at `squeue --me`.
2. Compare the two copies in **both** directions. They may each have something the other lacks.
3. "It is in git" is something to check: run `git status --short` and `git log`.
