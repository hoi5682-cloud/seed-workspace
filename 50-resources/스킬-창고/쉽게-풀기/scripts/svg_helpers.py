#!/usr/bin/env python3
"""쉬운 풀이 페이지에 넣는 그림(SVG)을 만드는 함수 모음.

그림은 두 종류다.

1. 단계끼리 주고받는 그림 (#sflow)
   상자 = 단계, 화살표 = 앞 단계가 뒤 단계에 넘겨준 것. 상자를 누르면 이어진 것만 남는다.
   → node_group(), edge_group(), flow_figure(), flow_buttons()

2. 일이 오간 길 그림 (#mflow)
   사람·도구·파일 사이에 글이나 파일이 간 방향. 번호를 누르면 그 방법에 속한 것만 남는다.
   → step_group(), group_box(), flow_figure()(같은 함수로 감싼다, mid만 다르게), step_buttons()
   번호 없는 상자는 box(..., num=None, ...) 로 만든다.

쓰는 법 (워크스페이스 루트에서 돌리는 build.py 안에서):

    import sys; sys.path.insert(0, '50-resources/스킬-창고/쉽게-풀기/scripts')
    from svg_helpers import *
    NAMES = {1: '조사와 가사', 2: '노래', 3: '박자 격자'}
    parts = [
        node_group(1, NAMES[1], box(20, 55, 140, 50, 1, NAMES[1], '조사 문서 여섯', 'src')),
        node_group(2, NAMES[2], box(230, 55, 140, 50, 2, NAMES[2], 'Suno')),
        edge_group(1, 2, '가사, 조성', line(160, 80, 228, 80) + label(194, 72, '가사, 조성')),
    ]
    svg = flow_figure(parts, 1230, 660, '열두 단계가 서로 무엇을 넘겨주는지 보여주는 그림')
    buttons = flow_buttons(NAMES)

배치 규칙 (실제로 만든 페이지에서 검사를 통과한 값):
- 좌표는 손으로 정한다. 상자는 140×50, 상자 사이 가로 간격은 60 이상(화살표 위에 글을 적을 곳).
- 같은 줄의 상자는 y를 맞추고, 같은 열의 상자는 x를 맞춘다.
- 화살표는 상자 테두리 2px 앞에서 멈춘다(예: 상자 왼쪽이 230이면 x2=228).
- 화살표 글은 선 위 8px에 적는다. 선이 짧으면 상자 위나 아래 빈 곳으로 옮긴다.
- 글자 크기는 13px 밑으로 내리지 않는다(타이포 검사 하한).
- 갈래가 여럿이면 갈래마다 한 단을 쓰고, 모이는 상자는 세로로 길게 그려 들어오는 화살표마다 높이를 달리한다.
- 글자가 겹치는지는 계산으로 못 본다. 반드시 화면을 찍어 눈으로 본다.
"""
from __future__ import annotations


def defs(mid: str = "a") -> str:
    """화살촉 두 개: 기본색(mid)과 주황(mid+'c'). 그림마다 mid를 다르게 준다."""
    m = ('<marker id="{i}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" '
         'orient="auto-start-reverse"><path class="{c}" d="M0,0 L10,5 L0,10 z"/></marker>')
    return "<defs>" + m.format(i=mid, c="ah") + m.format(i=mid + "c", c="ahc") + "</defs>"


def box(x, y, w, h, num, name, sub=None, cls="") -> str:
    """상자 하나. num은 단계 번호(없으면 None), sub는 둘째 줄 작은 글. cls: ''·'src'(시작)·'hl'(강조)."""
    cx, cy = x + w / 2, y + h / 2
    t = f'<rect class="nd {cls}" x="{x}" y="{y}" width="{w}" height="{h}"/>'
    lab = (f'<tspan class="nn">{num}</tspan> ' if num is not None else "") + name
    t += f'<text class="nt" x="{cx}" y="{cy - 2 if sub else cy + 5}" text-anchor="middle">{lab}</text>'
    if sub:
        t += f'<text class="ns" x="{cx}" y="{cy + 15}" text-anchor="middle">{sub}</text>'
    return t


