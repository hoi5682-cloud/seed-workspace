#!/usr/bin/env python3
"""세션 기록에서 파일별로 실제 돌려받은 줄을 합쳐 대상 파일과 맞댄다. 판정: 끝까지 / 일부 / 안 읽음 / 명령으로 봄(판정 못 함)."""
import json,os,re,sys,glob
sid,targets=sys.argv[1],sys.argv[2:]
fs=glob.glob(os.path.expanduser(f'~/.claude/projects/*/{sid}.jsonl'))+glob.glob(os.path.expanduser(f'~/.claude/projects/*/*/subagents/agent-{sid}*.jsonl'))
if not fs: print('기록 없음'); sys.exit(2)
calls=[];res={};last=''
for l in open(fs[0],errors='ignore'):
    try:d=json.loads(l)
    except: continue
    m=d.get('message') or {};c=m.get('content')
    if not isinstance(c,list): continue
    for x in c:
        if x.get('type')=='tool_use':calls.append(x)
        if x.get('type')=='tool_result':res[x['tool_use_id']]=x
        if x.get('type')=='text' and m.get('role')=='assistant':last=x['text']
def lines(i):
    r=res.get(i,{});t=r.get('content','');t=t if isinstance(t,str) else ' '.join(y.get('text','') for y in t)
    return set() if r.get('is_error') else {int(a) for a in re.findall(r'^\s*(\d+)\t',t,re.M)}
bad=0
rp=os.path.realpath  # 상대 경로·/tmp 같은 바로가기로 줘도 기록의 절대 경로와 맞춘다
for p in targets:
    tot=sum(1 for _ in open(p));got=set();P=rp(p)
    for c in calls:
        if c['name']=='Read' and rp(c['input'].get('file_path') or '/')==P:got|=lines(c['id'])
    got&=set(range(1,tot+1));miss=tot-len(got)
    viacmd=[c['input']['command'][:70] for c in calls if c['name']=='Bash' and os.path.basename(p) in c['input'].get('command','')]
    v='끝까지' if not miss else ('안 읽음' if not got else '일부')
    if miss and viacmd:v+=' + 명령으로 봄(판정 못 함)'
    bad+=bool(miss)
    print(f'{os.path.basename(p)}: {v} ({len(got)}/{tot}줄)',viacmd[:2] if viacmd else '')
print('도구',{n:sum(1 for c in calls if c['name']==n) for n in {c['name'] for c in calls}});print('말:',last[:160].replace('\n',' '))
sys.exit(1 if bad else 0)
