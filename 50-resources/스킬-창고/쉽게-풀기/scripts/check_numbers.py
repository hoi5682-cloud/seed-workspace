#!/usr/bin/env python3
"""쉬운 풀이 페이지에 쓴 숫자가 원문에 있는지 대조한다.

    python3 check_numbers.py <페이지.html> <원문 파일·폴더> [<원문 …>] [--allow 2000,50]

- 페이지 본문(스크립트·스타일·그림·data-nocheck 구역 제외)에서 숫자를 뽑아 원문 글에서 찾는다.
- 원문에 없는 숫자가 하나라도 있으면 목록을 찍고 종료코드 1.
- 통과시키면 안 되는 경우: 원문의 239를 페이지에 293으로 적었을 때. (2026-10-05 일부러 넣어서 확인)

가려내지 못하는 범위:
- 숫자가 맞아도 그 숫자가 가리키는 대상이 바뀐 것은 못 잡는다(예: 3장의 값을 4장에 적음).
- 단위를 바꿔 적은 숫자(원문 20M → 페이지 2,000만)는 원문에 없다고 나온다.
  원문 값이 맞는지 눈으로 확인한 뒤 --allow 에 넣는다(쉼표·단위 없이 숫자만 — 2,000만은 2000). 넣은 값은 답에 같이 보고한다.
- 반대로 단위를 바꾼 숫자가 원문의 다른 숫자에 우연히 걸려 통과하기도 한다
  (2026-10-05 실측: 페이지의 2,000만이 원문의 early-2000s에 걸림). 통과가 곧 확인은 아니다.
  그래서 단위를 바꿔 적을 때는 원문 표기를 괄호로 같이 적는다 — 「2,000만(원문 20M)」. 그러면 원문 표기가 대조된다.
- 한 자리 숫자와 단계 번호(틀의 `<span class="n">`)는 보지 않는다(어디에나 있어서 대조가 뜻이 없다).
- 그림 속 숫자, 원문의 그림 안 글자는 보지 않는다.
- 원문에 없는 문장을 지어낸 것은 숫자가 없으면 못 잡는다.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

TEXT_EXT = {".md", ".txt", ".html", ".htm", ".json", ".csv", ".py", ".js", ".ts", ".yaml", ".yml", ""}
NUM = re.compile(r"\d+:\d{2}(?::\d{2})?|\d[\d,]*\.\d+|\d[\d,]*\d")


def page_text(html: str) -> str:
    html = re.sub(r"<!--.*?-->", " ", html, flags=re.S)
    html = re.sub(r"<(script|style|svg)\b.*?</\1>", " ", html, flags=re.S)
    html = re.sub(r"<(\w+)\b[^>]*\bdata-nocheck\b[^>]*>.*?</\1>", " ", html, flags=re.S)
    html = re.sub(r'<span class="n">\d+</span>', " ", html)  # 단계 번호
    html = re.sub(r"<[^>]+>", " ", html)
    return re.sub(r"\s+", " ", html)


def source_text(paths: list[str]) -> tuple[str, int]:
    chunks, n = [], 0
    for p in paths:
        root = Path(p).expanduser()
        files = [root] if root.is_file() else sorted(f for f in root.rglob("*") if f.is_file())
        for f in files:
            if f.suffix.lower() not in TEXT_EXT:
                continue
            try:
                chunks.append(f.read_text(encoding="utf-8"))
                n += 1
            except (UnicodeDecodeError, OSError):
                continue
    flat = re.sub(r"\s+", " ", " ".join(chunks))
    return re.sub(r"(?<=\d),(?=\d)", "", flat), n


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("page")
    ap.add_argument("sources", nargs="+")
    ap.add_argument("--allow", default="", help="원문에 없어도 되는 숫자(쉼표로 나열). 눈으로 확인한 것만")
    a = ap.parse_args()

    text = page_text(Path(a.page).read_text(encoding="utf-8"))
    src, nfiles = source_text(a.sources)
    if nfiles == 0 or not src.strip():
        print("원문을 하나도 못 읽었다 — 경로를 확인한다.", file=sys.stderr)
        return 2
    allow = {x.strip().replace(",", "") for x in a.allow.split(",") if x.strip()}

    seen, missing, checked = set(), [], 0
    for m in NUM.finditer(text):
        raw = m.group(0)
        tok = raw.replace(",", "")
        if tok in seen:
            continue
        seen.add(tok)
        if tok in allow or re.sub(r"\D", "", tok) in allow:
            continue
        checked += 1
        if re.search(r"(?<![\d.])" + re.escape(tok) + r"(?!\d)", src):
            continue
        ctx = text[max(0, m.start() - 24): m.end() + 16].strip()
        missing.append((raw, ctx))

    print(f"원문 파일 {nfiles}개 · 페이지 숫자 {checked}종 대조 · 원문에 없음 {len(missing)}종")
    for raw, ctx in missing:
        print(f"  ✗ {raw:>10}  …{ctx}…")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
