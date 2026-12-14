"""Compare identical 120 Hz control schedules under different process rates."""
import json
from pathlib import Path
import sys


def review(folder):
    suites = [json.loads((folder/f"session{fps}.json").read_text()) for fps in (30, 60, 120)]
    baseline = suites[-1]
    names = baseline["columns"].split(",")
    diff = [0.0] * len(names)
    identical = True
    for suite, fps in zip(suites, (30, 60, 120)):
        assert suite["fixed_fps"] == fps and suite["physics_hz"] == 120
        assert not suite["failures"] and suite["checks"] == baseline["checks"]
        assert len(suite["samples"]) == len(baseline["samples"]) == 67
        identical &= suite["samples"] == baseline["samples"]
        for pos, (observed, reference) in enumerate(zip(suite["samples"], baseline["samples"]), 1):
            assert observed[0] == reference[0] == pos * 12
            assert len(observed) == len(reference) == len(names)
            for i, (a, b) in enumerate(zip(observed, reference)):
                diff[i] = max(diff[i], abs(a - b))
    # Same CPU, solver, driver, route and physics clock in all three runs.
    # Permit only very small differences in the stored floating point values.
    for tolerance, error, name in zip((0, .001, .001, .001, 1e-5, .001, .001, 2., 2.), diff, names):
        if error > tolerance:
            raise ValueError(f"{name} varies with process cadence by {error}, allowed {tolerance}")
    return dict(engine=baseline["version"], physics_hz=120, fixed_fps=[30, 60, 120],
                checks_per_run=baseline["checks"], correction_ticks=804, samples_per_run=67,
                samples_identical=identical, maximum_difference=dict(zip(names, diff)))


if __name__ == "__main__":
    path = Path(sys.argv[1])
    result = review(path)
    (path/"cadence.json").write_text(json.dumps(result, indent=2)+"\n")
    print("CADENCE_OK", result["checks_per_run"], "assertions per replay. Identical samples", result["samples_identical"])
