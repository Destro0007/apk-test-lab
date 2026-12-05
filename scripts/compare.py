import sys
def load(p):
    d={}
    for l in open(p):
        if '=' in l: k,v=l.rstrip('\n').split('=',1); d[k]=v
    return d
old,new=load(sys.argv[1]),load(sys.argv[2])
def num(d,k):
    try: return float(d.get(k,''))
    except: return None
def row(name,k,unit,div=1,lower_better=True):
    a,b=num(old,k),num(new,k)
    if a is None or b is None: return f"| {name} | {old.get(k,'?')} | {new.get(k,'?')} | - |"
    a/=div; b/=div; diff=b-a; pct=(diff/a*100) if a else 0
    mark='' if abs(pct)<10 else (' ✅ better' if (diff<0)==lower_better else ' ⚠️ worse')
    return f"| {name} | {a:.1f} {unit} | {b:.1f} {unit} | {diff:+.1f} ({pct:+.0f}%){mark} |"
print("## Old vs new version\n")
print(f"| | Old ({old.get('VERSION','?')}) | New ({new.get('VERSION','?')}) | Change |")
print("|---|---|---|---|")
print(row("Size","SIZE_KB","MB",1024))
print(row("Cold start","COLD_MS","ms"))
print(row("Memory at start","MEM_KB","MB",1024))
print(row("Problems found","FAILS",""))
print(row("Warnings","WARNS",""))
