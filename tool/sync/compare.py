"""Compare the per-second fingerprints of the sync probe across platforms (plan Z6b, step 0).

Usage: python tool/sync/compare.py DIR
DIR holds one <platform>.txt per run, lines "second fingerprint". Exits 1 when any
platform differs from the first file (sorted by name) or a run is short.
"""

import sys
from pathlib import Path


def load(path: Path) -> list[str]:
    return [line.split()[1] for line in path.read_text().splitlines() if line.strip()]


def main(argv: list[str]) -> int:
    files = sorted(Path(argv[1]).glob("*.txt"))
    if len(files) < 2:
        print(f"need at least two runs, found {len(files)}")
        return 1
    runs = {f.stem: load(f) for f in files}
    ref_name = files[0].stem
    ref = runs[ref_name]
    ok = True
    print(f"reference: {ref_name}, {len(ref)} s, last {ref[-1] if ref else '-'}")
    for name, prints in runs.items():
        if name == ref_name:
            continue
        first = next((i for i, (a, b) in enumerate(zip(ref, prints)) if a != b), None)
        if first is not None:
            ok = False
            print(f"{name}: DIFFERS from second {first + 1} ({prints[first]} vs {ref[first]})")
        elif len(prints) != len(ref):
            ok = False
            print(f"{name}: same for {min(len(prints), len(ref))} s but length {len(prints)} vs {len(ref)}")
        else:
            print(f"{name}: same, {len(prints)} s")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
