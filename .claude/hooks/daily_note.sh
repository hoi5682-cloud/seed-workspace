#!/usr/bin/env bash
# 대화를 열 때(SessionStart) 오늘 노트가 없으면 만든다.
# 경로·이름·템플릿·바꿔 넣는 말은 오늘-노트 스킬(.claude/skills/오늘-노트/SKILL.md 1·2·4단계)을 그대로 따른다.
# 만들었을 때만 Claude에게 안내 한 줄을 넘긴다. 이미 있으면 아무것도 출력하지 않는다.
# python·jq 없이 bash만 쓴다 — 사용자 윈도우에는 세팅 전이라 둘 다 없을 수 있다.
set -u
root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"
cd "$root" 2>/dev/null || exit 0

today=$(date +%Y-%m-%d)
month=$(date +%Y-%m)
case $(date +%u) in
  1) weekday="월요일";; 2) weekday="화요일";; 3) weekday="수요일";; 4) weekday="목요일";;
  5) weekday="금요일";; 6) weekday="토요일";; 7) weekday="일요일";;
esac
note="40-personal/41-daily/$month/$today.md"
tpl="00-system/01-templates/daily-note-template.md"

[ -f "$note" ] && exit 0

if [ ! -f "$tpl" ]; then
  echo "[오늘 노트] 템플릿 $tpl 이 없어 오늘 노트($note)를 못 만들었다. 사용자의 첫 말에 답하기 전에 이 사실을 한 줄로 알리고, 오늘-노트 스킬로 만들지 묻는다."
  exit 0
fi

mkdir -p "40-personal/41-daily/$month" &&
  sed -e "s/YYYY-MM-DD/$today/g" -e "s/(요일)/$weekday/" "$tpl" > "$note" || {
  echo "[오늘 노트] $note 를 만들다 실패했다. 사용자의 첫 말에 답하기 전에 이 사실을 한 줄로 알린다."
  exit 0
}

# 프로필이 비어 있으면 막 받은 첫날이다. 노트를 채우는 것보다 세팅이 먼저다
if grep -qE '^\*\*이름\*\*:[[:space:]]*$' CLAUDE.md 2>/dev/null; then
  echo "[첫날] CLAUDE.md의 내 프로필이 비어 있다. 오늘 노트 $note 는 빈 양식으로 만들어 두었고 지금 채우지 않는다. 사용자가 세팅을 말하면 처음-세팅 스킬로 바로 시작하고, 다른 일을 말하면 그 일을 먼저 한 뒤 '워크스페이스 세팅해줘'를 한 줄로 권한다."
  exit 0
fi

echo "[오늘 노트] 대화를 열면서 오늘 노트 $note 를 빈 양식으로 만들었다. 사용자의 첫 말에 답하기 전에 오늘-노트 스킬로 오늘 일정(5단계)과 먼저 할 일 3개(6단계)를 채우고, 결과를 짧게 보여준 뒤 사용자의 말에 답한다."
exit 0
