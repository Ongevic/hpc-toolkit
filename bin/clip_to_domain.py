#!/usr/bin/env python3
"""Clip global NetCDF climate files to a domain bbox, into the commons layout.

Reads the domain from <commons>/domains/<name>/domain.yaml so the bbox is never
hard-coded, and writes to a dataset-first layout:

    <commons>/climate/<source_id>/<domain>/<model>/<scenario>/<var>/<file>.nc

Idempotent: a file whose output already exists and is non-empty is skipped, so
the job can be resubmitted safely.
"""
from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

import xarray as xr
import yaml


def load_bbox(commons: Path, domain: str) -> dict:
    p = commons / "domains" / domain / "domain.yaml"
    if not p.is_file():
        raise SystemExit(f"domain {domain!r} has no definition: {p}")
    with p.open() as fh:
        d = yaml.safe_load(fh)
    bb = d.get("bbox") or {}
    for k in ("north", "south", "west", "east"):
        if k not in bb:
            raise SystemExit(f"domain {domain!r} bbox missing {k}")
    return bb


def clip_one(src: Path, dst: Path, bb: dict, overwrite: bool = False) -> str:
    if dst.exists() and dst.stat().st_size > 0 and not overwrite:
        return "skip"
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".part")

    with xr.open_dataset(src) as ds:
        if "lat" not in ds.coords or "lon" not in ds.coords:
            raise RuntimeError(f"{src}: expected lat/lon coords, got {list(ds.coords)}")

        lat = ds["lat"].values
        lat_slice = (slice(bb["south"], bb["north"]) if lat[0] <= lat[-1]
                     else slice(bb["north"], bb["south"]))

        # NEX-GDDP lon is 0..360: convert a negative-west request rather than
        # silently returning nothing.
        west, east = bb["west"], bb["east"]
        if float(ds["lon"].min()) >= 0.0 and west < 0:
            west, east = west % 360, east % 360
        lon_slice = slice(west, east)

        out = ds.sel(lat=lat_slice, lon=lon_slice)
        if out.sizes.get("lat", 0) == 0 or out.sizes.get("lon", 0) == 0:
            raise RuntimeError(f"{src}: empty selection for bbox {bb}")

        enc = {}
        for v in out.data_vars:
            enc[v] = {"zlib": True, "complevel": 4}
            src_enc = ds[v].encoding
            if "_FillValue" in src_enc:
                enc[v]["_FillValue"] = src_enc["_FillValue"]
        out.to_netcdf(tmp, encoding=enc)

    os.replace(tmp, dst)
    return "wrote"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--commons", type=Path, required=True)
    ap.add_argument("--domain", required=True)
    ap.add_argument("--manifest", type=Path, required=True,
                    help="TSV: src_path <TAB> model <TAB> scenario <TAB> var")
    ap.add_argument("--source-id", default="nex_gddp_cmip6")
    ap.add_argument("--start", type=int, default=0)
    ap.add_argument("--count", type=int, default=0, help="0 = to end of manifest")
    ap.add_argument("--overwrite", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    bb = load_bbox(args.commons, args.domain)
    rows = [ln.rstrip("\n").split("\t")
            for ln in args.manifest.read_text().splitlines() if ln.strip()]

    end = len(rows) if args.count <= 0 else min(len(rows), args.start + args.count)
    todo = rows[args.start:end]
    print(f"domain {args.domain} bbox N{bb['north']} S{bb['south']} "
          f"W{bb['west']} E{bb['east']}")
    print(f"manifest {len(rows)} rows; this task handles [{args.start}:{end}) "
          f"= {len(todo)} file(s)", flush=True)

    wrote = skipped = 0
    failed: list[str] = []
    for i, (src, model, scenario, var) in enumerate(todo, 1):
        srcp = Path(src)
        dst = (args.commons / "climate" / args.source_id / args.domain /
               model / scenario / var / srcp.name)
        if args.dry_run:
            print(f"  [{i}/{len(todo)}] {srcp.name} -> {dst}")
            continue
        try:
            res = clip_one(srcp, dst, bb, args.overwrite)
            if res == "wrote":
                wrote += 1
                print(f"  [{i}/{len(todo)}] wrote {dst} "
                      f"({dst.stat().st_size/1e6:.2f} MB)", flush=True)
            else:
                skipped += 1
        except Exception as exc:  # noqa: BLE001 - report and continue
            failed.append(f"{srcp.name}: {type(exc).__name__} {exc}")
            print(f"  [{i}/{len(todo)}] FAILED {srcp.name}: {exc}", flush=True)

    print(f"\nwrote={wrote} skipped={skipped} failed={len(failed)}")
    for f in failed:
        print(f"  FAIL {f}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
