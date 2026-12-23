#!/usr/bin/env bash
# Benchmark harness for merm compiler vs Node.js + mermaid
# Usage: ./run_bench.sh [--repeat N] [--no-node]
#
# Outputs:
# - Cold-start wall time (python3 high-res timer)
# - Peak RSS via /usr/bin/time -v
# - In-process benchmark (--bench 1000)
# - Comparison against Node.js + mermaid-cli (if installed)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
MERM_BIN="$PROJECT_ROOT/target/maraca/merm"

REPEAT=3
SKIP_NODE=0

# Parse args
while [[ $# -gt 0 ]]; do
    case $1 in
        --repeat)
            REPEAT="$2"
            shift 2
            ;;
        --no-node)
            SKIP_NODE=1
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [--repeat N] [--no-node]"
            echo "  --repeat N   Number of benchmark repetitions (default: 3)"
            echo "  --no-node    Skip Node.js comparison"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Check merm binary exists
if [[ ! -x "$MERM_BIN" ]]; then
    echo -e "${RED}ERROR:${NC} merm binary not found at $MERM_BIN"
    echo "Run 'maraca build' first."
    exit 1
fi

echo -e "${BLUE}=== merm Benchmark Harness ===${NC}"
echo "Project: $PROJECT_ROOT"
echo "Binary:  $MERM_BIN"
echo "Repeats: $REPEAT"
echo ""

