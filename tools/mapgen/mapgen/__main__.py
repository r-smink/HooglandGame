"""Command line: python -m mapgen build [--refresh] [--only cx,cz ...]"""

from __future__ import annotations

import argparse
from pathlib import Path

from . import download
from .config import ROOT

REPO = ROOT.parents[1]


def main() -> None:
    parser = argparse.ArgumentParser(prog="mapgen")
    parser.add_argument("command", choices=["download", "build"])
    parser.add_argument("--refresh", action="store_true", help="replace the stored OSM extract with today's data")
    parser.add_argument("--work", type=Path, default=REPO / "build" / "world")
    parser.add_argument("--out", type=Path, default=REPO / "game" / "world" / "generated")
    parser.add_argument("--only", nargs="*", default=None, metavar="CX,CZ", help="build some chunks only")
    args = parser.parse_args()
    download.run(args.refresh)
    if args.command == "build":
        from . import build
        only = [tuple(int(v) for v in item.split(",")) for item in args.only] if args.only else None
        build.run(args.work, args.out, only)


if __name__ == "__main__":
    main()
