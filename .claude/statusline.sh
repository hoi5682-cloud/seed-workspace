#!/bin/bash
# ============================================================================
# Claude Code Statusline — Small (2-line) Edition
# ============================================================================
# Line 1: 🧠 Model ⚡effort 💡 │ 🌿branch🚧 │ 📂 ~/path
# Line 2: 📝 ████░░░░░░ 44% │ 🚀 5H ███░░░░░░░ 31% (2h10m) · 7D ██████░░░░ 58% (Mon)
# Line 3: 📓 오늘 노트 — 없음 / 완료한 일 비었음 / 완료한 일 N줄
# Derived from awesome-statusline.sh v1.0.3 (same gradients, compact)
# jq·python 없이 bash만 쓴다 — 윈도우 Git Bash에는 jq가 없고, 세팅 전엔 python도 없을 수 있다.
# ============================================================================

input=$(cat)

# ── JSON 읽기 (bash만) ──────────────────────────────────────────────────────
# Claude Code가 주는 값은 얕다: 객체 안 객체 한 겹(rate_limits.five_hour 등)까지만 읽으면 된다.
# obj KEY [TEXT]  : TEXT 안에서 "KEY": { … } 의 안쪽(중괄호 없는 한 겹)을 낸다
# val KEY [TEXT]  : TEXT 안에서 "KEY": 값 — 글자면 따옴표 안(\\ → \, \" → "), 숫자·true·null이면 그대로
obj() {
    local re="\"$1\"[[:space:]]*:[[:space:]]*\{([^{}]*)\}"
    [[ ${2-$input} =~ $re ]] && printf '%s' "${BASH_REMATCH[1]}"
}
val() {
    local t="${2-$input}" re_s="\"$1\"[[:space:]]*:[[:space:]]*\"(([^\"\\]|\\\\.)*)\"" re_n="\"$1\"[[:space:]]*:[[:space:]]*([-0-9.eE+]+|true|false|null)"
    if [[ $t =~ $re_s ]]; then
        local v="${BASH_REMATCH[1]}"; v="${v//\\\"/\"}"; v="${v//\\\\/\\}"; printf '%s' "$v"
    elif [[ $t =~ $re_n ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
    fi
}
int() { local v="${1%%.*}"; [[ $v =~ ^-?[0-9]+$ ]] && printf '%s' "$v" || printf '%s' "${2:-0}"; }

MODEL=$(val display_name "$(obj model)"); MODEL=${MODEL:-Unknown}
WS=$(obj workspace)
CURRENT_DIR=$(val current_dir "$WS"); CURRENT_DIR=${CURRENT_DIR:-.}
PROJECT_DIR=$(val project_dir "$WS"); PROJECT_DIR=${PROJECT_DIR:-$CURRENT_DIR}
CONTEXT_SIZE=$(int "$(val context_window_size "$input")" 200000)
CURRENT_USAGE=$(obj current_usage)
FIVE=$(obj five_hour); SEVEN=$(obj seven_day)
FIVE_HOUR_PCT=$(val used_percentage "$FIVE")
FIVE_HOUR_RESET=$(val resets_at "$FIVE")
SEVEN_DAY_PCT=$(val used_percentage "$SEVEN")
SEVEN_DAY_RESET=$(val resets_at "$SEVEN")

RESET="\033[0m"
BOLD="\033[1m"
CLR="\033[K"
C_PINK="\033[38;2;245;194;231m"
C_LAVENDER="\033[38;2;180;190;254m"
C_SKY="\033[38;2;137;220;235m"
C_TEXT="\033[38;2;205;214;244m"
C_PEACH="\033[38;2;250;179;135m"
C_OVERLAY="\033[38;2;108;112;134m"

# Context gradient: Latte Yellow(0%) → Latte Red(50%) → Mauve(100%)
get_context_gradient_color() {
    local pct=$1 r g b
    if [[ $pct -lt 50 ]]; then
        local t=$((pct * 2))
        r=$((223 + (210 - 223) * t / 100)); g=$((142 + (15 - 142) * t / 100)); b=$((29 + (57 - 29) * t / 100))
    else
        local t=$(((pct - 50) * 2))
        r=$((210 + (136 - 210) * t / 100)); g=$((15 + (57 - 15) * t / 100)); b=$((57 + (239 - 57) * t / 100))
    fi
    echo "$r;$g;$b"
}

# Usage gradient: Mocha Green → Latte Teal → Latte Blue
get_usage_gradient_color() {
    local pct=$1 r g b
    if [[ $pct -lt 50 ]]; then
        local t=$((pct * 2))
        r=$((166 + (23 - 166) * t / 100)); g=$((227 + (146 - 227) * t / 100)); b=$((161 + (153 - 161) * t / 100))
    else
        local t=$(((pct - 50) * 2))
        r=$((23 + (30 - 23) * t / 100)); g=$((146 + (102 - 146) * t / 100)); b=$((153 + (245 - 153) * t / 100))
    fi
    echo "$r;$g;$b"
}

# Gradient progress bar (same as big version)
generate_progress_bar() {
    local pct=$1 width=$2 gradient_type=$3 bar=""
    local filled=$(( (pct * width + 50) / 100 ))
    [[ $filled -gt $width ]] && filled=$width
    local end_color
    if [[ "$gradient_type" == "context" ]]; then
        end_color=$(get_context_gradient_color "$pct")
    else
        end_color=$(get_usage_gradient_color "$pct")
    fi
    for ((i=0; i<filled; i++)); do
        local block_pct=$((i * 100 / width))
        local color
        if [[ "$gradient_type" == "context" ]]; then
            color=$(get_context_gradient_color "$block_pct")
        else
            color=$(get_usage_gradient_color "$block_pct")
        fi
        bar+="\033[38;2;${color}m█"
    done
    local empty=$((width - filled))
    for ((i=0; i<empty; i++)); do
        bar+="\033[38;2;${end_color}m░"
    done
    bar+="$RESET"
    printf "%b" "$bar"
}

# Model with emoji
case "$MODEL" in
    *Opus*) MODEL_DISPLAY="🧠 ${C_PINK}${MODEL}${RESET}" ;;
    *Sonnet*) MODEL_DISPLAY="🎵 ${C_LAVENDER}${MODEL}${RESET}" ;;
    *Haiku*) MODEL_DISPLAY="⚡️ ${C_SKY}${MODEL}${RESET}" ;;
    *) MODEL_DISPLAY="🤖 ${C_TEXT}${MODEL}${RESET}" ;;
