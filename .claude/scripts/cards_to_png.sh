#!/usr/bin/env bash
# 카드뉴스 HTML을 인스타에 올릴 PNG(1080×1350)로 바꾼다.
#   bash .claude/scripts/cards_to_png.sh <폴더>     폴더 안 01.html, 02.html … → 01.png, 02.png …
# 따로 깔 것이 없다: 윈도우는 Edge, 맥은 Chrome·Edge, 클라우드 세션은 들어 있는 Chrome을 쓴다.
set -u
dir="${1:-}"; [ -d "$dir" ] || { echo "쓰는 법: cards_to_png.sh <카드 HTML이 든 폴더>"; exit 1; }
W=1080; H=1350

browser=""
for b in "${CHROME_PATH:-}" \
  "/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" "/c/Program Files/Microsoft/Edge/Application/msedge.exe" \
  "/c/Program Files/Google/Chrome/Application/chrome.exe" "/c/Program Files (x86)/Google/Chrome/Application/chrome.exe" \
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge" \
  /usr/bin/google-chrome /usr/bin/chromium; do
  [ -n "$b" ] && [ -x "$b" ] && { browser="$b"; break; }
done
[ -n "$browser" ] || { echo "Edge나 Chrome을 찾지 못했습니다. 둘 중 하나를 깔고 다시 하세요"; exit 1; }

native() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s' "$1"; fi; }   # /c/x → C:/x
abs=$(cd "$dir" && pwd); prof=$(mktemp -d); trap 'rm -rf "$prof" 2>/dev/null' EXIT
extra=(); [ "$(uname -s)" = "Linux" ] && extra=(--no-sandbox)

n=0; bad=0
for f in "$abs"/[0-9][0-9]*.html; do
  [ -f "$f" ] || continue
  out="${f%.html}.png"; rm -f "$out"; p=$(native "$f")
  case "$p" in /*) url="file://$p" ;; *) url="file:///$p" ;; esac
  # 평소 쓰는 브라우저 창과 섞이지 않게 임시 프로필로 연다. 창 높이는 넉넉히 주고 아래에서 크기를 확인한다
  "$browser" --headless=new --disable-gpu --hide-scrollbars --no-first-run --force-device-scale-factor=1 \
    --allow-file-access-from-files --virtual-time-budget=5000 --user-data-dir="$(native "$prof")" ${extra[@]+"${extra[@]}"} \
    --window-size=$W,$H --screenshot="$(native "$out")" "$url" >/dev/null 2>&1
  if [ ! -s "$out" ]; then echo "실패: $(basename "$f")"; bad=1; continue; fi
  set -- $(od -An -tu1 -j16 -N8 "$out"); w=$(( ($1<<24)+($2<<16)+($3<<8)+$4 )); h=$(( ($5<<24)+($6<<16)+($7<<8)+$8 ))
  if [ "$w" = $W ] && [ "$h" = $H ]; then echo "완료: $(basename "$out") (${w}×${h})"; n=$((n+1))
  else echo "크기가 다름: $(basename "$out") (${w}×${h}, ${W}×${H}이어야 함)"; bad=1; fi
done
[ $n -gt 0 ] || { echo "바꾼 카드가 없습니다. 파일 이름은 01.html, 02.html 꼴이어야 합니다"; exit 1; }
echo "모두 ${n}장. 올리기 전에 이미지를 하나씩 열어 글자가 잘리지 않았는지 보세요"
exit $bad
