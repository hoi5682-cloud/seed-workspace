#!/usr/bin/env bash
# 번호 규칙이 있는 곳에 번호 없는 새 폴더를 못 만들게 막는다 (PreToolUse: Bash·Write).
#
# 막는 곳 (README 각 영역 「네이밍」에서 정한 것):
#   10-projects · 20-operations   바로 아래 11-이름(21-이름) / 그 아래 11.01-이름 / 그 아래 01-이름 / 넷째 층부터 자유
#   30-knowledge                  바로 아래만 31-이름 (00-wiki는 그대로). 그 안은 자유
#   40-personal                   바로 아래만 41-이름. 그 안(41-daily/2026-11 등)은 자유
#   그 밖(00-system · 00-inbox · 50-resources · 90-archive · 맨 위)은 번호 규칙이 없어 보지 않는다
# 이미 있는 폴더 안에 쓰는 것, 파일 자체, new_folder.sh 실행은 통과한다.
# 막으면 종료 코드 2 + 이유(Claude가 읽는다). 판단을 못 하면 통과시키되 화면에 「검사 못 함」을 띄운다.
# python·jq 없이 bash만 쓴다 — 사용자 윈도우에는 세팅 전이라 둘 다 없을 수 있다.
set -f            # 경로의 * ? 를 파일 이름으로 펼치지 않는다
export LC_ALL=C   # 글자 단위 대신 바이트 단위로 자른다 — 긴 명령에서도 빠르다. 한글은 바이트 그대로 지나간다

input=$(cat)
root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"

notice() {  # 통과시키되 사용자 화면에 보이게
  local m="$1"; m="${m//\\/\\\\}"; m="${m//\"/\\\"}"
  printf '{"systemMessage":"[폴더 번호 검사] %s"}\n' "$m"
  exit 0
}

# JSON에서 "키": "문자열" 값을 꺼낸다 (중첩 객체 안 키도 찾는다. 이 훅이 읽는 키는 겹치지 않는다)
json_str() {
  local key="$1" rest pre out="" c
  rest="${input#*\"$key\"}"
  [ "$rest" = "$input" ] && return 1
  rest="${rest#"${rest%%[![:space:]]*}"}"; [ "${rest:0:1}" = ":" ] || return 1
  rest="${rest:1}"; rest="${rest#"${rest%%[![:space:]]*}"}"; [ "${rest:0:1}" = '"' ] || return 1
  rest="${rest:1}"
  while :; do
    pre="${rest%%[\\\"]*}"
    [ "$pre" = "$rest" ] && return 1          # 닫는 따옴표가 없다
    out+="$pre"; rest="${rest:${#pre}}"
    c="${rest:0:1}"
    if [ "$c" = '"' ]; then printf '%s' "$out"; return 0; fi
    c="${rest:1:1}"; rest="${rest:2}"
    case "$c" in n) out+=$'\n';; t) out+=$'\t';; r|b|f) ;; u) out+="\\u";; *) out+="$c";; esac
  done
}

# 경로를 / 로 맞추고 . .. 를 푼다. C:\x → /c/x (윈도우 Git Bash 꼴)
norm() {
  local p="${1//\\//}" d
  if [[ "$p" =~ ^([A-Za-z]):(.*)$ ]]; then
    d=$(printf '%s' "${BASH_REMATCH[1]}" | tr 'A-Z' 'a-z'); p="/$d${BASH_REMATCH[2]}"
  fi
  local abs="" ; [ "${p:0:1}" = "/" ] && abs="/"
  local IFS=/ part out=()
  for part in $p; do
    case "$part" in
      ''|.) ;;
      ..) [ ${#out[@]} -gt 0 ] && unset 'out[${#out[@]}-1]' ;;
      *) out+=("$part") ;;
    esac
  done
  printf '%s%s' "$abs" "${out[*]}"
}

ROOT=$(norm "$root")
CWD=$(json_str cwd) || CWD="$root"
CWD=$(norm "$CWD")

