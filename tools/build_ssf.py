"""Bundle src modules into sigmaandskibidifights.lua (ASCII, LF, no BOM)."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
OUT = ROOT / "sigmaandskibidifights.lua"

HEADER = """--[[
  SigmaAndSkibidi Fights
  TSB auto-fight script with a humanized auto block and a self-learning fight brain.

  Auto Block: Original work by Ayer (@aristooey)
  Source: https://gitlab.com/aristooey/open-source
  License: MIT License with Attribution Requirement (see LICENSE)

  This file keeps the credit "Original work by Ayer (@aristooey)" visibly in the
  script interface (Home tab, Settings tab, sidebar footer) and in the repository
  README and LICENSE.
]]

"""

MODULES = [
    "build_header.lua",
    "humanize.luau",
    "world.luau",
    "input.luau",
    "recorder.luau",
    "autoblock.luau",
    "brain.luau",
    "extras.luau",
    "gui.luau",
    "main.luau",
]


def read_module(name: str, required: bool = True) -> str:
    path = SRC / name
    if not path.exists():
        if required:
            raise SystemExit(f"missing module: {path}")
        return ""
    text = path.read_text(encoding="utf-8")
    if text.startswith("\ufeff"):
        text = text[1:]
    return text.replace("\r\n", "\n").replace("\r", "\n").rstrip("\n") + "\n"


def main() -> int:
    parts = [HEADER]
    for name in MODULES:
        parts.append(f"-- module: {name}\n")
        body = read_module(name)
        if name in ("build_header.lua", "main.luau"):
            parts.append(body)
        else:
            parts.append("do\n" + body + "end\n")
        parts.append("\n")
    bundle = "".join(parts).rstrip("\n") + "\n"
    raw = bundle.encode("ascii", errors="strict")
    if b"\r" in raw:
        raise SystemExit("bundle contains CR bytes")
    OUT.write_bytes(raw)
    print(f"wrote {OUT} ({len(raw)} bytes, {bundle.count(chr(10))} lines)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
