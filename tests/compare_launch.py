"""Check the in-game launch against a physically separate runway.

On the game straight the input arrives through Driver.apply. On the runway
the torque command goes to Car.controls at the physics callback. Allow for
that ordering and the lightly sloped, discrete tyre contact surface. The
physics runs at 120 Hz. Only the common 5 Hz sample clocks are compared.
"""
import csv
import json
import math
import sys
from pathlib import Path


def read(path):
    with path.open(encoding="utf-8", newline="") as file:
        yield from csv.DictReader(file)


def require(ok, description):
    if not ok:
        raise ValueError(description)


def compare(root):
    entries = json.loads((Path(__file__).resolve().parents[1] / "data/mumbai/fleet.json").read_text(encoding="utf-8"))
    fleet = {row["id"]: row for row in entries}
    launches = json.loads((root / "launch.json").read_text(encoding="utf-8"))
    require(launches["failures"] == 0, "Incomplete in-game acceleration run")
    bench = {(row["vehicle"], round(float(row["seconds"]) * 120)):float(row["km_h"])
             for row in read(root / "powertrain.csv")}
    drives = {(row["model"], int(row["tick"])):row for row in read(root / "launch.csv")}
    runs = {row["vehicle"]:row for row in launches["drives"]}
    require(fleet.keys() == runs.keys(), "The launch checks must include each model")
    final = []
    for model, spec in fleet.items():
        run = runs[model]
        require(run["ticks"] == 840 and 0 <= run["started"] < .44, model + " fixture must start from rest")
        diffs = []
        for tick in range(24,841,24):
            reference = bench[model, tick]
            game = float(drives[model,tick]["km_h"])
            err = abs(reference - game)
            require(math.isfinite(err) and err < 1.1, f"{model} speed mismatch at tick {tick}")
            diffs.append(err)
        require(abs(run["km_h"] - game) < .001, model + " speed trace did not match summary")
        final.append(dict(vehicle=model,name=spec["name"],samples=len(diffs),
                          game_7s_kmh=game, runway_7s_kmh=reference,
                          max_difference_kmh=max(diffs),difference_at_7s_kmh=diffs[-1],
                          metres=run["metres"],gear=run["gear"]))
    with (root / "launch-comparison.csv").open("w", encoding="utf-8", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=final[0].keys())
        writer.writeheader()
        writer.writerows(final)
    print("LAUNCH_COMPARISON_OK", sum(q["samples"] for q in final), "samples",
          "peak difference", round(max(q["max_difference_kmh"] for q in final),4), "km/h")


if __name__ == "__main__":
    compare(Path(sys.argv[1]))
