#!/usr/bin/env bash
# Ultra Resource Benchmark — Mide consumo real del sistema y apps DylanOS
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
DURATION="${DURATION:-10}"
OUTPUT_FORMAT="${OUTPUT_FORMAT:-table}"
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
log_info()  { echo -e "${BLUE}[INFO]${NC} $*"; }
log_ok()    { echo -e "${GREEN}[OK]${NC} $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*"; }

get_rss_kb() { local pid=$1; [[ -r /proc/$pid/status ]] && awk '/VmRSS:/ {print $2}' /proc/$pid/status || echo 0; }

get_cpu_percent() {
    local pid=$1 duration=$2 clk_tck=$(getconf CLK_TCK 2>/dev/null || echo 100)
    [[ -r /proc/$pid/stat ]] || { echo 0; return; }
    local stat1=$(cat /proc/$pid/stat)
    local utime1=$(echo "$stat1" | awk '{print $14}') stime1=$(echo "$stat1" | awk '{print $15}')
    sleep "$duration"
    local stat2=$(cat /proc/$pid/stat 2>/dev/null || echo "")
    local utime2=$(echo "$stat2" | awk '{print $14}') stime2=$(echo "$stat2" | awk '{print $15}')
    local total=$(( (utime2 - utime1) + (stime2 - stime1) )) elapsed=$(( duration * clk_tck ))
    (( elapsed > 0 )) && echo $(( total * 100 / elapsed )) || echo 0
}

get_gpu_percent() {
    command -v nvidia-smi >/dev/null && nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -d ' ' && return
    command -v intel_gpu_top >/dev/null && timeout 2 intel_gpu_top -J 2>/dev/null | jq -r '.[0].engines.Render.busy // 0' 2>/dev/null && return
    echo "N/A"
}

get_system_mem() { free -b | awk '/Mem:/ {print $2, $3, $4, $7}'; }
get_dylanos_pids() { pgrep -f "$1" 2>/dev/null | tr '\n' ' '; }

benchmark_system_idle() {
    log_info "Midiendo sistema en idle (${DURATION}s)..."
    sleep 2
    local mem_info=$(get_system_mem)
    local total_b=$(echo "$mem_info" | awk '{print $1}')
    local used_b=$(echo "$mem_info" | awk '{print $2}')
    local avail_b=$(echo "$mem_info" | awk '{print $4}')
    local total_mb=$(( total_b / 1024 / 1024 ))
    local used_mb=$(( used_b / 1024 / 1024 ))
    local avail_mb=$(( avail_b / 1024 / 1024 ))
    local cpu_idle=$(mpstat 1 1 2>/dev/null | awk '/Average:/ {print 100 - $NF}' || echo "N/A")
    local gpu=$(get_gpu_percent)
    cat <<EOJ
{
  "system_idle": {
    "ram_total_mb": $total_mb, "ram_used_mb": $used_mb, "ram_available_mb": $avail_mb,
    "cpu_percent": $cpu_idle, "gpu_percent": "$gpu", "swap_mb": $(free -m | awk '/Swap:/ {print $3}'),
    "pass_ram": $( [[ $used_mb -le 300 ]] && echo true || echo false ),
    "pass_cpu": $( [[ "${cpu_idle%.*}" -le 3 ]] && echo true || echo false ),
    "pass_gpu": $( [[ "$gpu" != "N/A" && "${gpu%.*}" -le 3 ]] && echo true || echo false )
  }
}
EOJ
}

benchmark_app() {
    local name=$1 exec_pattern=$2 ram_limit_mb=${3:-200} cpu_limit=${4:-3} gpu_limit=${5:-1}
    log_info "Midiendo $name..."
    local pids=$(get_dylanos_pids "$exec_pattern")
    if [[ -z "$pids" ]]; then
        log_warn "$name no está corriendo"
        echo "{\"name\": \"$name\", \"running\": false, \"ram_mb\": 0, \"cpu_percent\": 0, \"gpu_percent\": \"N/A\", \"pass_ram\": true, \"pass_cpu\": true, \"pass_gpu\": true}"
        return
    fi
    local main_pid="" max_rss=0
    for pid in $pids; do
        local rss=$(get_rss_kb "$pid")
        (( rss > max_rss )) && { max_rss=$rss; main_pid=$pid; }
    done
    local ram_mb=$(( max_rss / 1024 ))
    local cpu_pct=$(get_cpu_percent "$main_pid" "$DURATION")
    local gpu_pct=$(get_gpu_percent)
    echo "{\"name\": \"$name\", \"running\": true, \"pid\": $main_pid, \"ram_mb\": $ram_mb, \"cpu_percent\": $cpu_pct, \"gpu_percent\": \"$gpu_pct\", \"pass_ram\": $( [[ $ram_mb -le $ram_limit_mb ]] && echo true || echo false ), \"pass_cpu\": $( [[ $cpu_pct -le $cpu_limit ]] && echo true || echo false ), \"pass_gpu\": $( [[ \"$gpu_pct\" != \"N/A\" && \"${gpu_pct%.*}\" -le $gpu_limit ]] && echo true || echo false )}"
}

