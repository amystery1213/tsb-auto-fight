"""Concatenate selected src modules to a temp file and run luau-compile + luau-lsp."""
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
BENCH = ROOT / "bench-auto" / "luau"


def main() -> int:
    failed = False
    names = sys.argv[1:] or ["build_header.lua", "humanize.luau", "world.luau", "input.luau",
                             "recorder.luau", "autoblock.luau", "brain.luau", "extras.luau",
                             "gui.luau", "main.luau"]
    parts = []
    for name in names:
        path = SRC / name
        if not path.exists():
            print(f"skip missing {name}")
            continue
        text = path.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
        if name not in ("build_header.lua", "main.luau"):
            text = "do\n" + text + "\nend"
        parts.append(text)
    bundle = "\n".join(parts) + "\n"
    out = Path(tempfile.gettempdir()) / "ssf_partial.luau"
    out.write_bytes(bundle.encode("ascii"))
    print(f"wrote {out} ({len(bundle)} bytes)")

    compile_cmd = [str(BENCH / "luau-compile.exe"), "--binary", str(out)]
    comp = subprocess.run(compile_cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print("compile exit:", comp.returncode)
    if comp.returncode != 0:
        failed = True
        print((comp.stderr or comp.stdout)[:4000])

    base = [str(BENCH / "lsp" / "luau-lsp.exe"), "analyze", "--platform=roblox",
            f"--definitions={BENCH / 'globalTypes.d.luau'}",
            f"--definitions={BENCH / 'executor.d.luau'}", str(out)]
    for label, extra in [("default", []), ("solverv2", ["--flag:LuauSolverV2=True"])]:
        res = subprocess.run(base[:2] + extra + base[2:], capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = [ln for ln in (res.stdout + res.stderr).splitlines() if not ln.startswith("[INFO]")]
        print(f"analyze-{label} exit:", res.returncode)
        if res.returncode != 0:
            failed = True
        for ln in lines[-40:]:
            print("  ", ln)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
