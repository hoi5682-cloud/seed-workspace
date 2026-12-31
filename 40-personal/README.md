# 40-personal

> **개인 기록.** 날짜 기반, 회고, 아이디어, 할 일.

## 하위 폴더

| 번호 | 폴더 | 용도 | 파일명 형식 |
|------|------|------|-------------|
| 41 | daily | 오늘 노트 | `YYYY-MM/YYYY-MM-DD.md` |
| 42 | weekly | Weekly Reviews | `YYYY-WXX.md` |
| 43 | ideas | 아이디어 캡처 | 자유 |
| 44 | reflections | 회고/학습 | 자유 |
| 46 | todos | 할 일 관리 | `active-todos.md` |

새 하위 폴더는 `bash .claude/scripts/new_folder.sh 40-personal "<이름>"`로 만든다(번호 없는 새 폴더는 막힌다). 각 폴더 안(`41-daily/2026-11` 같은 월 폴더)은 자유.

## 오늘 노트 리듬

- 그날 처음 대화를 열면 빈 노트가 자동으로 생기고(`.claude/hooks/daily_note.sh`), Claude가 `오늘-노트` 스킬로 오늘 일정·먼저 할 일 3개를 채운다
- 월별 폴더 구조: `41-daily/2026-04/2026-04-24.md`
- 템플릿: `00-system/01-templates/daily-note-template.md`

## Weekly Review

- 주 1회 (일요일 또는 월요일)
- `주간-정리` 스킬로 자동 생성
- 주간 배운 것, 다음 주 방향 정리

## Todos

- `46-todos/active-todos.md`에 현재 활성 할 일만
- 완료 항목은 체크마크 후 일정 주기로 정리
- `할-일` 스킬로 추가/조회
