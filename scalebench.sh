#!/usr/bin/env zsh

# scalebench - profile and classify Big O scaling of a binary
# Usage: scalebench <binary> <flag> <param-name> <start> <stop> <step|2x>
# Example (linear):      scalebench ./myapp --count count 1000000 10000000 1000000
# Example (exponential): scalebench ./myapp --count count 1000 1000000 2x

set -e

# ── dependency checks ──────────────────────────────────────────────────────────

missing=()

if ! command -v hyperfine &>/dev/null; then
    missing+=("hyperfine  →  https://github.com/sharkdp/hyperfine#installation")
fi

if ! command -v python3 &>/dev/null; then
    missing+=("python3    →  https://www.python.org/downloads/")
else
    python3 - <<'PYCHECK' 2>/dev/null || missing+=(
"python3 packages: numpy, scipy, matplotlib
         install:  pip install numpy scipy matplotlib"
)
import numpy, scipy, matplotlib
PYCHECK
fi

if [[ ${#missing[@]} -gt 0 ]]; then
    echo "scalebench: missing dependencies:" >&2
    for dep in "${missing[@]}"; do
        echo "  • $dep" >&2
    done
    exit 1
fi

# ── argument parsing ───────────────────────────────────────────────────────────

if [[ $# -lt 6 ]]; then
    echo "Usage: scalebench <binary> <flag> <param-name> <start> <stop> <step|2x>"
    echo ""
    echo "  <binary>      path to the executable to benchmark"
    echo "  <flag>        CLI flag used to pass the parameter  (e.g. --count)"
    echo "  <param-name>  name for the parameter variable      (e.g. count)"
    echo "  <start>       first parameter value"
    echo "  <stop>        last parameter value (inclusive)"
    echo "  <step|2x>     numeric step for linear scan, or '2x' for doubling"
    echo ""
    echo "Examples:"
    echo "  scalebench ./myapp --size size 1000 10000 1000"
    echo "  scalebench ./myapp --size size 1000 1000000 2x"
    exit 1
fi

BINARY=$1
FLAG=$2
PARAM=$3
START=$4
STOP=$5
STEP=$6

if [[ ! -x $BINARY ]]; then
    echo "scalebench: '$BINARY' not found or not executable" >&2
    exit 1
fi

if [[ $STEP != "2x" ]] && ! [[ $STEP =~ ^[0-9]+$ ]]; then
    echo "scalebench: <step> must be a positive integer or '2x'" >&2
    exit 1
fi

RESULTS_JSON=$(mktemp /tmp/scalebench_XXXXXX)
PLOT_FILE="scaling_$(basename $BINARY)_$(date +%Y%m%d_%H%M%S).png"

# ensure temp file is removed on exit
trap 'rm -f "$RESULTS_JSON"' EXIT

# ── benchmarking ───────────────────────────────────────────────────────────────

echo "📊 Running benchmarks..."

if [[ $STEP == "2x" ]]; then
    vals=$START
    n=$START
    while (( n * 2 <= STOP )); do
        n=$(( n * 2 ))
        vals="$vals,$n"
    done
    hyperfine \
        --parameter-list $PARAM $vals \
        --warmup 3 \
        --export-json "$RESULTS_JSON" \
        "$BINARY $FLAG {$PARAM}"
else
    hyperfine \
        --parameter-scan $PARAM $START $STOP --parameter-step-size $STEP \
        --warmup 3 \
        --export-json "$RESULTS_JSON" \
        "$BINARY $FLAG {$PARAM}"
fi

# ── analysis ───────────────────────────────────────────────────────────────────

echo "🔍 Analyzing scaling behavior..."
python3 <<EOF
import json
import sys
import numpy as np
import matplotlib.pyplot as plt
from scipy.optimize import curve_fit

with open('$RESULTS_JSON') as f:
    data = json.load(f)

ns = []
times = []
for result in data['results']:
    ns.append(int(result['parameters']['$PARAM']))
    times.append(result['mean'])

if len(ns) < 3:
    print("scalebench: need at least 3 data points for curve fitting", file=sys.stderr)
    sys.exit(1)

ns = np.array(ns)
times = np.array(times)

def o_n(n, a):      return a * n
def o_nlogn(n, a):  return a * n * np.log(n)
def o_n2(n, a):     return a * n**2

fits   = {'O(n)': o_n, 'O(n log n)': o_nlogn, 'O(n²)': o_n2}
colors = {'O(n)': 'green', 'O(n log n)': 'orange', 'O(n²)': 'red'}
residuals = {}

plt.figure(figsize=(10, 6))
plt.scatter(ns, times, color='black', label='measured', zorder=5)

for name, fn in fits.items():
    try:
        popt, _ = curve_fit(fn, ns, times, maxfev=10000)
        predicted = fn(ns, *popt)
        residuals[name] = np.sum((times - predicted) ** 2)
        plt.plot(ns, predicted, label=name, color=colors[name])
    except RuntimeError:
        print(f"  (could not fit {name})")

if not residuals:
    print("scalebench: no models could be fit to the data", file=sys.stderr)
    sys.exit(1)

best_fit = min(residuals, key=residuals.get)
plt.title(f'Scaling: $(basename $BINARY) ($PARAM) — best fit: {best_fit}')
plt.xlabel('$PARAM')
plt.ylabel('time (seconds)')
plt.legend()
plt.tight_layout()
plt.savefig('$PLOT_FILE')

print(f"\n✅ Best fit: {best_fit}")
print("Residuals (lower = better fit):")
for name, r in sorted(residuals.items(), key=lambda x: x[1]):
    marker = " ← best" if name == best_fit else ""
    print(f"  {name}: {r:.2e}{marker}")
EOF

echo "\n📈 Chart saved to $PLOT_FILE"
