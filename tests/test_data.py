import pytest

np = pytest.importorskip("numpy")
pd = pytest.importorskip("pandas")
xr = pytest.importorskip("xarray")
pytest.importorskip("netCDF4")
pytest.importorskip("dask")


def write(path, name, values, units="", time=None, **coords):
    time = pd.date_range("2001-01-01", periods=len(values)) if time is None else time
    data = np.asarray(values, dtype="float64").reshape(-1, 1, 1)
    xr.Dataset({name: (("time", "lat", "lon"), data, {"units": units})},
               coords={"time": time, "lat": [7.0], "lon": [33.0]}).to_netcdf(path)
    return path


@pytest.mark.parametrize("name,values,units,warning", [
    ("rsds", [150, 250], "W m-2", "too much light"),
    ("rsds", [12, 25], "W m-2", "Do NOT apply"),
    ("pr", [0, 2e-4], "kg m-2 s-1", "x86400"),
    ("tas", [290, 300], "K", "Kelvin"),
    ("pr", [0, 900], "mm/day", "outside plausible"),
])
def test_peek_warns(kit, tmp_path, name, values, units, warning):
    r = kit.tk("peek", write(tmp_path / "a.nc", name, values, units))
    assert r.returncode == 0, r.stderr
    assert "!!" in r.stdout and warning in r.stdout


def test_peek_is_quiet_on_good_data(kit, tmp_path):
    out = kit.tk("peek", write(tmp_path / "a.nc", "rsds", [12, 25], "MJ m-2 d-1")).stdout
    assert "rsds" in out and "!!" not in out


def test_peek_notes_noleap_calendar(kit, tmp_path):
    cftime = pytest.importorskip("cftime")
    time = [cftime.DatetimeNoLeap(2004, 2, 28), cftime.DatetimeNoLeap(2004, 3, 1)]
    assert "noleap calendar" in kit.tk("peek", write(tmp_path / "a.nc", "pr", [1, 2], "mm/day", time)).stdout


def test_peek_missing_file_fails(kit):
    assert kit.tk("peek", "nothing.nc").returncode == 1


def test_climate_merge_puts_files_in_time_order(kit, tmp_path):
    b = write(tmp_path / "b.nc", "pr", [3, 4], time=pd.date_range("2001-01-03", periods=2))
    a = write(tmp_path / "a.nc", "pr", [1, 2])
    r = kit.tk("climate", "merge", b, a, "-o", tmp_path / "o.nc")
    assert r.returncode == 0, r.stderr
    with xr.open_dataset(tmp_path / "o.nc") as ds:
        assert ds.pr.values.ravel().tolist() == [1, 2, 3, 4]


@pytest.mark.parametrize("how,expected", [("mean", [11.5, 35.5]), ("max", [23, 47]), ("sum", [276, 852])])
def test_climate_daily(kit, tmp_path, how, expected):
    src = write(tmp_path / "h.nc", "tas", range(48), "degC", pd.date_range("2001-01-01", periods=48, freq="60min"))
    r = kit.tk("climate", "daily", "--how", how, src, "-o", tmp_path / "d.nc")
    assert r.returncode == 0, r.stderr
    with xr.open_dataset(tmp_path / "d.nc") as ds:
        assert ds.tas.values.ravel().tolist() == expected
        assert ds.tas.attrs["units"] == "degC"


def test_climate_shift(kit, tmp_path):
    r = kit.tk("climate", "shift", "--hours", "-3", write(tmp_path / "a.nc", "tas", [1, 2]), "-o", tmp_path / "s.nc")
    assert r.returncode == 0, r.stderr
    with xr.open_dataset(tmp_path / "s.nc") as ds:
        assert str(ds.time.values[0])[:19] == "2000-12-31T21:00:00"


def clip(kit, tmp_path, bbox, lat):
    pytest.importorskip("yaml")
    commons = tmp_path / "raw"
    (commons / "domains/box").mkdir(parents=True)
    (commons / "domains/box/domain.yaml").write_text(f"bbox: {bbox}\n")
    lon = np.arange(0.5, 360, 1.0)
    src = tmp_path / "g.nc"
    xr.Dataset({"pr": (("lat", "lon"), np.ones((len(lat), len(lon))))}, coords={"lat": lat, "lon": lon}).to_netcdf(src)
    (tmp_path / "m.tsv").write_text(f"{src}\tMODEL\tssp245\tpr\n")
    run = lambda: kit.tk("clip_to_domain.py", "--commons", commons, "--domain", "box",
                         "--manifest", tmp_path / "m.tsv", "--source-id", "src")
    return run, commons / "climate/src/box/MODEL/ssp245/pr/g.nc"


UP = np.arange(-89.5, 90, 1.0)


@pytest.mark.parametrize("lat", [UP, UP[::-1]], ids=["south-first", "north-first"])
def test_clip_to_box_and_skip_on_rerun(kit, tmp_path, lat):
    run, out = clip(kit, tmp_path, "{north: 10, south: 5, west: 30, east: 36}", lat)
    assert "wrote=1 skipped=0 failed=0" in run().stdout
    with xr.open_dataset(out) as ds:
        assert (ds.sizes["lat"], ds.sizes["lon"]) == (5, 6)
        assert 5 < float(ds.lat.min()) and float(ds.lon.max()) < 36
    assert "wrote=0 skipped=1 failed=0" in run().stdout


def test_clip_handles_western_longitudes(kit, tmp_path):
    run, out = clip(kit, tmp_path, "{north: 10, south: 5, west: -10, east: -5}", UP)
    assert run().returncode == 0
    with xr.open_dataset(out) as ds:
        assert float(ds.lon.min()) == 350.5


def test_clip_fails_loudly_when_the_box_crosses_zero(kit, tmp_path):
    run, out = clip(kit, tmp_path, "{north: 10, south: 5, west: -5, east: 5}", UP)
    r = run()
    assert r.returncode == 1 and "empty selection" in r.stdout
    assert not out.exists()
