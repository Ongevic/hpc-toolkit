---
title: "Projects, cleaning and pushing"
time: "15 min"
objectives:
  - Start a project with the same folders every time
  - Free space without breaking a running job
  - Push to GitHub without leaking a password
---

# Projects, cleaning and pushing

## Start a project

```bash
tk new maize_trial --dry-run    # show what it would do
tk new maize_trial              # do it
```

You get a folder on the big filesystem, a link to it in your home, a settings file, a job script and a git repository. Large data is kept out of git. [Folder layout](13-layout.md) explains each folder.

If you leave out the name, `tk new` asks you everything.

## Free some space

```bash
tk clean            # shows what it would delete
tk clean --yes      # deletes it
```

It looks only in your scratch folder, and takes only things older than 7 days (`--days` changes that).

> [!important] Why it looks deep inside each folder
> The date of a folder does not change when a job writes in a folder **below** it. A folder can look a month old while a job is writing in it right now. `tk clean` checks every file inside, and keeps anything newer than the start of your oldest running job. If Slurm does not answer, it deletes nothing.

Programs that delete by the folder's own date do not have this protection. Think of this before you write a clean-up script yourself.

## Push to GitHub

```bash
tk secrets setup            # once: installs git-secrets in your home
tk push -m "Add soil step"
```

Before anything leaves the cluster, `tk push`:

1. looks for passwords, keys and tokens in your files
2. looks for them in the commits you have not pushed yet
3. creates a new branch if you are on `main`
4. pushes, and never with force

> [!warning] Deleting a password from a file is not enough
> If it was ever committed, it is still in the history. Change the password at the service first. Then clean the history.

Keep keys in a file such as `~/.secrets`, readable only by you (`chmod 600 ~/.secrets`), and never in a project folder.

Next: [Run thousands of simulations](12-crop-models.md).
