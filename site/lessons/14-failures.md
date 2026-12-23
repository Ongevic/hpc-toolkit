---
title: "When something fails"
---

# When something fails

What you see, why it happens, and what to do. All of these came up in real work.

## Jobs

| You see | Why | Do this |
|---|---|---|
| exit code 127, empty log | the node cannot look up your user, so the container does not start | leave the node out: [Nodes and containers](09-nodes-and-containers.md) |
| exit code 127, `command not found` in the log | the program is not loaded in the job | `module load` it in the script, or use its full path |
| the job failed and there is no log | the folder in `--output` did not exist | create it before you submit, or use `tk submit` |
| the job never starts | a limit, or a failed dependency | `tk why` |
| `OUT_OF_MEMORY`, or `Killed` in the log | too little memory | raise `--mem`; check with `tk eff` |
| `module: command not found` | the job did not read the system's start-up files | `source /etc/profile.d/modules.sh` first (the path may differ) |
| `GLIBC_2.34 not found` on a compute node | the program was built on a newer system | build it inside a job, or use the cluster's module |
| the script looks in the wrong folder | Slurm runs a copy of your script | use `$SLURM_SUBMIT_DIR`, not the script's own path |

## Data

| You see | Why |
|---|---|
| radiation of 300 or more | W m-2 read as MJ m-2 per day |
| almost no rain | kg m-2 s-1, needs x 86,400 |
| temperatures near 290 | Kelvin |
| dates drift by a day every four years | a `noleap` calendar read as real dates |
| no dry days | evapotranspiration in the rain column |

See [Check climate files](10-climate-files.md).

## Files

**`Permission denied` when you delete your own file.** The folder is read-only. `chmod -R u+w FOLDER`, then delete.

**`rsync --remove-source-files` copied everything and deleted nothing.** The source folders are read-only. Make them writable before the move, and look at the exit code: 23 means part of it failed.

**`invalid option` for a file whose name starts with a dash.** Put `--` before the name: `mv -- "$f" dest/`.

**`/usr/bin/env: 'bash\r'`.** The file has Windows line endings. `sed -i 's/\r$//' FILE` fixes it.

## Compare two folders

```bash
(cd "$A" && find . -type f | LC_ALL=C sort) > a.txt
(cd "$B" && find . -type f | LC_ALL=C sort) > b.txt
LC_ALL=C comm -23 a.txt b.txt     # in A but not in B
LC_ALL=C comm -13 a.txt b.txt     # in B but not in A
```

Do not use `ls` for this, because it hides files that start with a dot. This compares names only, so compare sizes or checksums too before you delete a copy.

## Git

**`Repository not found`, but it exists.** Your key may belong to another repository. A deploy key works for one only.

**`Invalid preceding regular expression` on every commit.** One of your `git-secrets` patterns is not valid. `(?i)` does not work there. Write `[Aa][Pp][Ii]` instead.