esac
EFFORT=$(val level "$(obj effort)")
THINKING=$(val enabled "$(obj thinking)")
[ -n "$EFFORT" ] && MODEL_DISPLAY="${MODEL_DISPLAY} ${C_PEACH}⚡${EFFORT}${RESET}"
[ "$THINKING" = "true" ] && MODEL_DISPLAY="${MODEL_DISPLAY} \033[38;2;249;226;175m💡${RESET}"

# Git: branch + dirty marker in one token
GIT_DISPLAY="${C_OVERLAY}no git${RESET}"
cd "$CURRENT_DIR" 2>/dev/null
if git rev-parse --git-dir > /dev/null 2>&1; then
    BRANCH=$(git branch --show-current 2>/dev/null)
    [[ -z "$BRANCH" ]] && BRANCH="detached"
    if git diff --quiet && git diff --cached --quiet 2>/dev/null; then
        GIT_DISPLAY="\033[38;2;64;160;43m🌿${BRANCH}${RESET}"
    else
        GIT_DISPLAY="\033[38;2;64;160;43m🌿${BRANCH}${RESET}${C_PEACH}🚧${RESET}"
    fi
fi

# Context percent + bar (10 cols, lives on line 2 with the usage bars)
CONTEXT_PERCENT=0
if [[ -n "$CURRENT_USAGE" ]]; then
    INPUT_TOKENS=$(int "$(val input_tokens "$CURRENT_USAGE")")
    CACHE_CREATE=$(int "$(val cache_creation_input_tokens "$CURRENT_USAGE")")
    CACHE_READ=$(int "$(val cache_read_input_tokens "$CURRENT_USAGE")")
    CURRENT_TOKENS=$((INPUT_TOKENS + CACHE_CREATE + CACHE_READ))
    [[ "$CONTEXT_SIZE" -gt 0 ]] && CONTEXT_PERCENT=$((CURRENT_TOKENS * 100 / CONTEXT_SIZE))
fi
CTX_COLOR=$(get_context_gradient_color "$CONTEXT_PERCENT")
CTX_BAR=$(generate_progress_bar "$CONTEXT_PERCENT" 10 "context")
CTX_DISPLAY="📝 ${CTX_BAR} \033[38;2;${CTX_COLOR}m${CONTEXT_PERCENT}%${RESET}"

# Directory (home abbreviated to ~)
C_BLUE="\033[38;2;137;180;250m"
DIR_COMPACT="${CURRENT_DIR/#$HOME/~}"
DIR_DISPLAY="📂 ${C_BLUE}${DIR_COMPACT}${RESET}"

