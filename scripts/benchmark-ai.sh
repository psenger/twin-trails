#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MATCHES="${BENCHMARK_MATCHES:-200}"
WAVE_MATCHES="${BENCHMARK_WAVE_MATCHES:-100}"
BASE_SEED="${BENCHMARK_SEED:-10001}"
WEIGHTS_PATH="${BENCHMARK_WEIGHTS:-}"
SKIP_BUILD="${SKIP_BUILD:-0}"
VERIFY_DIR="/tmp/twintrails-benchmark-verify"

cd "${ROOT_DIR}"

if [[ "${SKIP_BUILD}" != "1" ]]; then
    echo "Building TwinTrailsHeadless (release)..." >&2
    swift build -c release --product TwinTrailsHeadless >/dev/null
fi

BIN="${ROOT_DIR}/.build/release/TwinTrailsHeadless"
if [[ ! -x "${BIN}" ]]; then
    echo "Error: TwinTrailsHeadless binary not found at ${BIN}" >&2
    exit 1
fi

WEIGHTS_ARGS=()
if [[ -n "${WEIGHTS_PATH}" ]]; then
    WEIGHTS_ARGS=(--weights "${WEIGHTS_PATH}")
fi

# Runs one simulate batch and prints a Markdown table row.
run_row() {
    local label="$1"
    local purple="$2"
    local green="$3"
    local matches="$4"
    local seed="$5"
    local wave_mode="$6"
    local wave_sides="${7:-}"
    local log_dir="${8:-}"

    local cmd=("${BIN}" simulate --matches "${matches}" --seed "${seed}" --wave-mode "${wave_mode}" --compass alternate --purple "${purple}" --green "${green}" --json)
    if [[ -n "${wave_sides}" ]]; then
        cmd+=(--wave-sides "${wave_sides}")
    fi
    if [[ -n "${log_dir}" ]]; then
        cmd+=(--log-dir "${log_dir}")
    fi
    if [[ "${#WEIGHTS_ARGS[@]}" -gt 0 ]]; then
        cmd+=("${WEIGHTS_ARGS[@]}")
    fi

    local json
    json="$("${cmd[@]}")"

    local pw gw ties p_vp g_vp turns
    pw="$(printf '%s\n' "${json}" | awk -F'[: ,]+' '/"purpleWins"/ {print $3}')"
    gw="$(printf '%s\n' "${json}" | awk -F'[: ,]+' '/"greenWins"/ {print $3}')"
    ties="$(printf '%s\n' "${json}" | awk -F'[: ,]+' '/"ties"/ {print $3}')"
    p_vp="$(printf '%s\n' "${json}" | awk -F'[: ,]+' '/"avgPurpleVP"/ {printf "%.2f", $3}')"
    g_vp="$(printf '%s\n' "${json}" | awk -F'[: ,]+' '/"avgGreenVP"/ {printf "%.2f", $3}')"
    turns="$(printf '%s\n' "${json}" | awk -F'[: ,]+' '/"avgTurns"/ {printf "%.1f", $3}')"
    local win_pct
    win_pct="$(awk -v w="${pw}" -v n="${matches}" 'BEGIN { printf "%.1f%%", (w / n) * 100.0 }')"

    printf '| %s | %s | %s | %s | %s | %s vs %s | %s |\n' \
        "${label}" "${pw}" "${gw}" "${ties}" "${win_pct}" "${p_vp}" "${g_vp}" "${turns}"
}

echo "## 1. Adjacent AI-Level Ladder (${MATCHES} matches per pair, random Wave mode)"
echo ""
echo "| Matchup | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |"
echo "|---|---:|---:|---:|---:|---:|---:|"
run_row "**Deshi** vs Grasshopper" deshi grasshopper "${MATCHES}" "${BASE_SEED}" random
run_row "**Tabibito** vs Deshi" tabibito deshi "${MATCHES}" "$((BASE_SEED + 1000))" random
run_row "**Takumi** vs Tabibito" takumi tabibito "${MATCHES}" "$((BASE_SEED + 2000))" random
run_row "**Sensei** vs Takumi" sensei takumi "${MATCHES}" "$((BASE_SEED + 3000))" random
run_row "**Sensei** vs Grasshopper" sensei grasshopper "${MATCHES}" "$((BASE_SEED + 4000))" random
echo ""

echo "## 2. Every AI Level vs Random Bot (${MATCHES} matches each, random Wave mode)"
echo ""
echo "| AI Level | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |"
echo "|---|---:|---:|---:|---:|---:|---:|"
run_row "**Grasshopper** (Trivial)" grasshopper random "${MATCHES}" "$((BASE_SEED + 10000))" random
run_row "**Deshi** (Novice)" deshi random "${MATCHES}" "$((BASE_SEED + 11000))" random
run_row "**Tabibito** (Traveler)" tabibito random "${MATCHES}" "$((BASE_SEED + 12000))" random
run_row "**Takumi** (Artisan)" takumi random "${MATCHES}" "$((BASE_SEED + 13000))" random
run_row "**Sensei** (Master)" sensei random "${MATCHES}" "$((BASE_SEED + 14000))" random
echo ""

echo "## 3. Every AI Level vs Heuristic Bot (${MATCHES} matches each, random Wave mode)"
echo ""
echo "| AI Level | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |"
echo "|---|---:|---:|---:|---:|---:|---:|"
run_row "**Grasshopper** (Trivial)" grasshopper heuristic "${MATCHES}" "$((BASE_SEED + 20000))" random
run_row "**Deshi** (Novice)" deshi heuristic "${MATCHES}" "$((BASE_SEED + 21000))" random
run_row "**Tabibito** (Traveler)" tabibito heuristic "${MATCHES}" "$((BASE_SEED + 22000))" random
run_row "**Takumi** (Artisan)" takumi heuristic "${MATCHES}" "$((BASE_SEED + 23000))" random
run_row "**Sensei** (Master)" sensei heuristic "${MATCHES}" "$((BASE_SEED + 24000))" random
echo ""

rm -rf "${VERIFY_DIR}"
mkdir -p "${VERIFY_DIR}/random" "${VERIFY_DIR}/manual-abb" "${VERIFY_DIR}/manual-baa" "${VERIFY_DIR}/disabled"

echo "## 4. Wave Tile Mode Verification (${WAVE_MATCHES} matches each, all logs replayed)"
echo ""
echo "| Matchup & Wave Mode | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |"
echo "|---|---:|---:|---:|---:|---:|---:|"
run_row "**Sensei** vs Grasshopper (random)" sensei grasshopper "${WAVE_MATCHES}" "$((BASE_SEED + 30000))" random "" "${VERIFY_DIR}/random"
run_row "**Sensei** vs Grasshopper (manual A,B,B)" sensei grasshopper "${WAVE_MATCHES}" "$((BASE_SEED + 31000))" manual "A,B,B" "${VERIFY_DIR}/manual-abb"
run_row "**Sensei** vs Grasshopper (manual B,A,A)" sensei grasshopper "${WAVE_MATCHES}" "$((BASE_SEED + 32000))" manual "B,A,A" "${VERIFY_DIR}/manual-baa"
run_row "**Sensei** vs Grasshopper (disabled)" sensei grasshopper "${WAVE_MATCHES}" "$((BASE_SEED + 33000))" disabled "" "${VERIFY_DIR}/disabled"
echo ""

echo "## 5. Deterministic Replay Verification"
echo ""
"${BIN}" verify "${VERIFY_DIR}"
rm -rf "${VERIFY_DIR}"
