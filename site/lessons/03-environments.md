---
title: "Environments"
time: "25 min"
objectives:
  - Choose between conda and uv
  - Create an environment from a file and rebuild it later
  - Use the right Python inside a job
  - Know why mixing conda and pip breaks things
---

# Environments

An environment is a private set of packages. One project can use xarray 2024 and another xarray 2026, and they do not fight.

"It worked yesterday" on a cluster often means a different Python is running today. Check first:

```bash
which python
python --version
```

## Conda or uv?

| Your project needs | Use |
|---|---|
| only Python packages: numpy, pandas, scikit-learn | **uv**: fast, and it records exact versions by itself |
| programs too: `cdo`, `nco`, `gdalinfo`, or R | **conda**: uv installs only Python packages |
| to work with an existing conda environment | **conda**: stay with it |

Choose one for each project. Do not use uv to install packages into a conda environment. You then have two package managers in one folder, and each breaks what the other installed.

## Conda, from a file

Write down what you need in `environment.yml`:

```yaml
name: climate
channels:
  - conda-forge
dependencies:
  - python=3.12
  - xarray
  - netcdf4
  - dask
  - rasterio
  - geopandas
```

```bash
conda env create -f environment.yml            # build it
conda activate climate                         # use it
conda env update -f environment.yml --prune    # after you edit the file
conda env list                                 # what do I have
```

To add a package, edit the file and update. Keep the file in git with your code. Then you, or a colleague, can rebuild the same environment next year.

> [!warning] One channel, and as little pip as possible
> GDAL, rasterio and netCDF4 depend on shared C libraries. If conda installs one copy and pip another, imports start to fail in strange ways, sometimes weeks later. Take everything from `conda-forge`. Use pip only for a package conda-forge does not have, and list it under `pip:` in the same file.

## uv, for Python projects

uv does the work of `venv` and `pip`, and can also download Python itself. You do not need administrator rights:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

Open a new terminal. Then, in your project folder:

```bash
uv init --bare --python 3.12       # creates pyproject.toml
uv add numpy pandas xarray         # installs, and writes it down
uv run python scripts/run.py       # runs with this project's packages
uv remove pandas                   # takes it out again
```

You now have three things:

| Name | What it is | In git? |
|---|---|---|
| `pyproject.toml` | the packages you asked for | yes |
| `uv.lock` | the exact version of everything | yes |
| `.venv/` | the packages themselves | no |

On another computer, one command gives the same versions:

```bash
uv sync --locked
```

For an old project that has a `requirements.txt`:

```bash
uv venv --python 3.12
uv pip install -r requirements.txt
```

> [!tip] If your home folder is small
> uv keeps every download in `~/.cache/uv`. Put this line in `~/.bashrc` to move it to the big filesystem:
> ```bash
> export UV_CACHE_DIR=/path/to/work/.cache/uv
> ```
> Keep your projects on that same filesystem. uv can then link the files instead of copying them.

> [!note] rasterio and netCDF4 with uv
> They do install with uv, because the packages bring their own copy of GDAL and NetCDF. You get the Python part only, without `gdalinfo` or `ncdump`.

Without uv, the built-in way still works: `python3 -m venv .venv`, then `source .venv/bin/activate`, then `pip install`.

## Inside a job

A job does not always read the same start-up files as your terminal, so `conda activate` can fail there. The safest way is to use the full path of the environment's Python:

```bash
~/.conda/envs/climate/bin/python scripts/run.py
```

`conda env list` prints that path. For a uv project it is in the project folder:

```bash
/path/to/project/.venv/bin/python scripts/run.py
```

Run `uv sync` once on the login node before you submit. In an array, use this path and not `uv run`: otherwise every task first checks the same environment, and may try to change it at the same moment.

If your script also needs programs from the environment, such as `cdo`, activate the conda environment like this:

```bash
source "$(conda info --base)/etc/profile.d/conda.sh"
conda activate climate
set -u        # after the activation: some activation scripts use unset variables
```

```quiz
You need rasterio in a conda environment that already has GDAL. What is the best way?
- [ ] `pip install rasterio`
- [x] Add `rasterio` to environment.yml and update from conda-forge
- [ ] Install it in the base environment
- [ ] Copy it from a colleague's folder
```

```quiz
Your project needs pandas, xarray and the `cdo` program. What do you use?
- [ ] uv for pandas and xarray, installed into a conda environment that has cdo
- [x] One conda environment with all three
- [ ] uv for all three
- [ ] pip in the base environment
```

Next: [Slurm: run a job](04-slurm.md).
