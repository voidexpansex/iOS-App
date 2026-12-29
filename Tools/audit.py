"""Review public paths and contents of each reachable commit. Never print matched text."""
import re, subprocess as sp, io, sys, zipfile
def git(*args):return sp.check_output(['git',*args])
patterns={
 'credential':rb'(?i)(?:gh[pours]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{15,}|sk-[A-Za-z0-9_-]{25,}|AKIA[A-Z0-9]{16}|CWA-[a-f0-9-]{24,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|bearer [a-z0-9_./+-]{12,})',
 'assignment':rb'(?i)(?:api[_-]?key|authorization|auth[_-]?token|password|client_secret)\s*[:=]\s*["\x27]?[a-z0-9._-]{12,}',
 'mail':rb'(?i)\b[a-z0-9_.+-]+@(?!users\.noreply\.github\.com\b)[a-z0-9.-]+\.[a-z]{2,}\b',
 'identity':rb'(?i)(?:/User[s]/[^/\s]+/|/hom[e]/[^/\s]+/|[a-zA-Z0-9-]+--[0-9]+--preview\.chatgpt\.site|https?://[^/\s]+:[^/\s]+@)',
 'phone':rb'(?<![0-9A-Za-z])09\d{2}[- ]\d{3}[- ]\d{3}(?!\d)'
}
def scan(name,data):
 for key,p in patterns.items():
  if re.search(p,data):risks.add((name,key))
def items(ref):
 if ref=='INDEX':return git('ls-files','--stage','-z').split(b'\0')[:-1]
 return git('ls-tree','-r','-z',ref).split(b'\0')[:-1]
seen,risks=set(),set()
ref=sys.argv[1] if len(sys.argv)>1 else 'HEAD'
refs=['INDEX'] if ref=='INDEX' else git('rev-list',ref).decode().splitlines()
for rev in refs:
 if rev!='INDEX':
  scan('metadata '+rev[:8],git('show','-s','--format=%an %ae %cn %ce %B',rev))
 for item in items(rev):
  head,path=item.split(b'\t',1)
  oid=head.split()[1 if rev=='INDEX' else 2].decode()
  name=path.decode()
  if re.search(r'(?i)(\.p12|\.p8|\.key|\.pem|\.log|\.mp4|\.mov|\.env.*|\.gpx|\.mobileprovision|\.sqlite)$|(?:^|/)(secrets?|credentials|xcuserdata)(?:[./]|$)',name):risks.add((name,'path'))
  if oid in seen:continue
  seen.add(oid)
  raw=git('cat-file','blob',oid)
  if name.endswith('.npz'):
   with zipfile.ZipFile(io.BytesIO(raw)) as z:
    assert set(z.namelist())=={n+'.npy' for n in ('fields','times','issued','origin','step')}
    for f in z.namelist():scan(name,z.read(f))
  else:
   raw.decode('utf-8')
   scan(name,raw)
print('revisions',len(refs),'unique files',len(seen),'flags',len(risks))
for name,kind in sorted(risks):print(kind,name)
sys.exit(bool(risks))
