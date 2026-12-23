---
title: "Install and settings"
time: "10 min"
objectives:
  - Install tk in your home folder, without administrator rights
  - Tell it about your cluster in one file
---

# Install and settings

`tk` is a folder of small Bash and Python programs. You do not need administrator rights. You need Bash 4.4 or newer, GNU coreutils and Python 3.9 or newer, which nearly every Linux cluster has.

## Install

On the cluster:

```bash
git clone https://github.com/Ongevic/hpc-toolkit.git ~/hpc-toolkit
cd ~/hpc-toolkit
cp etc/site.conf.example etc/site.conf
cp etc/nodes.conf.example etc/nodes.conf
```

Add these lines to the end of `~/.bashrc`:

```bash
export TK_ROOT=$HOME/hpc-toolkit
export PATH=$TK_ROOT/bin:$PATH
source $TK_ROOT/etc/tk-completion.bash
source $TK_ROOT/lib/hpctools.sh
```

Then load it and build the command list:

```bash
source ~/.bashrc
tk index --rebuild
tk
```

## Tell it about your cluster

Open `etc/site.conf`:

| Setting | What to write |
|---|---|
| `TK_DATA_ROOT` | your folder on the big shared filesystem |
| `TK_SLURM_ACCOUNT` | the account your jobs are charged to |
| `TK_SLURM_QOS` | the QOS, if your cluster uses one |
| `TK_SLURM_PARTITIONS` | your partitions; the first is the default |
| `TK_CONTAINER_MODULE` | the module that gives you `singularity` or `apptainer` |
| `TK_NODE_PREFIX` | the letters in your node names: `node` for `node07` |
| `TK_PYTHON` | a Python that has xarray, netCDF4, dask, pandas and rasterio |

A setting you leave empty is left out of the job scripts. [Map your own cluster](15-map-your-cluster.md) shows how to find the values.

`etc/nodes.conf` lists nodes that need a warning. It is explained in [Nodes and containers](09-nodes-and-containers.md). It may be empty.

> [!note] These two files stay with you
> Git ignores `site.conf` and `nodes.conf`. Your account name, paths and node names are not uploaded if you share your changes.

## Find your way

| Command | Shows |
|---|---|
| `tk` | the commands you use most |
| `tk all` | every command, in groups |
| `tk cheat` | one screen with examples |
| `tk help NAME` | how one command works |

Press `Tab` after `tk` to complete command names.

Next: [The daily job loop](08-job-loop.md).
