---
title: "First steps in the shell"
time: "25 min"
objectives:
  - Find out where you are, and find files and logs
  - Read a long log without opening all of it
  - Understand permissions well enough to fix the common errors
---

# First steps in the shell

When you log in you land on the **login node**. It is a shared front desk. You edit files, look at results and submit jobs there. The real work runs on the **compute nodes**, through Slurm.

> [!warning] Do not run heavy work on the login node
> Everyone shares it. A big Python script there slows down the whole group. Put it in a job.

## Log in

```bash
ssh you@cluster.example.org
```

To avoid typing the full name each time, add this to `~/.ssh/config` on your own computer:

```text
Host hpc
    HostName cluster.example.org
    User you
```

Now `ssh hpc` is enough. `scp` and `rsync` understand the short name too.

## Where am I?

```bash
pwd              # the folder you are in
ls -lah          # everything in it, with sizes, hidden files included
cd /path/to/dir  # go somewhere
cd -             # go back to the last folder
cd               # go home
```

Press `Tab` to complete a name. If nothing happens, type one more letter, or press `Tab` twice to see the choices.

## Find a file

```bash
find . -name "*.out"             # by name
find . -type f -mtime -1         # changed in the last 24 hours
grep -r "Traceback" logs/        # files that contain a word
grep -riE "error|killed" logs/   # any of these words, any letter case
```

## Read a log

```bash
tail -n 50 run.out     # the last 50 lines: errors are usually here
tail -f run.out        # follow it while the job writes (Ctrl-C stops)
less run.out           # scroll; G jumps to the end, / searches, q quits
head -n 20 run.sh      # the first 20 lines
```

## Permissions

`ls -l` shows who may do what:

```text
-rw-r--r--  1 you group  1200 run.sh
```

After the first character come three groups of three: **you**, your **group**, **others**. `r` is read, `w` is write, `x` is run. As numbers, `r` = 4, `w` = 2, `x` = 1, so `750` means you can do everything, your group can read and run, and others can do nothing.

| Error | Fix |
|---|---|
| `Permission denied` when you run a script | `chmod +x run.sh` |
| `Permission denied` when you delete your own file | the **folder** is read-only: `chmod -R u+w FOLDER` |
| `Operation not permitted` on `chmod` | you are not the owner, so ask the person who is |

## Deleting is final

There is no recycle bin. `rm` removes the file at once. Two habits help:

```bash
ls results_old*      # first look at what the pattern matches
rm -r results_old*   # then delete with the same pattern
```

In your `~/.bashrc`, `alias rm='rm -i'` makes `rm` ask first. This works only when you type the command yourself. Scripts do not see the alias.

## Shortcuts worth having

Put these at the end of `~/.bashrc`, then run `source ~/.bashrc`:

```bash
alias ll='ls -lah'
alias gs='git status'
```

`history` lists what you typed before, and `Ctrl-R` searches it.

```quiz
You own a file, but `rm` says "Permission denied". What is wrong?
- [ ] The file is read-only
- [x] The folder that holds it is read-only
- [ ] You need to be an administrator
- [ ] The file is still open
```

Next: [Move and store data](02-data.md).
