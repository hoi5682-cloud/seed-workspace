#!/usr/bin/env bash
# 저장(커밋·푸시) 전 검사. bash·git·curl만 쓴다 — 윈도우 Git Bash에 다 들어 있다.
#   save_check.sh where    저장소가 어디이고 공개인지: 비공개 | 공개 | 템플릿 | 원격없음 | 확인못함
#   save_check.sh staged   올리려고 담은(git add) 파일에 비밀값·너무 큰 파일이 있는지
# 종료 코드: 0 통과 · 1 멈춤(올리지 않는다) · 2 확인 못 함
set -u
ORIGIN_REPO="hoi5682-cloud/seed-workspace"   # 나눠 주는 템플릿(공개). 여기에 내 기록을 올리면 안 된다

where() {
  local url slug code
  url=$(git remote get-url origin 2>/dev/null) || { echo "원격없음 — 이 컴퓨터에만 저장됩니다"; return 1; }
  if [[ "$url" =~ github\.com[:/]+([^/]+)/([^/]+)/?$ ]]; then
    slug="${BASH_REMATCH[1]}/${BASH_REMATCH[2]%.git}"
  else
    echo "확인못함 — GitHub 주소가 아닙니다"; return 2
  fi
  if [ "$(printf '%s' "$slug" | tr 'A-Z' 'a-z')" = "$ORIGIN_REPO" ]; then
    echo "템플릿 — $slug 은 나눠 주는 공개 템플릿입니다. 내 저장소가 아닙니다"; return 1
  fi
  # 로그인 없이 물어본다: 200이면 누구나 보이는 공개, 404면 남에게 안 보임(비공개 또는 없는 저장소)
  code=$(curl -s -o /dev/null -m 10 -w '%{http_code}' "https://api.github.com/repos/$slug" 2>/dev/null)
  case "$code" in
    200) echo "공개 — $slug 을 인터넷의 누구나 볼 수 있습니다"; return 1 ;;
    404) echo "비공개 — $slug"; return 0 ;;
    *)   echo "확인못함 — GitHub 응답 ${code:-없음}. 저장소 페이지에서 이름 옆 Public/Private 표시를 보세요"; return 2 ;;
  esac
}

staged() {
  local f base size hit=0
  local pat='sk-ant-[A-Za-z0-9_-]{20}|sk-(proj-)?[A-Za-z0-9_-]{32}|gh[pousr]_[A-Za-z0-9]{30}|github_pat_[A-Za-z0-9_]{30}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|xox[abp]-[0-9A-Za-z-]{20}|-----BEGIN [A-Z ]*PRIVATE KEY-----'
  while IFS= read -r -d '' f; do
    base="${f##*/}"
    case "$base" in
      .env.example) ;;
      .env|.env.*|*.pem|*.key|credentials*.json|client_secret*.json|secrets*.json)
        echo "멈춤 — 비밀값 파일로 보입니다: $f"; hit=1; continue ;;
    esac
    size=$(git cat-file -s ":$f" 2>/dev/null || echo 0)
    if [ "$size" -gt 52428800 ]; then echo "멈춤 — 50MB가 넘습니다: $f"; hit=1; continue; fi
    # 값은 화면에 찍지 않는다. 파일 이름만 알린다
    if [ "$size" -lt 5242880 ] && git show ":$f" 2>/dev/null | LC_ALL=C grep -aqE -e "$pat"; then
      echo "멈춤 — 열쇠(API 키·토큰)처럼 생긴 글자가 있습니다: $f"; hit=1
    fi
  done < <(git diff --cached --name-only --diff-filter=ACMR -z)
  [ $hit = 0 ] && echo "통과 — 비밀값·큰 파일 없음"
  return $hit
}

case "${1:-}" in
  where) where ;;
  staged) staged ;;
  *) echo "쓰는 법: save_check.sh where|staged"; exit 2 ;;
esac
