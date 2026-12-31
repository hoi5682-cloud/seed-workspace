#!/usr/bin/env bash
# 대화를 열 때(SessionStart) 도는 순서: ① 다른 기기에서 한 것 받기 → ② 오늘 노트 만들기.
# 받기가 먼저다. 노트를 먼저 만들면 다른 기기에서 만든 오늘 노트와 겹친다.
# 클라우드 세션(앱·웹)에서는 둘 다 건너뛴다 — 저장소를 방금 받은 상태이고, 브랜치마다 노트가 생기면 합칠 때 겹친다.
set -u
root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"
cd "$root" 2>/dev/null || exit 0

if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ]; then
  # 클라우드 컴퓨터의 시계는 한국 시간이 아닐 수 있다. 날짜로 파일 이름을 짓기 때문에 한국 시간(UTC+9)으로 맞춘다
  [ -n "${CLAUDE_ENV_FILE:-}" ] && echo "export TZ='KST-9'" >> "$CLAUDE_ENV_FILE"
  echo "[클라우드 세션] 앱이나 웹에서 연 대화다. 답은 화면이 작다고 보고 짧게 쓴다. 오늘 날짜는 한국 시간으로 $(TZ=KST-9 date '+%Y-%m-%d %H:%M')이다. 오늘 노트는 자동으로 만들지 않았다(사용자가 말하면 만든다). 파일을 고쳤으면 끝에 저장 스킬의 「클라우드에서 저장」을 하고, 합치기(Merge)를 눌러야 본진에 들어가 다른 기기에서도 보인다고 알린다."
  exit 0
fi

# ① 받기 — 저장 안 한 변경이 없고 앞으로 감기만 하면 되는 때에만 받는다. 그 밖에는 알리기만 한다
if git rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
  if GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 fetch --quiet 2>/dev/null; then
    behind=$(git rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)
    ahead=$(git rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)
    if [ "$behind" -gt 0 ]; then
      if [ "$ahead" -eq 0 ] && [ -z "$(git status --porcelain -uno)" ] && git merge --ff-only --quiet '@{u}' >/dev/null 2>&1; then
        echo "[받기] 다른 기기에서 저장한 것 ${behind}건을 받았다. 최근: $(git log -1 --format=%s). 첫 답에 한 줄로 알린다."
      else
        echo "[받기] GitHub에 다른 기기에서 저장한 것 ${behind}건이 있는데, 이 컴퓨터에 저장 안 한 것이 있어 받지 않았다. 첫 답에 한 줄로 알리고 저장 스킬로 저장·받기를 할지 묻는다."
      fi
    fi
  fi
fi

# ② 오늘 노트
bash "$root/.claude/hooks/daily_note.sh"
exit 0