# Helper: run benchmark on a single .mmd file
# Returns JSON with metrics
run_merm_benchmark() {
    local file="$1"
    local repeat_count="$2"
    
    local times=()
    local rss=()
    local bench_ms=0
    
    # Cold-start wall time + RSS
    for ((i=0; i<repeat_count; i++)); do
        # Measure wall time with python3 high-res timer
        local wall_ms
        wall_ms=$(python3 -c "
import time
import subprocess
import sys

start = time.perf_counter()
result = subprocess.run(['$MERM_BIN', '--input', '$file', '--output', '/tmp/merm_bench_$$.svg'],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        timeout=30)
end = time.perf_counter()
print(int((end - start) * 1000))
" 2>/dev/null || echo "0")
        
        times+=("$wall_ms")
        
        # Measure peak RSS with /usr/bin/time -v
        local rss_kb
        rss_kb=$(/usr/bin/time -v $MERM_BIN --input "$file" --output "/tmp/merm_bench_$$.svg" \
            2>&1 | grep "Maximum resident set size" | awk '{print $NF}' || echo "0")
        rss+=("$rss_kb")
    done
    
    # In-process benchmark (--bench 1000)
    local bench_output
    bench_output=$($MERM_BIN --input "$file" --bench 1000 2>&1 || echo "")
    bench_ms=$(echo "$bench_output" | grep -oP '(?<=bench ).*?(?= ms)' || echo "0")
    
    # Print results as JSON
    echo "{"
    echo "  \"file\": \"$(basename "$file")\","
    echo "  \"cold_start_times_ms\": [$(printf '%s,' "${times[@]}" | sed 's/,$//')],"
    echo "  \"cold_start_avg_ms\": $(python3 -c "import json; print(int(sum(${times[@]:0:$repeat_count})/$repeat_count))" 2>/dev/null || echo "0"),"
    echo "  \"peak_rss_kb\": [$(printf '%s,' "${rss[@]}" | sed 's/,$//')],"
    echo "  \"peak_rss_avg_kb\": $(python3 -c "import json; print(int(sum(${rss[@]:0:$repeat_count})/$repeat_count))" 2>/dev/null || echo "0"),"
    echo "  \"bench_1000_ms\": $bench_ms"
    echo "}"
}

# Helper: run Node.js + mermaid-cli benchmark
run_node_benchmark() {
    local file="$1"
    local repeat_count="$2"
    
    # Check if node and mermaid-cli are available
    if ! command -v node &>/dev/null; then
        echo ""
        return
    fi
    
    local times=()
    local bench_ms=0
    
    for ((i=0; i<repeat_count; i++)); do
        local wall_ms
        wall_ms=$(python3 -c "
import time
import subprocess

start = time.perf_counter()
result = subprocess.run(['npx', 'mmdc', '-i', '$file', '-o', '/tmp/merm_node_$$.svg'],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        timeout=60)
end = time.perf_counter()
print(int((end - start) * 1000))
" 2>/dev/null || echo "0")
        
        times+=("$wall_ms")
    done
    
    echo "{"
    echo "  \"file\": \"$(basename "$file")\","
    echo "  \"cold_start_times_ms\": [$(printf '%s,' "${times[@]}" | sed 's/,$//')],"
    echo "  \"cold_start_avg_ms\": $(python3 -c "import json; print(int(sum(${times[@]:0:$repeat_count})/$repeat_count))" 2>/dev/null || echo "0")"
    echo "}"
}

# Benchmark files
BENCH_FILES=(
    "$SCRIPT_DIR/small_5.mmd"
    "$SCRIPT_DIR/medium_25.mmd"
    "$SCRIPT_DIR/large_100.mmd"
    "$SCRIPT_DIR/cycle_stress_200.mmd"
    "$SCRIPT_DIR/xss_adversarial.mmd"
)

echo -e "${GREEN}Running benchmarks...${NC}"
echo ""

# Collect results
declare -a MERM_RESULTS
declare -a NODE_RESULTS

for bench_file in "${BENCH_FILES[@]}"; do
    if [[ ! -f "$bench_file" ]]; then
        echo -e "${YELLOW}SKIP:${NC} $bench_file (not found)"
        continue
    fi
    
    echo -e "${BLUE}Benchmarking:${NC} $(basename "$bench_file")"
    
    # merm benchmark
    merm_result=$(run_merm_benchmark "$bench_file" "$REPEAT")
    MERM_RESULTS+=("$merm_result")
    
    echo "$merm_result" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(f\"  merm avg: {data['cold_start_avg_ms']}ms, RSS: {data['peak_rss_avg_kb']}KB, bench: {data['bench_1000_ms']}ms\")
" 2>/dev/null || echo "  merm: see JSON above"
    
    # Node.js benchmark (if enabled)
    if [[ $SKIP_NODE -eq 0 ]] && command -v node &>/dev/null; then
        node_result=$(run_node_benchmark "$bench_file" "$REPEAT")
        if [[ -n "$node_result" ]]; then
            NODE_RESULTS+=("$node_result")
            echo "$node_result" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(f\"  node   avg: {data['cold_start_avg_ms']}ms\")
" 2>/dev/null || echo "  node: see JSON above"
        fi
    fi
    
    echo ""
done

# Summary comparison table
echo -e "${GREEN}=== Summary Comparison ===${NC}"
echo ""

if [[ ${#MERM_RESULTS[@]} -gt 0 ]]; then
    python3 << 'PYTHON_SUMMARY'
import json
import sys

merm_results = json.loads(sys.argv[1]) if sys.argv[1] else []
node_results = json.loads(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2] else []

# Build comparison table
print(f"{'File':<25} {'merm avg (ms)':<15} {'merm RSS (KB)':<15} {'merm bench (ms)':<18} {'node avg (ms)':<15}")
print("-" * 100)

for i, merm in enumerate(merm_results):
    filename = merm.get('file', 'unknown')
    merm_avg = merm.get('cold_start_avg_ms', 0)
    merm_rss = merm.get('peak_rss_avg_kb', 0)
    merm_bench = merm.get('bench_1000_ms', 0)
    
    node_avg = 0
    if i < len(node_results):
        node_avg = node_results[i].get('cold_start_avg_ms', 0)
    
    print(f"{filename:<25} {merm_avg:<15} {merm_rss:<15} {merm_bench:<18} {node_avg if node_avg else 'N/A':<15}")

PYTHON_SUMMARY "$(printf '%s\n' "${MERM_RESULTS[@]}")" "$(printf '%s\n' "${NODE_RESULTS[@]:-}")"

fi

echo ""
echo -e "${BLUE}Results saved to:${NC}"
echo "  merm metrics: (see JSON output above)"
echo "  node metrics: (see JSON output above)"
echo ""
echo -e "${GREEN}Done.${NC}"