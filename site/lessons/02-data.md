---
title: "Move and store data"
time: "15 min"
objectives:
  - Choose the right place for code, data and temporary files
  - Copy many small files quickly
---

# Move and store data

## Three places

| Place | Good for | Watch out |
|---|---|---|
| home (`/home/you`) | code, settings, notes | small, shared, slow with many files |
| parallel filesystem (often called scratch, work or project) | data, results, logs, containers | very slow with thousands of tiny files |
| the node itself (`/tmp`, `/dev/shm`) | temporary files of one job | you must clean it up, and `/dev/shm` uses the node's memory |

Ask your administrators which of these is backed up. Often none is.

```bash
df -h ~ /path/to/work     # how full is it
du -sh *                  # how big is each folder here
```

## Copy files

`rsync` copies only what changed, and can go on after a dropped connection:

```bash
rsync -avP project/ hpc:/path/to/work/project/    # to the cluster
rsync -avP hpc:/path/to/work/results/ results/    # back to you
```

The slash at the end matters. `project/` copies what is **inside** the folder. `project` copies the folder itself. `-P` keeps half-copied files, so a big one can continue.

## Many small files: pack them

Each file needs its own open, write and close on the other side. A thousand small files are slow on any network. Send them as one stream instead:

```bash
tar -czf - weather/ | ssh hpc 'tar -xzf - -C /path/to/work'
```

Measured with 1,000 weather files (39 MB in total):

| How | Time |
|---|---|
| one by one, `scp -r` | 56 s |
| packed, `tar` through `ssh` | 2.5 s |

`-z` compresses. It helps for text such as `.WTH`, `.csv` and logs. NetCDF4 and `.png` files are usually compressed already, so drop the `z` for those.

## The same rule inside a job

Crop models write many small files per run. If 100 jobs do that on the parallel filesystem at once, everything slows down, for others too. Work on the node, then copy one packed file back:

```bash
WORK=$(mktemp -d /dev/shm/run.XXXXXX)
trap 'rm -rf "$WORK"' EXIT          # clean up, also after an error
cd "$WORK"
# ... run the model here ...
tar -czf "$SLURM_SUBMIT_DIR/outputs/run_$SLURM_JOB_ID.tar.gz" .
```

Next: [Environments](03-environments.md).
