# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
import os
import re
import shlex
import subprocess
import sys
from pathlib import Path

swift_dir, llvm_dir, pkg_work = map(Path, sys.argv[1:4])

exclude_obj = re.compile(r"/driver(\.cpp)?\.o$|/lld\.cpp\.o$|/lld-driver\.cpp\.o$")

def expand_tokens(raw_tokens, build_dir: Path):
    expanded = []
    for tok in raw_tokens:
        if tok.startswith("@") and len(tok) > 1:
            rsp = Path(tok[1:])
            if not rsp.is_absolute():
                rsp = build_dir / rsp
            if rsp.is_file():
                expanded.extend(expand_tokens(shlex.split(rsp.read_text()), build_dir))
                continue
        expanded.append(tok)
    return expanded

def parse_link_cmd(build_dir: Path, target: str):
    out = subprocess.check_output(
        ["ninja", "-C", str(build_dir), "-t", "commands", target],
        text=True,
    )
    lines = [ln.strip() for ln in out.splitlines() if ln.strip()]
    assert lines, f"No ninja commands for {target}"
    # Split compound ninja commands (e.g. `: && clang++ ... && :`) into segments
    # and select the link segment with the most .a/.o inputs.
    tokens = shlex.split(lines[-1])
    segments = [[]]
    for tok in tokens:
        if tok in ("&&", ";", "||"):
            segments.append([])
        else:
            segments[-1].append(tok)

    best_inputs, best_flags = [], []
    for seg in segments:
        seg_tokens = expand_tokens(seg, build_dir)
        inputs = []
        sys_flags = []
        i = 0
        while i < len(seg_tokens):
            tok = seg_tokens[i]
            if tok == "-o":
                i += 2
                continue
            if tok == "-framework" and i + 1 < len(seg_tokens):
                sys_flags.append(("-framework", seg_tokens[i + 1]))
                i += 2
                continue
            if tok == "-L" and i + 1 < len(seg_tokens):
                sys_flags.append(("-L", seg_tokens[i + 1]))
                i += 2
                continue
            if tok.startswith("-L"):
                sys_flags.append((tok,))
                i += 1
                continue
            if tok.startswith("-l"):
                sys_flags.append((tok,))
                i += 1
                continue
            if tok.endswith(".tbd"):
                p = tok if os.path.isabs(tok) else str((build_dir / tok).resolve())
                sys_flags.append((p,))
                i += 1
                continue
            if tok.endswith(".a") or tok.endswith(".o"):
                p = tok if os.path.isabs(tok) else str((build_dir / tok).resolve())
                if not exclude_obj.search(p):
                    inputs.append(p)
                i += 1
                continue
            i += 1
        if len(inputs) > len(best_inputs):
            best_inputs, best_flags = inputs, sys_flags
    assert best_inputs, f"No static inputs found in ninja link command for {target}"
    return best_inputs, best_flags

swift_inputs, swift_flags = parse_link_cmd(swift_dir, "swift-frontend")
lld_inputs, lld_flags = parse_link_cmd(llvm_dir, "lld")

# Add all non-test Clang & LLVM static libs built for iOS arm64 so
# otc_clang (Driver + FrontendTool + CodeGen + Rewrite + ExtractAPI)
# resolves every transitive symbol; -Wl,-dead_strip discards unused code.
clang_inputs = []
llvm_lib_dir = llvm_dir / "lib"
for pattern in ("libclang*.a", "libLLVM*.a"):
    for p in sorted(llvm_lib_dir.glob(pattern)):
        if p.is_file() and "Test" not in p.name and "gtest" not in p.name and "gmock" not in p.name:
            clang_inputs.append(str(p.resolve()))

seen_inputs = set()
ordered_inputs = []
for p in swift_inputs + lld_inputs + clang_inputs:
    if p not in seen_inputs:
        seen_inputs.add(p)
        ordered_inputs.append(p)

seen_flags = set()
ordered_flags = []
for item in swift_flags + lld_flags:
    if item not in seen_flags:
        seen_flags.add(item)
        ordered_flags.extend(item)

assert ordered_inputs, "Failed to extract static inputs from ninja commands"
(pkg_work / "inputs.rsp").write_text("\n".join(shlex.quote(p) for p in ordered_inputs) + "\n")
(pkg_work / "sysflags.rsp").write_text("\n".join(shlex.quote(f) for f in ordered_flags) + "\n")
print(f"Extracted {len(ordered_inputs)} static inputs and {len(ordered_flags)} link flag tokens")
