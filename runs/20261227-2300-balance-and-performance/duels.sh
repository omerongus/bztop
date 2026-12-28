#!/bin/bash
A=$(cd "$(dirname "$0")/.." && pwd); N=7
for k in $(seq 0 $((N-1))); do $A/sims/run.sh d$k duel.gd $k $N ${1:-4} >/dev/null & done; wait
grep -h "SCRIPT ERROR" $A/sims/d?.log | sort | uniq -c | head -5; grep -h DONE $A/sims/d?.log | tr '\n' ' '; echo
cat $A/sims/d?.log | python3 -c "
import sys
H=['scout','light_tank','rocket_tank','heavy_tank','assault_tank','artillery','sentry']; B=['skitter','stalker','brute']
d={}
for l in sys.stdin:
    p=l.split()
    if p and p[0]=='RESULT': d[p[1],p[2]]=(float(p[3]),p[4]); d[p[2],p[1]]=(-float(p[3]),p[4])
print('row vs column: +1 = row wins untouched')
print(' '*13+''.join(f'{c[:8]:>9}' for c in H+B)+'   mean(human)')
for r in H:
    v=[d.get((r,c)) for c in H+B]; h=[x[0] for x in v[:7] if x]
    print(f'{r:13}'+''.join(f'{x[0]:+9.2f}' if x else '        .' for x in v)+(f'{sum(h)/len(h):+9.2f}' if h else ''))
"
