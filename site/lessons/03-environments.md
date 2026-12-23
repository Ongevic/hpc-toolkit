---
title: "Environments"
time: "20 min"
objectives:
  - Create a conda environment from a file and rebuild it later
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

## venv, for pure Python

If you only need Python packages and no GDAL or NetCDF tools, the built-in `venv` is enough:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install numpy pandas
pip freeze > requirements.txt
```

To throw it away, delete the `.venv` folder.

## Inside a job

A job does not always read the same start-up files as your terminal, so `conda activate` can fail there. The safest way is to use the full path of the environment's Python:

```bash
~/.conda/envs/climate/bin/python scripts/run.py
```

`conda env list` prints that path. If your script also needs programs from the environment, such as `cdo`, activate it like this:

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

Next: [Slurm: run a job](04-slurm.md).
