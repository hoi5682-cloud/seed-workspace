---
name: 오늘-노트
description: 오늘 노트를 만들거나 열기 + 오늘 먼저 할 일 3개 고르기. 구글 캘린더 커넥터(또는 gws)가 있으면 오늘 일정 포함. "오늘 daily note", "일일 노트", "daily note", "오늘 작성", "하루 기록", "오늘 뭐부터 하지", "오늘 우선순위", "일일 리뷰" 등을 언급하면 자동 실행.
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
---

# 오늘-노트

오늘 날짜의 오늘 노트를 생성하거나 열고, 오늘 먼저 할 일 3개를 골라 노트에 적는 스킬.

## 수행 작업

### 1. 오늘 날짜 확인

```bash
TODAY=$(date +%Y-%m-%d)
MONTH=$(date +%Y-%m)
DAY_NUM=$(date +%u)  # 1=월 ~ 7=일

case $DAY_NUM in
  1) WEEKDAY="월요일";;
  2) WEEKDAY="화요일";;
  3) WEEKDAY="수요일";;
  4) WEEKDAY="목요일";;
  5) WEEKDAY="금요일";;
  6) WEEKDAY="토요일";;
  7) WEEKDAY="일요일";;
esac
```

### 2. 파일 경로

```
./40-personal/41-daily/{MONTH}/{TODAY}.md
```

월별 폴더가 없으면 먼저 생성: `mkdir -p ./40-personal/41-daily/{MONTH}`

### 3. 파일이 있으면 → 열기

기존 내용을 보여준다. 「오늘 일정」 칸이 없으면 5단계(오늘 일정)부터, 「오늘 할 일」이 비어 있으면 6단계(오늘 할 일 고르기)로 간다.

대화를 열 때 훅(`.claude/hooks/daily_note.sh`)이 오늘 노트가 없으면 4단계와 같은 방법으로 빈 노트를 먼저 만들어 둔다. 그래서 그날 처음 이 스킬을 부를 때도 대개 파일이 이미 있다 — 위의 「오늘 일정 칸이 없으면」이 이 경우다.

### 4. 파일이 없으면 → 템플릿으로 생성

템플릿: `./00-system/01-templates/daily-note-template.md`

변수 치환:
- `YYYY-MM-DD` → `{TODAY}`
- `(요일)` → `{WEEKDAY}`

### 5. (선택) 오늘 일정 추가

오늘 일정을 읽는 길은 둘이고 위에서부터 본다.

① **구글 캘린더 커넥터** — 지금 쓸 수 있는 도구에 구글 캘린더 커넥터의 일정 조회 도구가 있으면 그것으로 오늘(00:00~23:59, 사용자 시간대) 일정을 읽는다. 커넥터는 claude.ai 설정의 커넥터에서 연결한다. 읽은 일정은 시작 시각 순으로 `- **HH:MM** 제목` 한 줄씩, 종일 일정은 `- **종일** 제목`으로 적는다.

② **gws** (Google Workspace CLI) — 커넥터가 없고 `gws`가 깔려 있으면 아래 명령으로 읽는다. JSON 파싱은 Python3 내장 `json` 모듈 사용 (별도 설치 불필요).

```bash
if command -v gws &> /dev/null; then
  EVENTS_JSON=$(gws calendar +agenda --today --format json 2>/dev/null)   # 안내 글이 stderr로 섞이지 않게

  # JSON은 환경변수로 넘긴다. `echo ... | python3 - <<'PYEOF'` 로 쓰면
  # heredoc이 stdin을 차지해 파이프의 JSON이 파이썬에 도달하지 못한다.
  # 못 읽으면 조용히 넘기지 않고 "- (일정을 못 읽었습니다 — 이유)" 한 줄을 낸다.
  # 예전에는 except가 오류를 삼켜, 일정이 몇 건이든 빈 칸이 써지는 고장이 두 번 났다.
  EVENTS_MD=$(EVENTS_JSON="$EVENTS_JSON" python3 <<'PYEOF'
import json, os, re
def hhmm(v):
    # gws +agenda는 start를 글자로 준다: "2026-11-20"(종일) 또는 "2026-11-20T10:00:00+09:00".
    # 캘린더 API 원래 꼴 {"date": …} / {"dateTime": …} 도 받는다.
    if isinstance(v, dict):
        v = v.get("dateTime") or v.get("date") or ""
    m = re.search(r"[T ](\d{2}:\d{2})", str(v))
    return (m.group(1) if m else "종일"), str(v)
raw = os.environ.get("EVENTS_JSON") or ""
if not raw.strip():
    print("- (일정을 못 읽었습니다 — gws가 아무것도 내지 않음)")
    raise SystemExit
try:
    data = json.loads(raw)
except ValueError:
    print("- (일정을 못 읽었습니다 — gws 응답이 JSON이 아님: " + raw.strip().replace("\n", " ")[:120] + ")")
    raise SystemExit
if not isinstance(data, dict) or "error" in data:
    err = data.get("error") if isinstance(data, dict) else data
    print("- (일정을 못 읽었습니다 — gws 오류: " + json.dumps(err, ensure_ascii=False)[:120] + ")")
    raise SystemExit
events = data.get("events", data.get("items"))   # "items"는 옛 응답 꼴
if not isinstance(events, list):
    print("- (일정을 못 읽었습니다 — gws 응답에 events 목록이 없음)")
    raise SystemExit
rows = []
for ev in events:
    t, key = hhmm(ev.get("start"))
    rows.append((t != "종일", key, f"- **{t}** {ev.get('summary') or '(제목 없음)'}"))
for _, _, line in sorted(rows):   # 종일 먼저, 그다음 시작 시각 순
    print(line)
if not rows:
    print("- 오늘 일정 없음")
PYEOF
)
fi
```

