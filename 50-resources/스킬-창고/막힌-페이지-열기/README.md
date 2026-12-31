# 막힌-페이지-열기

막힌 웹 페이지를 curl → Aside fetch → Aside 탭 순서로 받는 스크립트. 쓰는 법·판정·결과 형식은 `SKILL.md`가 원본이다.

실행 파일은 다른 스킬과 일꾼도 같이 쓰므로 `.claude/scripts/web/`에 있습니다(`fetch.sh`가 파이썬을 찾아 `fetch.py`를 돌립니다).

## 책임 경계

| 시나리오 | 사용 |
|---|---|
| URL 한 개 본문 요약 | `WebFetch` |
| WebFetch·curl 403 / 차단 / 빈 껍데기 | **막힌-페이지-열기** |
| 텍스트만 워크스페이스에 저장 | **막힌-페이지-열기** `--save-to-pkm` |
| 클릭·폼·로그인 조작 | Aside 스킬 |
| 네이버 리뷰 | `review-analyzer` |
