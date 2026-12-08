#!/usr/bin/env python3
"""Rewrite the target_id -> env-name table in src/targets.rs from MeshCore's `tools/mota/gen_targets.py`.

The firmware carries no such table; `gen_targets.py` (run in a MeshCore checkout) prints it, one
`<TARGET_ID hex>  <env name>` line per OTA-enabled PlatformIO env. Feed that output here:

    python3 <meshcore>/tools/mota/gen_targets.py | python3 scripts/update_targets.py
    python3 scripts/update_targets.py table.txt          # or from a saved copy

or simply `make targets MESHCORE=<meshcore checkout>`. Every id is re-derived from its name
(sha2-256:4(env_name), little-endian) so a malformed or mismatched line is refused, not vendored.
"""
import hashlib
import pathlib
import re
import sys

RS = pathlib.Path(__file__).resolve().parent.parent / "src" / "targets.rs"
LINE = re.compile(r"^([0-9A-Fa-f]{8})\s+(\S+)\s*$")
START = "static TABLE: &[(u32, &str)] = &[\n"


def target_id(env: str) -> int:
    return int.from_bytes(hashlib.sha256(env.encode()).digest()[:4], "little")


def main() -> int:
    src = open(sys.argv[1]) if len(sys.argv) > 1 else sys.stdin
    rows = {}
    for n, raw in enumerate(src, 1):
        line = raw.rstrip("\n")
        if not line.strip():
            continue
        m = LINE.match(line)
        if not m:
            sys.exit(f"line {n}: not '<hex id>  <env>': {line!r}")
        tid, env = int(m.group(1), 16), m.group(2)
        if tid != target_id(env):
            sys.exit(f"line {n}: id {tid:08X} != sha2-256:4({env!r}) = {target_id(env):08X}")
        rows[env] = tid
    if not rows:
        sys.exit("no table rows on input (did gen_targets.py fail? it needs `pio`)")

    text = RS.read_text()
    a = text.index(START) + len(START)
    b = text.index("];\n", a)
    body = "".join(f'    (0x{tid:08x}, "{env}"),\n'
                   for env, tid in sorted(rows.items(), key=lambda kv: kv[0].lower()))
    RS.write_text(text[:a] + body + text[b:])
    print(f"{RS.relative_to(RS.parent.parent)}: {len(rows)} targets", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
