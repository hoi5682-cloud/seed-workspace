"""count_rework.py가 세면 안 되는 것을 안 세는지 본다. 실행: python3 -I test_count_rework.py"""
import json, os, subprocess, sys, tempfile
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "count_rework.py")
n = [0]
def ev(path, tool, inp, err=False, ts=None, result=True):
    n[0] += 1
    i = f"id{n[0]}"
    ts = ts or f"2026-01-01T00:{n[0]:02d}:00.000Z"
    rows = [{"type": "assistant", "timestamp": ts, "message": {"content": [{"type": "tool_use", "id": i, "name": tool, "input": inp}]}}]
    if result:
        rows.append({"type": "user", "timestamp": ts, "message": {"content": [{"type": "tool_result", "tool_use_id": i, "is_error": err}]}})
    with open(path, "a", encoding="utf8") as f:
        for r in rows:
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
def run(w, root):
    r = subprocess.run([sys.executable, "-I", S, w, "--logs-root", root], capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr
INTENT = "# 의도\n왜 한다\n\n# 말\n첫 말\n"
def case(name, fn, want_code, *want):
    with tempfile.TemporaryDirectory() as t:
        t = os.path.realpath(t); w = os.path.join(t, "일"); os.mkdir(w); root = os.path.join(t, "logs"); os.mkdir(root); log = os.path.join(root, "a.jsonl")
        p = lambda x: os.path.join(w, x)
        fn(log, p, t)
        code, out = run(w, root)
        bad = code != want_code or any(x not in out for x in want)
        print(("실패 " if bad else "통과 ") + name)
        if bad:
            print(out); sys.exit(1)
def base(log, p):
    ev(log, "Write", {"file_path": p("intent.md"), "content": INTENT})
    ev(log, "Write", {"file_path": p("spec.md"), "content": "스펙 1"})
    ev(log, "Write", {"file_path": p("plan.md"), "content": "계획"})
def c1(l, p, t):
    base(l, p); ev(l, "Edit", {"file_path": p("intent.md"), "old_string": "첫 말\n", "new_string": "첫 말\n둘째 말\n"})
case("말 절 덧붙임은 의도 수정이 아니다", c1, 0, "의도 수정: 0번\n")
def c2(l, p, t):
    base(l, p); ev(l, "Edit", {"file_path": p("intent.md"), "old_string": "왜 한다", "new_string": "다른 이유"})
case("의도 절을 고치면 센다", c2, 0, "의도 수정: 1번\n")
def c3(l, p, t):
    base(l, p); ev(l, "Edit", {"file_path": p("spec.md"), "old_string": "스펙 1", "new_string": "스펙 2"}, err=True)
case("실패한 수정은 안 센다", c3, 0, "spec.md 수정: 0번\n")
def c4(l, p, t):
    ev(l, "Write", {"file_path": p("intent.md"), "content": INTENT}); ev(l, "Write", {"file_path": p("spec.md"), "content": "1"})
    ev(l, "Edit", {"file_path": p("spec.md"), "old_string": "1", "new_string": "2"}); ev(l, "Write", {"file_path": p("plan.md"), "content": "계획"})
case("plan.md 앞의 spec.md 수정은 안 센다", c4, 0, "spec.md 수정: 0번\n")
def c5(l, p, t):
    base(l, p); ev(l, "Edit", {"file_path": p("spec.md"), "old_string": "스펙 1", "new_string": "스펙 2"})
case("plan.md 뒤 spec.md 수정은 센다", c5, 0, "spec.md 수정: 1번\n")
def c6(l, p, t):
    base(l, p); o = os.path.join(t, "딴곳"); os.mkdir(o); ev(l, "Write", {"file_path": os.path.join(o, "spec.md"), "content": "x"})
case("다른 폴더의 같은 이름은 안 센다", c6, 0, "spec.md 수정: 0번\n")
def c7(l, p, t):
    base(l, p); ev(l, "Write", {"file_path": p("spec.md"), "content": "스펙 1"})
case("내용이 같은 다시 쓰기는 안 센다", c7, 0, "spec.md 수정: 0번\n")
def c8(l, p, t):
    base(l, p); ev(l, "Bash", {"command": f"sed -i '' s/a/b/ {p('spec.md')}"})
case("명령으로 고친 것은 못 잰 것으로 찍는다", c8, 0, "못 잰 것 1개", "spec.md 수정: 0번 이상\n")
def c9(l, p, t):
    base(l, p); ev(l, "Edit", {"file_path": p("spec.md"), "old_string": "스펙 1", "new_string": "스펙 2"}, result=False)
case("결과가 없는 호출은 정확한 0으로 말하지 않는다", c9, 0, "spec.md 수정: 0번 이상\n", "못 잰 것 1개")
def c10(l, p, t):
    open(l, "w").write("")
case("기록이 없으면 0이 아니라 못 잼", c10, 2, "못 잼")
def c11(l, p, t):
    ev(l, "Write", {"file_path": p("intent.md"), "content": INTENT})
case("spec.md와 plan.md가 없으면 못 잼", c11, 2, "못 잼", "plan.md 뒤 spec.md 수정: 못 잼")
def c12(l, p, t):
    ev(l, "Edit", {"file_path": p("spec.md"), "old_string": "a", "new_string": "b"}); ev(l, "Write", {"file_path": p("plan.md"), "content": "계획"})
    ev(l, "Write", {"file_path": p("intent.md"), "content": "제목 없음"})
case("의도 제목이 없어도 조용히 0이 되지 않는다", c12, 0, "못 잰 것 2개")
def c13(l, p, t):
    base(l, p); ev(l, "Bash", {"command": f"cd {os.path.dirname(p('spec.md'))} && printf x > spec.md"})
case("cd 뒤 상대 경로로 고친 것도 못 잰 것으로 찍는다", c13, 0, "못 잰 것 1개", "spec.md 수정: 0번 이상\n")
def c14(l, p, t):
    base(l, p); ev(l, "Bash", {"command": "printf x > spec.md"}); 
case("다른 곳의 상대 경로 명령은 찍지 않는다", c14, 0, "못 잰 것 0개", "spec.md 수정: 0번\n")
def c15(l, p, t):
    base(l, p); os.utime(l, (1, 1))
case("일 폴더가 생기기 전에 끝난 기록은 열지 않는다", c15, 2, "못 잼")
def c16(l, p, t):
    ev(l, "Write", {"file_path": p("intent.md"), "content": "# 일 — 의도\n\n## 의도\n왜 한다\n\n## 말\n첫 말\n"})
    ev(l, "Write", {"file_path": p("spec.md"), "content": "스펙"}); ev(l, "Write", {"file_path": p("plan.md"), "content": "계획"})
    ev(l, "Edit", {"file_path": p("intent.md"), "old_string": "첫 말\n", "new_string": "첫 말\n둘째 말\n"})
case("문서 제목에 「의도」가 들어 있어도 말 절 덧붙임은 의도 수정이 아니다", c16, 0, "의도 수정: 0번\n")
print("전부 통과")