benchmark_all_apps() {
    benchmark_app "Configuration" "dylanos-configuration" 200 3 1
    benchmark_app "Store" "dylanos-store" 200 3 1
    benchmark_app "Explorer" "dylanos-explorer" 200 3 1
    benchmark_app "ControlCenter" "ControlCenter" 200 3 1
    benchmark_app "Calculator" "calculator" 200 3 1
    benchmark_app "Process" "dylanos-process" 200 3 1
    benchmark_app "SessionReveal" "dylanos-reveal-daemon" 200 3 1
    benchmark_app "Spotlight" "dylanos-spotlight" 200 3 1
    benchmark_app "Workspace" "dylanos.*workspace" 200 3 1
    local plasmashell_pids=$(get_dylanos_pids "plasmashell")
    if [[ -n "$plasmashell_pids" ]]; then
        local max_rss=0 first_pid=$(echo $plasmashell_pids | awk '{print $1}')
        for pid in $plasmashell_pids; do local rss=$(get_rss_kb "$pid"); (( rss > max_rss )) && max_rss=$rss; done
        local ram_mb=$(( max_rss / 1024 )) cpu_pct=$(get_cpu_percent "$first_pid" "$DURATION")
        echo "{\"name\": \"PlasmaShell (widgets)\", \"running\": true, \"ram_mb\": $ram_mb, \"cpu_percent\": $cpu_pct, \"gpu_percent\": \"$(get_gpu_percent)\", \"pass_ram\": $( [[ $ram_mb -le 300 ]] && echo true || echo false ), \"pass_cpu\": $( [[ $cpu_pct -le 5 ]] && echo true || echo false ), \"pass_gpu\": true}"
    fi
}

main() {
    log_info "=== Ultra Resource Benchmark ==="
    log_info "Duración: ${DURATION}s | Formato: $OUTPUT_FORMAT"
    local system_json=$(benchmark_system_idle)
    local apps_json=$(benchmark_all_apps)
    if [[ "$OUTPUT_FORMAT" == "json" ]]; then
        echo "{"
        echo "  \"timestamp\": \"$(date -Iseconds)\","
        echo "  \"duration_sec\": $DURATION,"
        echo "  $system_json,"
        echo "  \"apps\": ["
        echo "$apps_json" | sed 's/^/    /' | sed '$s/,$//'
        echo "  ]"
        echo "}"
    else
        echo
        printf "%-25s %8s %8s %10s %6s %6s %6s\n" "COMPONENTE" "RAM(MB)" "CPU(%)" "GPU(%)" "RAM✓" "CPU✓" "GPU✓"
        printf "%-25s %8s %8s %10s %6s %6s %6s\n" "-------------------------" "--------" "--------" "----------" "------" "------" "------"
        local sys_ram=$(echo "$system_json" | jq -r '.system_idle.ram_used_mb')
        local sys_cpu=$(echo "$system_json" | jq -r '.system_idle.cpu_percent')
        local sys_gpu=$(echo "$system_json" | jq -r '.system_idle.gpu_percent')
        local sys_ram_pass=$(echo "$system_json" | jq -r '.system_idle.pass_ram')
        local sys_cpu_pass=$(echo "$system_json" | jq -r '.system_idle.pass_cpu')
        local sys_gpu_pass=$(echo "$system_json" | jq -r '.system_idle.pass_gpu')
        printf "%-25s %8s %8s %10s %6s %6s %6s\n" "SISTEMA (idle)" "$sys_ram" "$sys_cpu" "$sys_gpu" "$sys_ram_pass" "$sys_cpu_pass" "$sys_gpu_pass"
        echo "$apps_json" | jq -c '.' | while read -r app; do
            local name=$(echo "$app" | jq -r '.name') running=$(echo "$app" | jq -r '.running')
            if [[ "$running" == "false" ]]; then
                printf "%-25s %8s %8s %10s %6s %6s %6s\n" "$name" "-" "-" "-" "N/A" "N/A" "N/A"
            else
                local ram=$(echo "$app" | jq -r '.ram_mb') cpu=$(echo "$app" | jq -r '.cpu_percent') gpu=$(echo "$app" | jq -r '.gpu_percent')
                local pram=$(echo "$app" | jq -r '.pass_ram') pcpu=$(echo "$app" | jq -r '.pass_cpu') pgpu=$(echo "$app" | jq -r '.pass_gpu')
                printf "%-25s %8s %8s %10s %6s %6s %6s\n" "$name" "$ram" "$cpu" "$gpu" "$pram" "$pcpu" "$pgpu"
            fi
        done
        echo
        local total_pass=true
        echo "$system_json" | jq -r '.system_idle | .pass_ram, .pass_cpu, .pass_gpu' | while read -r p; do [[ "$p" == "false" ]] && total_pass=false; done
        echo "$apps_json" | jq -c '.' | while read -r app; do echo "$app" | jq -r '.pass_ram, .pass_cpu, .pass_gpu' | while read -r p; do [[ "$p" == "false" ]] && total_pass=false; done; done
        if [[ "$total_pass" == "true" ]]; then log_ok "TODOS LOS LÍMITES ULTRA RESOURCE CUMPLIDOS ✓"; else log_error "ALGUNOS LÍMITES NO CUMPLIDOS — Revisar componentes marcados"; fi
    fi
}

for cmd in jq mpstat free pgrep awk; do command -v "$cmd" >/dev/null || { log_error "Falta $cmd"; exit 1; }; done
main "$@"
