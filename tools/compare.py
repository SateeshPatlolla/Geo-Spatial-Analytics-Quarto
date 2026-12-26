import re,sys
def secs(p):
    h=open(p,encoding='utf-8',errors='replace').read()
    out={}
    for m in re.finditer(r'<section id="([^"]+)"([^>]*)>(.*?)(?=<section id=|<div class="footer)',h,re.S):
        sid,attrs,body=m.groups()
        out[sid]=dict(cls=(re.search(r'class="([^"]*)"',attrs) or [None,''])[1], attrs=' '.join(sorted(re.findall(r'data-[a-z-]+="[^"]*"',attrs))),
               frag=len(re.findall(r'class="[^"]*\bfragment\b',body)),
               steps=re.findall(r'data-step="(\d+)"><div class="plot-svg">',body),
               svg=body.count('<svg role="img"'), png=body.count('data:image/png'),
               cell=len(re.findall(r'<div class="cell[" ]',body)), cod=body.count('cell-output-display'),
               stdout=body.count('cell-output-stdout'), lines=re.findall(r'data-code-line-numbers="([^"]*)"',body),
               widget=body.count('html-widget'), copy=body.count('code-copy'), img=len(re.findall(r'<img ',body)),
               alts=[x for x in re.findall(r'aria-label="([^"]{0,40})',body) if not x.isdigit()])
    return out,h
a,ha=secs(sys.argv[1]); b,hb=secs(sys.argv[2])
print('slides local',len(a),'live',len(b), [k for k in a if k not in b],[k for k in b if k not in a])
n=0
for k in b:
    if k in a and a[k]!=b[k]:
        n+=1; print(k); [print('   ',f,'| local=',a[k][f],'| live=',b[k][f]) for f in b[k] if a[k][f]!=b[k][f]]
print('slides differing:',n)
