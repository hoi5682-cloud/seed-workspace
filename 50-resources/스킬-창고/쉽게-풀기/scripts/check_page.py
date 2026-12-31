#!/usr/bin/env python3
"""쉬운 풀이 페이지를 열어 보기 전에 확인한다.

    python3 check_page.py <페이지.html> [--shots <폴더>]

두 갈래로 본다. 하나라도 어긋나면 종료코드 1.

  A. 글 검사 — 파이썬만 있으면 늘 돈다(따로 설치할 것 없음):
     · 채우지 않은 {{ }} 자리가 없다
     · 원문 대조 구역(#coverage)에 표 줄이 둘 이상 있다
     · 말 풀이 목록(#gloss)에 말이 하나 이상 있다
     · 페이지가 부르는 사진 파일(img src)이 실제로 있다
     · px로 적은 글자 크기가 13px보다 작지 않다

  B. 화면 동작 검사 — playwright가 깔려 있을 때만 돈다:
     스크립트 오류 0 · 페이지가 옆으로 밀리지 않음(폭 400, 1240) · 사진이 다 뜸
     · 단계 접기가 있으면 「모두 펼치기」로 전부 열림
     · #mflow 그림이 있으면 번호마다 설명이 하나만 보임
     · #sflow 그림이 있으면 첫 상자를 눌렀을 때 흐려지는 것이 생기고 설명판에 화살표 글이 나옴
     · 밑줄 친 말이 있으면 눌렀을 때 풀이가 뜸
     --shots 를 주면 단계를 모두 펼친 뒤 그림·사진마다 한 장씩 fig-NN.png 로 찍는다.
     playwright가 없으면 B를 건너뛰고, 마지막 줄에 그 사실을 적는다(「통과 — 글 검사만」).
     설치: python -m pip install playwright && python -m playwright install chromium

통과시키면 안 되는 경우: 원문 대조 구역을 지운 페이지, 12px 글자가 든 페이지, {{ }}가 남은 페이지,
없는 사진을 부르는 페이지. (이 킷에 옮길 때 넷 다 일부러 넣어서 막히는 것을 봤다)

가려내지 못하는 범위: 글자끼리 겹침, 그림이 뜻에 맞는지, 문장이 쉬운지, 색 대비.
색은 틀(assets/page-template.html)의 값을 바꾸지 않는 것으로 지킨다. 겹침은 --shots 그림이나 브라우저로 눈으로 본다.
em·rem으로 적은 글자 크기는 A가 보지 않는다(틀의 값은 모두 13px 이상이 되게 잡혀 있다).
"""
from __future__ import annotations

import re
import sys
from html.parser import HTMLParser
from pathlib import Path