def line(x1, y1, x2, y2, mid="a", cls="") -> str:
    """곧은 화살표. cls: 'ro'(점선 = 가져다 쓰기만), 'rp'(주황 — 이때 mid는 mid+'c')."""
    return f'<line class="ed {cls}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" marker-end="url(#{mid})"/>'


def path(d, mid="a", cls="") -> str:
    """꺾이는 화살표. d는 'M80,50 V24 H950 V53' 꼴(가로 H, 세로 V만 쓴다)."""
    return f'<path class="ed {cls}" d="{d}" marker-end="url(#{mid})"/>'


def label(x, y, text, anchor="middle", cls="") -> str:
    """화살표 글. anchor: middle·start·end. cls='c'면 주황 굵게."""
    return f'<text class="el {cls}" x="{x}" y="{y}" text-anchor="{anchor}">{text}</text>'


# ---- 1. 단계끼리 주고받는 그림

def node_group(n: int, name: str, inner: str) -> str:
    """누를 수 있는 단계 상자. name은 아래 설명판과 단추에 쓰인다."""
    return (f'<g class="nodeg" data-n="{n}" data-name="{name}" tabindex="0" role="button" '
            f'aria-label="{n}단계 {name}">{inner}</g>')


def edge_group(f: int, t: int, what: str, inner: str) -> str:
    """f단계가 t단계에 넘겨준 것(what). inner는 선과 글."""
    return f'<g class="edgeg" data-f="{f}" data-t="{t}" data-l="{what}">{inner}</g>'


def flow_figure(parts: list[str], width: int, height: int, aria: str, mid: str = "a") -> str:
    return (f'<svg viewBox="0 0 {width} {height}" role="img" aria-label="{aria}">'
            + defs(mid) + "".join(parts) + "</svg>")


def flow_buttons(names: dict[int, str]) -> str:
    out = '<button type="button" data-n="0" aria-pressed="true">전체</button>'
    for n in sorted(names):
        out += f'<button type="button" data-n="{n}" aria-pressed="false">{n} {names[n]}</button>'
    return out


# ---- 2. 일이 오간 길 그림

def step_group(steps: str, inner: str) -> str:
    """방법 번호에 속하는 것들을 묶는다. steps는 '2' 또는 '1 2 5'. 늘 보여야 하는 것은 묶지 않는다."""
    return f'<g data-s="{steps}">{inner}</g>'


def group_box(x, y, w, h, title, note=None) -> str:
    """점선 묶음 상자. 여러 상자를 한 무리로 보일 때(예: 장을 맡은 에이전트 아홉). note는 제목 옆 작은 글."""
    t = f'<rect class="grp" x="{x}" y="{y}" width="{w}" height="{h}"/>'
    t += f'<text class="nt" x="{x + 16}" y="{y + 25}">{title}</text>'
    if note:
        t += f'<text class="ns" x="{x + 210}" y="{y + 25}">{note}</text>'
    return t


def step_buttons(labels: list[str]) -> str:
    """labels 예: ['① 계획 문서', '② 파일 주인']. 맨 앞에 '전체', 맨 뒤에 이전/다음이 붙는다."""
    out = '<button type="button" data-s="0" aria-pressed="false">전체</button>'
    for i, t in enumerate(labels, 1):
        out += f'<button type="button" data-s="{i}" aria-pressed="false">{t}</button>'
    return out + ('<span class="nav"><button type="button" class="prev">이전</button>'
                  '<button type="button" class="next">다음</button></span>')


if __name__ == "__main__":
    names = {1: "첫 단계", 2: "둘째 단계"}
    parts = [node_group(1, names[1], box(20, 20, 140, 50, 1, names[1], "작은 글", "src")),
             node_group(2, names[2], box(230, 20, 140, 50, 2, names[2])),
             edge_group(1, 2, "넘겨준 것", line(160, 45, 228, 45) + label(194, 37, "넘겨준 것"))]
    print(flow_figure(parts, 400, 90, "예시 그림"))
    print(flow_buttons(names))
