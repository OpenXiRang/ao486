#!/usr/bin/env bash
set -euo pipefail
out="${1:-/tmp/ao486_smoke}"
mkdir -p "$out"
root="$(cd "$(dirname "$0")/.." && pwd)"

YOSYS_BIN=""
for cand in "${YOSYS:-}" "$HOME/tools/oss-cad-suite/bin/yosys" "$(command -v yosys 2>/dev/null || true)"; do
  if [ -n "$cand" ] && [ -x "$cand" ]; then
    YOSYS_BIN="$cand"
    break
  fi
done
if [ -z "$YOSYS_BIN" ]; then
  mkdir -p "$HOME/tools"
  if [ ! -x "$HOME/tools/oss-cad-suite/bin/yosys" ]; then
    curl -fsSL -o /tmp/oss-cad-suite.tgz "https://github.com/YosysHQ/oss-cad-suite-build/releases/download/2026-12-08/oss-cad-suite-linux-x64-20261208.tgz"
    tar -xzf /tmp/oss-cad-suite.tgz -C "$HOME/tools"
    rm -f /tmp/oss-cad-suite.tgz
  fi
  YOSYS_BIN="$HOME/tools/oss-cad-suite/bin/yosys"
fi

mapfile -t rtls < <(find "$root/third_party/ao486/rtl/ao486" -name "*.v" ! -path "*/autogen/*" ! -name "defines.v" | sort)
mapfile -t coms < <(find "$root/third_party/ao486/rtl/common" -maxdepth 1 -name "*.v" | sort)

"$YOSYS_BIN" -q -p "read_verilog -defer -DSYNTHESIS -I$root/third_party/ao486/rtl/ao486 ${rtls[*]} ${coms[*]}; hierarchy -top ao486; proc; write_verilog -noattr $out/ao486_ys.v"
verilator --binary --timing -j 0 \
  -Wno-lint -Wno-UNOPTFLAT -Wno-BLKANDNBLK -Wno-BLKSEQ -Wno-fatal \
  --Mdir "$out/obj" -o "$out/sim" --top-module tb_smoke \
  "$out/ao486_ys.v" "$root/htest/tb_smoke.sv"
"$out/sim" | tee "$out/sim.log"
grep -q "^AO486_SMOKE_PASS " "$out/sim.log"