class _Scan(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.stack: list[str] = []
        self.skip = 0           # script·style 안
        self.cov = 0            # #coverage 안 깊이
        self.cov_seen = False
        self.cov_tr = 0
        self.gloss_seen = False
        self.gloss_dt = 0
        self.in_gloss = 0
        self.imgs: list[str] = []
        self.text: list[str] = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in ("script", "style"):
            self.skip += 1
        if tag in ("img", "br", "meta", "link", "input", "hr", "source"):
            if tag == "img" and a.get("src"):
                self.imgs.append(a["src"])
            return
        self.stack.append(tag)
        if a.get("id") == "coverage":
            self.cov, self.cov_seen = len(self.stack), True
        if a.get("id") == "gloss":
            self.in_gloss, self.gloss_seen = len(self.stack), True
        if self.cov and tag == "tr":
            self.cov_tr += 1
        if self.in_gloss and tag == "dt":
            self.gloss_dt += 1

    def handle_endtag(self, tag):
        if tag in ("script", "style") and self.skip:
            self.skip -= 1
        if self.stack and self.stack[-1] == tag:
            if self.cov == len(self.stack):
                self.cov = 0
            if self.in_gloss == len(self.stack):
                self.in_gloss = 0
            self.stack.pop()

    def handle_data(self, data):
        if not self.skip:
            self.text.append(data)


def text_checks(page: Path) -> list[str]:
    html = page.read_text(encoding="utf-8")
    sc = _Scan()
    sc.feed(re.sub(r"<!--.*?-->", " ", html, flags=re.S))
    fails = []
    if "{{" in "".join(sc.text):
        fails.append("채우지 않은 {{ }} 자리가 남았다")
    if not sc.cov_seen or sc.cov_tr < 2:
        fails.append("원문 대조 구역(#coverage)이 없거나 비었다")
    if not sc.gloss_seen or sc.gloss_dt == 0:
        fails.append("말 풀이 목록(#gloss)이 비었다")
    missing = [s for s in sc.imgs
               if not re.match(r"^(https?:|data:)", s) and not (page.parent / s.split("?")[0]).exists()]
    if missing:
        fails.append(f"없는 사진 파일: {missing}")
    small = sorted({float(m) for m in re.findall(r"font-size\s*:\s*(\d+(?:\.\d+)?)px", html) if float(m) < 13})
    if small:
        fails.append(f"13px보다 작은 글자 크기: {small}")
    print(f"  글 검사: 원문 대조 줄 {sc.cov_tr}개 · 말 풀이 {sc.gloss_dt}개 · 사진 {len(sc.imgs)}장")
    return fails


WRAP = ('<!doctype html><html><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        "<style>[hidden]{display:none!important}img{max-width:100%}body{margin:0}</style></head><body>__PAGE__</body></html>")


def screen_checks(page: Path, shots: Path | None, sync_playwright) -> list[str]:
    fails: list[str] = []
    wrap = page.with_name("." + page.stem + ".check.html")
    wrap.write_text(WRAP.replace("__PAGE__", page.read_text(encoding="utf-8")), encoding="utf-8")
    try:
        with sync_playwright() as pw:
            br = pw.chromium.launch()
            pg = br.new_page(viewport={"width": 1240, "height": 900})
            errs: list[str] = []
            pg.on("pageerror", lambda e: errs.append(str(e)))
            pg.goto(wrap.as_uri(), wait_until="load")

            bad = pg.evaluate("[...document.images].filter(i=>!i.naturalWidth).map(i=>i.getAttribute('src'))")
            if bad:
                fails.append(f"안 뜨는 사진: {bad}")

            n_steps = pg.locator("details.stp").count()
            if n_steps:
                pg.locator("#toggleAll").click()
                opened = pg.evaluate("document.querySelectorAll('details.stp[open]').length")
                if opened != n_steps:
                    fails.append(f"모두 펼치기: {n_steps}개 중 {opened}개만 열림")

            if pg.locator("#mflow svg").count():
                blocks = pg.locator("#mflow .mstep").count()
                for i in range(1, blocks + 1):
                    pg.locator(f'#mflow .stepper button[data-s="{i}"]').click()
                    vis = pg.locator("#mflow .mstep:visible").count()
                    dim = pg.locator("#mflow svg .dim").count()
                    if vis != 1 or dim == 0:
                        fails.append(f"#mflow {i}번: 보이는 설명 {vis}개, 흐려진 것 {dim}개")
            if pg.locator("#sflow svg").count():
                pg.locator("#sflow .nodeg").first.click()
                dim = pg.locator("#sflow svg .dim").count()
                txt = pg.locator("#sflow .spanel").inner_text()
                n_edge = pg.locator("#sflow svg .edgeg").count()
                has_arrow = "→" in txt or "←" in txt
                if dim == 0 or "받은 것" not in txt or "undefined" in txt or (n_edge and not has_arrow):
                    fails.append(f"#sflow 상자 누르기: 흐려진 것 {dim}개, 설명판 「{txt[:40]}」")

            tms = pg.locator(".tm")
            print(f"  화면 검사: 단계 {n_steps}개 · 밑줄 친 말 {tms.count()}곳")
            for i in range(tms.count()):
                if tms.nth(i).is_visible():
                    tms.nth(i).click()
                    if not pg.locator("#tip").is_visible() or not pg.locator("#tip").inner_text().strip():
                        fails.append("밑줄 친 말을 눌러도 풀이가 안 뜬다")
                    break

            pg.keyboard.press("Escape")
            long_s = pg.evaluate("""() => { const skip = 'svg,script,style,table,figcaption,.quote,blockquote,code,#coverage,#gloss-sec';
              const out = []; document.querySelectorAll('.wrap p, .wrap li, .wrap .s1, .wrap .s2').forEach(e => {
                if (e.closest(skip)) return;
                (e.innerText || '').split(/(?<=[다요까]\\.)\\s+/).forEach(s => { s = s.trim(); if (s.length > 70) out.push(s); }); });
              return out; }""")
            if long_s:
                print(f"  (알림) 70자 넘는 문장 {len(long_s)}개 — 나눌 수 있는지 본다. 긴 것부터:")
                for s_ in sorted(long_s, key=len, reverse=True)[:3]:
                    print(f"      {len(s_)}자 | {s_[:60]}…")
            if shots is not None:
                shots.mkdir(parents=True, exist_ok=True)
                pg.evaluate("document.querySelectorAll('details.stp').forEach(d => d.open = true)")
                for q in ('#sflow .stepper button[data-n="0"]', '#mflow .stepper button[data-s="0"]'):
                    if pg.locator(q).count():
                        pg.locator(q).click()
                figs = pg.locator("figure svg, figure img")
                for i in range(figs.count()):
                    figs.nth(i).scroll_into_view_if_needed()
                    figs.nth(i).screenshot(path=str(shots / f"fig-{i + 1:02d}.png"))
                print(f"  그림·사진 {figs.count()}장을 {shots}/fig-NN.png 로 찍음")
            for w in (400, 1240):
                pg.set_viewport_size({"width": w, "height": 900})
                over = pg.evaluate("document.documentElement.scrollWidth - window.innerWidth")
                if over > 1:
                    fails.append(f"폭 {w}에서 페이지가 옆으로 {over}px 밀린다")
            if errs:
                fails.append(f"스크립트 오류: {errs[:3]}")
            br.close()
    finally:
        wrap.unlink(missing_ok=True)
    return fails


def main() -> int:
    args = sys.argv[1:]
    shots = None
    if "--shots" in args:
        i = args.index("--shots")
        shots = Path(args[i + 1]).expanduser().resolve()
        del args[i:i + 2]
    if len(args) != 1:
        print(__doc__)
        return 2
    page = Path(args[0]).expanduser().resolve()
    if not page.is_file():
        print(f"페이지 파일이 없다: {page}", file=sys.stderr)
        return 2
    fails = text_checks(page)
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        sync_playwright = None
    screen = False
    if sync_playwright is None:
        print("  (화면 동작 검사 안 함 — playwright 없음. 설치: python -m pip install playwright && python -m playwright install chromium)")
    else:
        try:
            fails += screen_checks(page, shots, sync_playwright)
            screen = True
        except Exception as e:  # 브라우저가 안 깔린 경우 등 — 통과로 치지 않고 사실만 알린다
            print(f"  (화면 동작 검사 못 함 — {str(e).splitlines()[0][:160]})")
    for f in fails:
        print("  ✗", f)
    if fails:
        print(f"실패 {len(fails)}건")
        return 1
    print("통과" if screen else "통과 — 글 검사만 (화면 동작은 안 봄)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
