#!/usr/bin/env bash
# 스킬 창고에서 꺼내고 넣는다. 폴더를 옮기면서 그 스킬 안에 적힌 자기 경로도 같이 바꾼다.
#   bash .claude/scripts/skill_box.sh 꺼내기 <스킬 이름> [<스킬 이름>...]
#   bash .claude/scripts/skill_box.sh 넣기   <스킬 이름> [<스킬 이름>...]
#   bash .claude/scripts/skill_box.sh 목록
set -eu
cd "$(dirname "$0")/../.."
on=".claude/skills"; box="50-resources/스킬-창고"

list() { for d in "$1"/*/; do [ -f "$d/SKILL.md" ] && echo "  $(basename "$d")"; done; return 0; }
usage() { sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

[ $# -ge 1 ] || usage
cmd="$1"; shift
case "$cmd" in
  목록) echo "켜진 스킬"; list "$on"; echo "창고에 있는 스킬"; list "$box"; exit 0 ;;
  꺼내기) from="$box"; to="$on" ;;
  넣기) from="$on"; to="$box" ;;
  *) usage ;;
esac
[ $# -ge 1 ] || usage

# 하나라도 못 옮기면 아무것도 옮기지 않는다
for n in "$@"; do
  case "$n" in */*|.*|"") echo "스킬 이름만 적습니다: $n" >&2; exit 2 ;; esac
  [ -f "$from/$n/SKILL.md" ] || { echo "$from 에 '$n' 스킬이 없습니다. '목록'으로 이름을 확인하세요." >&2; exit 1; }
  [ ! -e "$to/$n" ] || { echo "$to 에 이미 '$n'이 있습니다." >&2; exit 1; }
done
for n in "$@"; do
  mv "$from/$n" "$to/$n"
  find "$to/$n" -type f \( -name '*.md' -o -name '*.py' -o -name '*.sh' \) | while IFS= read -r f; do
    if grep -qF "$from/$n/" "$f"; then
      sed "s#$from/$n/#$to/$n/#g" "$f" > "$f.tmp" && cat "$f.tmp" > "$f" && rm "$f.tmp"
    fi
  done
  echo "$cmd 완료: $n"
done
echo "대화를 새로 열면 적용됩니다."
