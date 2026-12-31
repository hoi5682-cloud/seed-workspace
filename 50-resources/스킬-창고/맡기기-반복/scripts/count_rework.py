#!/usr/bin/env python3
"""세션 기록에서 일 폴더의 되돌림을 센다: plan.md 뒤 spec.md 수정, spec.md 뒤 intent.md 의도 절 수정.

참고 값이다. 판정에 쓰지 않는다. Claude Code 세션 기록만 읽으므로 Codex 세션과
세션 밖 손 수정은 세지 못한다. 셀 수 없는 경우는 「못 잰 것」으로 찍는다.
종료 코드: 0 잼 / 2 기록이나 기준 파일이 없어 못 잼.
"""
import argparse
import json
import os
import re
import subprocess
import sys

WRITEY = re.compile(r">|\btee\b|sed\s+-i|\bmv\b|\bcp\b|\brm\b|python|perl|awk")


def made_at(workdir):
    """일 폴더가 생긴 시각(파일 생성 시각을 아는 체계에서만). 모르면 None."""
    ts = []
    for dp, _dn, fn in os.walk(workdir):
        for x in [dp] + [os.path.join(dp, f) for f in fn]:
            b = getattr(os.stat(x), "st_birthtime", None)
            if b:
                ts.append(b)
    return min(ts) if ts else None


def find_logs(root, needle, since=None):
    """needle을 담은 세션 기록. since가 있으면 그 뒤에 고쳐진 기록만 연다 —
    이 일 폴더를 쓴 기록은 폴더가 생긴 뒤에 고쳐졌을 수밖에 없다(기록 폴더가 크면 전부 열면 몇 분 걸린다)."""
    files = []
    for dp, _dn, fn in os.walk(root):
        for f in fn:
            if f.endswith(".jsonl"):
                x = os.path.join(dp, f)
                if since is None or os.stat(x).st_mtime >= since - 60:
                    files.append(x)
    hits = []
    for i in range(0, len(files), 200):
        r = subprocess.run(["grep", "-lF", "--", needle] + files[i:i + 200],
                           capture_output=True, text=True)
        if r.returncode not in (0, 1):
            raise RuntimeError(f"grep 실패({r.returncode}): {r.stderr.strip()}")
        hits += [x for x in r.stdout.splitlines() if x]
    return sorted(hits)


def read_events(paths):
    """(시각, 순서, 도구 호출)을 시각순으로. 실패한 호출은 뺀다. 결과가 없으면 unknown."""
    uses, status, seq = {}, {}, 0
    for path in paths:
        with open(path, encoding="utf8", errors="replace") as f:
            for line in f:
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                m = d.get("message")
                if not isinstance(m, dict) or not isinstance(m.get("content"), list):
                    continue
                for b in m["content"]:
                    if not isinstance(b, dict):
                        continue
                    if b.get("type") == "tool_use" and b.get("id") not in uses:
                        seq += 1
                        uses[b.get("id")] = (d.get("timestamp") or "", seq, b, d.get("cwd") or "")
                    elif b.get("type") == "tool_result":
                        status[b.get("tool_use_id")] = bool(b.get("is_error"))
    out = []
    for i, (ts, n, b, cwd) in uses.items():
        out.append((ts, n, b, status.get(i), cwd))
    return sorted(out, key=lambda x: (x[0], x[1]))


def intent_section(text):
    """「의도」가 든 제목부터 같은 수준 이상의 다음 제목 앞까지. 없으면 None."""
    lines = text.splitlines()
    heads = [i for i, l in enumerate(lines) if re.match(r"#+\s", l) and "의도" in l]
    # 「# 일 이름 — 의도」 같은 문서 제목이 문서 전체를 덮지 않게, 제목이 딱 「의도」인 것을 먼저 고른다
    exact = [i for i in heads if lines[i].lstrip("#").strip() == "의도"]
    for i in exact[:1] or heads[:1]:
        l = lines[i]
        h = re.match(r"(#+)\s", l)
        if h:
            level = len(h.group(1))
            for j in range(i + 1, len(lines)):
                h2 = re.match(r"(#+)\s", lines[j])
                if h2 and len(h2.group(1)) <= level:
                    return "\n".join(lines[i:j])
            return "\n".join(lines[i:])
    return None


