# hpc-toolkit

Command-line tools for climate and crop-model work on a Slurm cluster. One
command, `tk`, covers the daily job loop, input-data checks and project setup.
Written in Bash and Python.

**Guide and documentation: <https://ongevic.github.io/hpc-toolkit/>**. It also teaches the
basics: the shell, environments, Slurm, job arrays and running crop models at scale.

```
tk submit job.sbatch     # sbatch, but creates logs/ first (without it, the job dies with no log)
tk queue --watch         # your jobs, refreshed every 30 s
tk why                   # why is it pending? plain words and the fix
tk log -f                # find the log and follow it (arrays too: tk log 12345_3)
tk eff 12345             # CPU and memory used vs requested, with a sizing tip
tk recent --failed       # what failed in the last 24 hours
```

The job ID can be left out: it defaults to your most recent job.

## All the main commands

| Command | What it does |
|---|---|
| `tk nodes` | free CPUs per node, which nodes can run containers, and the queue |
| `tk job` | build a Slurm script by answering questions |
| `tk new` | set up a project: folders, config, job script, git with secret scanning |
| `tk peek` | look inside a NetCDF, CSV or raster file and check that the values make sense |
| `tk climate` | merge, aggregate or shift climate files, for clusters without CDO |
| `tk clip_to_domain.py` | cut global NetCDF files to a study region, safe to re-run |
| `tk clean` | free scratch space without touching files a running job may use |
| `tk kill` | inspect and stop stuck jobs or processes |
| `tk push` | scan for secrets, then push to GitHub; never forces, never pushes to the default branch |

`tk all` lists everything, and `tk help NAME` explains one command.

## Problems it prevents

**Inputs that look right but are wrong.** `tk peek` checks values, not only
units. Solar radiation in W m-2 read as MJ m-2 d-1 gives a crop about 11.6 times
too much light. Precipitation in kg m-2 s-1 is 86,400 times too small.
A `noleap` calendar quietly shifts sowing dates.

**Nodes that look free but break containers.** On some clusters, a node can sit
idle while Singularity fails there with exit code 127 and an empty log. List such
nodes in `etc/nodes.conf`, and `tk job` excludes them and writes a comment that
says why.

**Deleting files that are still in use.** A folder's date does not change when a
job writes deeper inside it. `tk clean` looks at every file, compares it with the
start of your oldest running job, and only shows what it would delete until you
add `--yes`.

More cases are in [When something fails](site/lessons/14-failures.md). The folders
the tools expect are in [Folder layout](site/lessons/13-layout.md).

## Install

Needs Bash 4.4 or newer, GNU coreutils and Python 3.9 or newer.

```bash
git clone https://github.com/Ongevic/hpc-toolkit.git ~/hpc-toolkit
cd ~/hpc-toolkit
cp etc/site.conf.example etc/site.conf      # your account, partitions and data path
cp etc/nodes.conf.example etc/nodes.conf    # nodes that need a warning (can be empty)

cat >> ~/.bashrc <<'EOF'
export TK_ROOT=$HOME/hpc-toolkit
export PATH=$TK_ROOT/bin:$PATH
source $TK_ROOT/etc/tk-completion.bash
source $TK_ROOT/lib/hpctools.sh
EOF
source ~/.bashrc
tk index --rebuild
```

`etc/site.conf` and `etc/nodes.conf` are ignored by git, so your account name,
paths and node names stay on your cluster.

The data commands need `xarray`, `netcdf4`, `dask`, `pandas`, `pyyaml` and
`rasterio`. Set `TK_PYTHON` in `etc/site.conf` to a Python that has them.
Optional: [`gum`](https://github.com/charmbracelet/gum) for nicer prompts.

## Tests

```bash
pip install -r requirements-dev.txt
pytest
```

The tests use small made-up data files and stand-in versions of `squeue`, `sinfo`,
`sacct` and `sbatch`, so they run without a cluster.

## Layout

```
bin/     tk and its subcommands
lib/     shell functions for nodes, jobs and processes, and the site settings loader
etc/     example settings, command list, tab completion
site/    the guide, as Markdown: edit these files
docs/    the built website; made by tools/build_site.py, do not edit
tests/   pytest suite
```

## Licence

[MIT](LICENSE)