LINE1="${BOLD}${MODEL_DISPLAY}${RESET} │ ${GIT_DISPLAY} │ ${DIR_DISPLAY}"

# Usage reset formatting
format_time_remaining() {
    local reset_epoch="$1"
    [[ -z "$reset_epoch" || "$reset_epoch" == "null" ]] && return
    local now_epoch=$(date +%s)
    local remaining=$((reset_epoch - now_epoch))
    [[ $remaining -lt 0 ]] && remaining=0
    echo "$((remaining / 3600))h$(((remaining % 3600) / 60))m"
}
_date_fmt() {
    local epoch="$1" fmt="$2" out=""
    out=$(date -j -f "%s" "$epoch" "+$fmt" 2>/dev/null) && [[ -n "$out" ]] && { echo "$out"; return; }
    out=$(date -r "$epoch" "+$fmt" 2>/dev/null) && [[ -n "$out" ]] && { echo "$out"; return; }
    date -d "@$epoch" "+$fmt" 2>/dev/null
}

# LINE 2: usage bars (10 cols each)
if [[ -n "$FIVE_HOUR_PCT" ]]; then
    FIVE_HOUR=$(printf "%.0f" "$FIVE_HOUR_PCT")
    SEVEN_DAY=$(printf "%.0f" "${SEVEN_DAY_PCT:-0}")
    FIVE_RESET_FMT=$(format_time_remaining "$FIVE_HOUR_RESET")
    SEVEN_RESET_FMT=$(_date_fmt "$SEVEN_DAY_RESET" "%a")
    FIVE_BAR=$(generate_progress_bar "$FIVE_HOUR" 10 "usage")
    SEVEN_BAR=$(generate_progress_bar "$SEVEN_DAY" 10 "usage")
    FIVE_COLOR=$(get_usage_gradient_color "$FIVE_HOUR")
    SEVEN_COLOR=$(get_usage_gradient_color "$SEVEN_DAY")
    LINE2="${CTX_DISPLAY} │ 🚀 \033[38;2;${FIVE_COLOR}m5H${RESET} ${FIVE_BAR} \033[38;2;${FIVE_COLOR}m${FIVE_HOUR}%${RESET} ${C_OVERLAY}(${FIVE_RESET_FMT})${RESET} · \033[38;2;${SEVEN_COLOR}m7D${RESET} ${SEVEN_BAR} \033[38;2;${SEVEN_COLOR}m${SEVEN_DAY}%${RESET} ${C_OVERLAY}(${SEVEN_RESET_FMT})${RESET}"
else
    LINE2="${CTX_DISPLAY} │ ${C_OVERLAY}🚀 Usage: unavailable${RESET}"
fi

# LINE 3: 오늘 노트 — 대화를 열면 훅이 빈 노트를 만들므로 "있음"만으로는 기록됐는지 모른다.
# 그래서 「완료한 일」에 내용 있는 줄(- 뒤에 글자)이 몇 줄인지 같이 본다. 0줄이면 마무리를 부를 때다.
NOTE_REL="40-personal/41-daily/$(date +%Y-%m)/$(date +%Y-%m-%d).md"
NOTE="$PROJECT_DIR/$NOTE_REL"
if [[ ! -f "$NOTE" ]]; then
    LINE3="📓 ${C_PEACH}오늘 노트 없음${RESET} ${C_OVERLAY}— \"오늘 노트 만들어줘\"${RESET}"
else
    DONE=0; IN=0
    while IFS= read -r l || [[ -n "$l" ]]; do
        l="${l%$'\r'}"
        if [[ $l == "## "* ]]; then [[ $l == "## 완료한 일"* ]] && IN=1 || IN=0; continue; fi
        [[ $IN == 1 && $l =~ ^[[:space:]]*[-*][[:space:]]*[^[:space:]] ]] && DONE=$((DONE + 1))
    done < "$NOTE"
    if [[ $DONE -eq 0 ]]; then
        LINE3="📓 오늘 노트 · ${C_PEACH}완료한 일 비었음${RESET} ${C_OVERLAY}— 마무리할 때 \"마무리\"${RESET}"
    else
        LINE3="📓 오늘 노트 · 완료한 일 ${DONE}줄"
    fi
fi

printf "%b%b\n" "$LINE1" "$CLR"
printf "%b%b\n" "$LINE2" "$CLR"
printf "%b%b\n" "$LINE3" "$CLR"