# 절대·상대 경로를 워크스페이스 기준 상대 경로로. 워크스페이스 밖이면 빈 값
rel_of() {
  local p="$1" a
  case "$p" in
    /*|[A-Za-z]:*|\\*) a=$(norm "$p") ;;
    *) a=$(norm "$2/$p") ;;
  esac
  if [ "$a" = "$ROOT" ]; then printf '.'; return; fi
  case "$a" in "$ROOT"/*) printf '%s' "${a#"$ROOT"/}" ;; *) printf '' ;; esac
}

# 그 영역의 그 층(1부터)이 번호 규칙 자리인가
guarded() {
  case "$1" in
    10-projects|20-operations) [ "$2" -ge 1 ] && [ "$2" -le 3 ] ;;
    30-knowledge|40-personal) [ "$2" -eq 1 ] ;;
    *) return 1 ;;
  esac
}

FAIL_MSG=""
# 한 층의 새 이름이 그 자리 규칙에 맞나. 맞으면 0, 아니면 FAIL_MSG에 이유를 넣고 1
check_one() {  # $1=영역(첫 칸) $2=층(1부터) $3=부모 이름 $4=새 이름
  local area="$1" depth="$2" parent="$3" name="$4" a
  case "$area" in
    10-projects|20-operations)
      a="${area:0:1}"
      case "$depth" in
        1) [[ "$name" =~ ^${a}[1-9]-.+ ]] && return 0
           FAIL_MSG="$area 바로 아래는 ${a}1-이름, ${a}2-이름 … 꼴이어야 한다" ;;
        2) [[ "$parent" =~ ^([0-9][0-9])-. ]] || return 0
           local nn="${BASH_REMATCH[1]}"
           [[ "$name" =~ ^${nn}\.[0-9][0-9]-.+ ]] && return 0
           FAIL_MSG="$parent 아래는 ${nn}.01-이름, ${nn}.02-이름 … 꼴이어야 한다" ;;
        3) [[ "$parent" =~ ^[0-9][0-9]\.[0-9][0-9]-. ]] || return 0
           [[ "$name" =~ ^[0-9][0-9]-.+ ]] && return 0
           FAIL_MSG="$parent 아래는 01-이름, 02-이름 … 꼴이어야 한다" ;;
        *) return 0 ;;
      esac ;;
    30-knowledge)
      [ "$depth" = 1 ] || return 0
      { [[ "$name" =~ ^3[1-9]-.+ ]] || [ "$name" = "00-wiki" ]; } && return 0
      FAIL_MSG="30-knowledge 바로 아래는 31-이름, 32-이름 … 꼴이어야 한다 (00-wiki는 그대로)" ;;
    40-personal)
      [ "$depth" = 1 ] || return 0
      [[ "$name" =~ ^4[1-9]-.+ ]] && return 0
      FAIL_MSG="40-personal 바로 아래는 41-이름, 42-이름 … 꼴이어야 한다" ;;
    *) return 0 ;;
  esac
  return 1
}

# 상대 경로 폴더를 만들 때 새로 생기는 층마다 검사. 막을 것이 있으면 이유를 내고 종료 2
check_dir() {
  local rel="$1" IFS=/ comps=() i cur="" parentpath="."
  [ -z "$rel" ] || [ "$rel" = "." ] && return 0
  read -r -a comps <<< "$rel"
  for ((i=0; i<${#comps[@]}; i++)); do
    cur="${cur:+$cur/}${comps[$i]}"
    if [ ! -d "$ROOT/$cur" ]; then
      [ "$i" -eq 0 ] && return 0    # 맨 위 새 폴더는 보지 않는다
      if ! check_one "${comps[0]}" "$i" "${comps[$((i-1))]}" "${comps[$i]}"; then
        local nm="${comps[$i]}"; nm="${nm#"${nm%%[!0-9.]*}"}"; nm="${nm#-}"; [ -z "$nm" ] && nm="${comps[$i]}"
        {
          echo "번호 규칙이 있는 곳에 맞지 않는 새 폴더를 만들려고 해서 막았다: $cur"
          echo "이유: $FAIL_MSG."
          echo "폴더는 번호를 세는 스크립트로 만든다: bash .claude/scripts/new_folder.sh \"$parentpath\" \"$nm\""
          echo "(이미 있는 폴더 안에 파일을 쓰는 것은 막지 않는다. 10-projects·20-operations는 넷째 층부터, 30-knowledge·40-personal은 둘째 층부터 번호 없이 만들어도 된다.)"
        } >&2
        exit 2
      fi
    fi
    parentpath="$cur"
  done
  return 0
}

tool=$(json_str tool_name) || notice "입력에서 도구 이름을 못 읽어 검사하지 못했다. 번호 없는 폴더가 생겼는지 직접 확인하세요."

case "$tool" in
  Write)
    fp=$(json_str file_path) || notice "Write 입력에서 파일 경로를 못 읽어 검사하지 못했다."
    rel=$(rel_of "$fp" "$CWD")
    [ -z "$rel" ] && exit 0
    case "$rel" in */*) check_dir "${rel%/*}" ;; esac
    exit 0 ;;
  Bash)
    cmd=$(json_str command) || notice "Bash 입력에서 명령을 못 읽어 검사하지 못했다."
    case "$cmd" in *mkdir*) ;; *) exit 0 ;; esac
    ;;
  *) exit 0 ;;