- `EVENTS_MD`를 오늘 노트의 "오늘 일정" 섹션(템플릿에 없으면 상단에 신설)에 삽입
- `EVENTS_MD`가 `- (일정을 못 읽었습니다 — …)`이면 그 이유를 결과 보고에 그대로 옮긴다. 비어 있으면(파이썬이 안 돌았다) "못 읽었다"로 보고한다 — "일정 없음"으로 읽지 않는다
- 둘 다 없거나 읽기에 실패하면 노트는 그대로 만들고, 결과 보고에 한 줄을 넣는다: "일정은 못 가져왔습니다 — 구글 캘린더 커넥터가 연결돼 있지 않습니다."
- 참고: `gws calendar +agenda --today`는 오늘 일정만 반환하는 read-only 헬퍼

### 6. 오늘 할 일 3개 고르기

노트의 「오늘 할 일」 칸이 비어 있을 때 한다(이미 채워져 있으면 건드리지 않는다). 재료는 다섯이다.

1. **어제 노트**의 「내일 이어갈 것」과 체크 안 된 「오늘 할 일」 — 어제 노트가 없으면 가장 최근 노트
2. **할 일 목록** `40-personal/46-todos/active-todos.md`의 Today·This Week (형식은 `할-일` 스킬)
3. **진행 중인 핸드오프 작업** — 대화를 넘어 이어 하던 일. 아래 명령의 목록(오래된 순, 맨 아래가 마지막으로 손댄 것):
   ```bash
   PY=""; for c in python3 python py; do "$c" -c 'import sys; assert sys.version_info >= (3, 9)' 2>/dev/null && { PY="$c"; break; }; done
   [ -n "$PY" ] && "$PY" .claude/scripts/handoff.py list
   ```
   「진행 0건」이면 이 재료는 없다. 파이썬이 없어 못 돌렸으면 `00-system/06-handoffs/`의 파일 이름만 본다. 고른 작업은 줄 끝에 `— 새 대화 첫 말로 이어가기 재개 <파일 이름>`을 붙인다
4. **지난 주간 정리의 「다음 주 방향」** — **월요일에만**(월요일 노트를 건너뛰었으면 이번 주 첫 노트에서). `40-personal/42-weekly/`의 가장 최근 파일(`ls 40-personal/42-weekly/*.md | sort | tail -1`)에서 「다음 주 방향」 줄을 읽는다. 주간 정리가 없으면 이 재료는 없다
5. **최근에 고친 파일** — 파일 수정 시각으로 본다. 저장(커밋)하지 않은 일은 git 기록에 안 남기 때문이다.

```bash
find 00-inbox 10-projects 20-operations 30-knowledge 40-personal 50-resources \
  -type f -mtime -2 -not -path "*/41-daily/*" -not -name ".DS_Store" 2>/dev/null | head -30
```

(최근 2일 안에 고친 파일. 결과가 없어도 정상이다 — 노트와 할 일만으로 고른다. 워크스페이스를 막 받은 날은 받은 파일이 전부 여기 잡히므로, 사용자가 만든 파일로 안 보이면 이 재료는 건너뛴다.)

다섯을 보고 **3개까지만** 골라 「오늘 할 일」에 `- [ ]`로 적는다. 각 줄 끝에 왜 오늘인지 짧게 붙인다(예: `— 어제 초안까지 하고 멈춤`, `— 지난주 정한 방향 ①`). 마감·약속이 걸린 것, 어제 이어서 하던 것(핸드오프 작업 포함), 지난주 정한 방향, 할 일 목록의 Today 순으로 본다. 고른 뒤 사용자에게 보여주고 바꿀 게 있는지 한 번 묻는다.

고르지 않은 핸드오프 작업·지난주 방향도 결과 보고에 한 줄씩 남긴다 — 3개에 못 들었다고 안 보이면 잊힌다.

### 7. 결과 보고

```
✅ 오늘 노트 생성: ./40-personal/41-daily/2026-04/2026-04-24.md
   요일: 목요일
   일정: 3건 (구글 캘린더 커넥터로 가져옴)
   오늘 할 일: 3개 — ① … ② … ③ …
   이어 하던 작업: 신제품-상세페이지 (새 대화 첫 말로 이어가기 재개 신제품-상세페이지.md)   ← 있을 때만
   지난주 정한 방향: ① … ② …   ← 월요일(이번 주 첫 노트)에만
```

## 팁

- 전날/내일 계산 (Mac/Linux 호환):
  ```bash
  # Mac
  YESTERDAY=$(date -v-1d +%Y-%m-%d)
  TOMORROW=$(date -v+1d +%Y-%m-%d)

  # Linux
  YESTERDAY=$(date -d "yesterday" +%Y-%m-%d)
  TOMORROW=$(date -d "tomorrow" +%Y-%m-%d)
  ```
  OS 체크: `[ "$(uname)" = "Darwin" ]`

- 경로는 항상 **상대 경로** (`./40-personal/...`). 워크스페이스 루트에서 실행 전제.
