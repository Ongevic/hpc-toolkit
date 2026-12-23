---
title: "Check climate files"
time: "20 min"
objectives:
  - Look inside a data file before you use it
  - Recognise the unit errors that give believable but wrong yields
  - Merge, aggregate and cut climate files
---

# Check climate files

A file with the wrong unit does not crash a crop model. It gives a yield that looks normal and is wrong. So look first:

```bash
tk peek weather.nc
```

It prints the variables, the grid, the dates, and the lowest, mean and highest values. Lines that start with `!!` need your attention.

| You see | Probably | Fix |
|---|---|---|
| solar radiation up to 300 | W m-2, but the model wants MJ m-2 per day | x 0.0864 |
| solar radiation up to 3 | converted twice | go back to the original |
| rain of 0.0001 | kg m-2 s-1 | x 86,400 for mm per day |
| temperature near 290 | Kelvin | - 273.15 |
| no 29 February | a `noleap` calendar | decide how to handle leap days |

> [!warning] The two radiation errors go in opposite directions
> W m-2 read as MJ gives the crop about 11.6 times too much light. Converting twice gives it about 11.6 times too little. A label in the file can be wrong, so trust the values more than the label.

`tk peek` cannot see everything. If evapotranspiration sits in the rain column, the unit is right and the numbers are possible. Ask yourself: does it have dry days?

## Merge, average, shift

For clusters without CDO:

```bash
tk climate merge -o all.nc year_*.nc                 # join files in time
tk climate daily --how mean -o day.nc hourly.nc      # hourly to daily mean
tk climate daily --how max -o tmax.nc hourly.nc      # daily maximum
tk climate shift --hours 3 -o local.nc utc.nc        # move to local time
tk climate recipes                                   # CDO commands and their match here
```

> [!note] Local days
> If your data are in UTC and your site is not, shift the time **before** you make daily values. Otherwise a "day" mixes two local days.

## Cut out your region

Global files are mostly ocean and other continents. Write your box once, in `domain.yaml` under your raw data folder:

```yaml
bbox: {north: 10.0, south: 5.0, west: 30.0, east: 36.0}
```

```bash
tk clip_to_domain.py --commons "$TK_DATA_ROOT/data/raw" --domain myregion --manifest files.tsv --dry-run
```

`files.tsv` has one line per file: path, model, scenario and variable, with tabs between them. Remove `--dry-run` to start. You can run it again at any time, because finished files are skipped.

> [!note] A box across longitude 0
> If the file counts longitude from 0 to 360, a box from 5° W to 5° E is in two pieces. The tool stops with "empty selection" instead of giving you half the area. Cut the two sides separately.

```quiz
Solar radiation in your file peaks at 28, and the label says W m-2. What do you do?
- [ ] Multiply by 0.0864, because the label says W m-2
- [x] Do not convert: 28 is a normal daily maximum in MJ m-2, so the label is probably wrong
- [ ] Divide by 0.0864
- [ ] Delete the file
```

Next: [Projects, cleaning and pushing](11-projects.md).