def measure(workdir, paths):
    names = {os.path.join(workdir, n): n for n in ("intent.md", "spec.md", "plan.md")}
    text, first, counts, unmeasured, seen = {}, {}, {"spec_after_plan": 0, "intent_after_spec": 0}, [], 0
    unsure = set()

    def miss(name, why):
        unmeasured.append(why)
        if name == "spec.md" and "plan.md" in first:
            unsure.add("spec_after_plan")
        elif name == "intent.md" and "spec.md" in first:
            unsure.add("intent_after_spec")

    for ts, _n, b, ok_err, cwd in read_events(paths):
        inp = b.get("input") or {}
        if b.get("name") == "Bash":
            cmd = inp.get("command") or ""
            here = workdir in cmd or os.path.realpath(cwd or "/") == workdir
            for full, short in names.items():
                if WRITEY.search(cmd) and (full in cmd or (here and short in cmd)):
                    miss(short, f"{ts} 명령으로 고쳤을 수 있음: {short}")
            continue
        if b.get("name") not in ("Write", "Edit"):
            continue
        fp = os.path.realpath(inp.get("file_path") or "")
        name = names.get(fp)
        if not name:
            continue
        if ok_err is True:
            continue
        if ok_err is None:
            miss(name, f"{ts} 결과가 기록에 없음: {name}")
            continue
        seen += 1
        before = text.get(name)
        if b["name"] == "Write":
            after = inp.get("content") or ""
        elif before is None:
            miss(name, f"{ts} 첫 내용을 모르는 수정: {name}")
            first.setdefault(name, ts)
            continue
        elif (inp.get("old_string") or "") not in before:
            miss(name, f"{ts} 내용을 되짚지 못함: {name}")
            text.pop(name, None)
            continue
        elif inp.get("replace_all"):
            after = before.replace(inp["old_string"], inp.get("new_string") or "")
        else:
            after = before.replace(inp["old_string"], inp.get("new_string") or "", 1)
        text[name] = after
        if name == "plan.md":
            first.setdefault(name, ts)
        elif name == "spec.md":
            if "plan.md" in first and before != after:
                counts["spec_after_plan"] += 1
            first.setdefault(name, ts)
        elif name == "intent.md" and "spec.md" in first:
            a, c = intent_section(before or ""), intent_section(after)
            if c is None:
                miss("intent.md", f"{ts} 의도 절을 못 찾음: intent.md")
            elif a != c:
                counts["intent_after_spec"] += 1
    return counts, first, unmeasured, seen, unsure


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("workdir")
    ap.add_argument("--logs-root", default=os.path.expanduser("~/.claude/projects"))
    a = ap.parse_args()
    workdir = os.path.realpath(a.workdir)
    if not os.path.isdir(a.logs_root):
        print(f"못 잼: 기록 폴더가 없음 {a.logs_root}", file=sys.stderr)
        return 2
    paths = find_logs(a.logs_root, workdir, made_at(workdir))
    if not paths:
        print(f"못 잼: 이 일 폴더를 담은 세션 기록이 없음 {workdir}", file=sys.stderr)
        return 2
    counts, first, unmeasured, seen, unsure = measure(workdir, paths)
    show = lambda k: f"{counts[k]}번" + (" 이상" if k in unsure else "")
    missing = [n for n in ("spec.md", "plan.md") if n not in first]
    print(f"읽은 세션 기록 {len(paths)}개, 세어 본 파일 수정 {seen}번")
    print("plan.md 뒤 spec.md 수정:", "못 잼" if "plan.md" in missing else show("spec_after_plan"))
    print("spec.md 뒤 intent.md 의도 수정:", "못 잼" if "spec.md" in missing else show("intent_after_spec"))
    print(f"못 잰 것 {len(unmeasured)}개")
    for u in unmeasured:
        print(" -", u)
    if missing:
        print("못 잼: 쓴 기록이 없음 " + ", ".join(missing), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