esac

# --- Bash 명령을 낱말로 자른다 (따옴표·역슬래시 처리, ; & | 줄바꿈 ( ) 는 구분 표시 @SEP@) ---
words=(); w=""; inw=0; q=""; i=0; n=${#cmd}
flush() { if [ $inw = 1 ]; then words+=("$w"); w=""; inw=0; fi; }
while [ $i -lt $n ]; do
  c="${cmd:$i:1}"
  if [ "$q" = "'" ]; then
    if [ "$c" = "'" ]; then q=""; else w+="$c"; fi
  elif [ "$q" = '"' ]; then
    if [ "$c" = '"' ]; then q=""
    elif [ "$c" = '\' ]; then i=$((i+1)); w+="${cmd:$i:1}"
    else w+="$c"; fi
  else
    case "$c" in
      "'"|'"') q="$c"; inw=1 ;;
      '\') i=$((i+1)); w+="${cmd:$i:1}"; inw=1 ;;
      ' '|$'\t') flush ;;
      ';'|'&'|'|'|$'\n'|'('|')') flush; words+=("@SEP@") ;;
      *) w+="$c"; inw=1 ;;
    esac
  fi
  i=$((i+1))
done
flush

cwd_now="$CWD"; start=1; unknown=""
for ((k=0; k<${#words[@]}; k++)); do
  t="${words[$k]}"
  if [ "$t" = "@SEP@" ]; then start=1; continue; fi
  [ $start = 1 ] || continue
  case "$t" in
    *=*|sudo|command|env|then|do|else|time|'!') continue ;;   # 다음 낱말이 명령이다
  esac
  start=0
  if [ "$t" = "cd" ]; then
    nx="${words[$((k+1))]:-}"
    if [ -n "$nx" ] && [ "$nx" != "@SEP@" ]; then
      case "$nx" in *'$'*|*'`'*|'~'*|-) cwd_now="" ;; /*|[A-Za-z]:*) cwd_now=$(norm "$nx") ;; *) [ -n "$cwd_now" ] && cwd_now=$(norm "$cwd_now/$nx") ;; esac
    fi
    continue
  fi
  case "$t" in mkdir|*/mkdir) ;; *) continue ;; esac
  opts=1
  for ((j=k+1; j<${#words[@]}; j++)); do
    a="${words[$j]}"
    [ "$a" = "@SEP@" ] && break
    if [ $opts = 1 ]; then
      case "$a" in
        --) opts=0; continue ;;
        -m|--mode) j=$((j+1)); continue ;;
        -*) continue ;;
      esac
    fi
    case "$a" in *'<'*|*'>'*) continue ;; esac            # 2>/dev/null 같은 넘김
    case "$a" in '~'|'~/'*) a="$HOME${a#\~}" ;; esac
    if [ -z "$cwd_now" ]; then
      case "$a" in /*|[A-Za-z]:*) ;; *) unknown+=" $a"; continue ;; esac
    fi
    case "$a" in
      *'$'*|*'`'*|*'*'*|*'?'*|*'{'*|*'['*)
        # 변수·와일드카드 앞의 고정된 부분까지만 검사하고, 풀 수 없는 층이 번호 규칙 자리면 알린다
        static="${a%%[\$\`*?{[]*}"
        case "$static" in */*) sdir="${static%/*}" ;; *) sdir="." ;; esac
        srel=$(rel_of "$sdir" "${cwd_now:-/}")
        [ -z "$srel" ] && continue                         # 워크스페이스 밖
        check_dir "$srel"
        if [ "$srel" = "." ]; then sidx=0; else sidx=$(printf '%s' "$srel" | tr -cd / | wc -c); sidx=$((sidx+1)); fi
        sarea="${srel%%/*}"
        if guarded "$sarea" "$sidx"; then unknown+=" $a"; fi
        continue ;;
    esac
    rel=$(rel_of "$a" "${cwd_now:-/}")
    [ -n "$rel" ] && check_dir "$rel"
  done
  k=$((j-1))
done

[ -n "$unknown" ] && notice "mkdir 대상을 풀어 볼 수 없어 번호 검사를 하지 못했다:$unknown — 번호 없는 폴더가 생겼는지 확인하세요."
exit 0
