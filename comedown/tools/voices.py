# One pass over the handwritten stories: ordinary people get contractions. Officials, Lantern-keepers and SEXTON keep their stiffness,
# and so does anything that is narration. Prints a sample of what it changed.
import re,sys,random
W=r"(?=\s+[a-z])"  # only before another word: "it is." stays
PRE=r"(?<!how )(?<!what )(?<!where )(?<!who )(?<!as )(?<!than )(?<!which )(?<!whatever )(?<!wherever )(?<!why )(?<!when )(?<!if )"
PP=r"(?:been|got|had|done|seen|made|heard|never|always|just|already|only|known|come|gone|taken|given|told|kept|lost|brought|put|read|written|built|found|not|\w{3,}ed)\b"
def con(t):
    o=t
    for a,b in [("cannot","can't"),("will not","won't"),("do not","don't"),("does not","doesn't"),("did not","didn't"),("was not","wasn't"),("were not","weren't"),("would not","wouldn't"),("could not","couldn't"),("should not","shouldn't"),("have not","haven't"),("has not","hasn't"),("had not","hadn't")]:
        t=re.sub(r"\b"+a+r"\b",b,t); A=a[0].upper()+a[1:]; t=re.sub(r"\b"+A+r"\b",b[0].upper()+b[1:],t)
    t=re.sub(r"\b([Ii]t|[Hh]e|[Ss]he|[Tt]hat|[Tt]here) is not\b"," \\1's not".strip(),t); t=re.sub(r"\b(I) am not\b","I'm not",t); t=re.sub(r"\b([Yy]ou|[Ww]e|[Tt]hey) are not\b","\\1're not",t); t=re.sub(r"\bis not\b","isn't",t); t=re.sub(r"\bare not\b","aren't",t)
    t=re.sub(PRE+r"\bI am"+W,"I'm",t); t=re.sub(PRE+r"\b([Yy]ou|[Ww]e|[Tt]hey) are"+W,r"\1're",t); t=re.sub(PRE+r"\b([Ii]t|[Hh]e|[Ss]he|[Tt]hat|[Tt]here|[Hh]ere|[Ww]hat|[Ww]ho|[Ww]here) is"+W,r"\1's",t)
    t=re.sub(r"\b(I|[Yy]ou|[Ww]e|[Tt]hey) have (?="+PP+")",r"\1've ",t); t=re.sub(r"\b([Ii]t|[Hh]e|[Ss]he) has (?="+PP+")",r"\1's ",t); t=re.sub(r"\b(I|[Yy]ou|[Ww]e|[Tt]hey|[Hh]e|[Ss]he|[Ii]t) had (?=(?:been|got|gone|never|always|better|just)\b)",r"\1'd ",t)
    t=re.sub(r"\b(I|[Yy]ou|[Ww]e|[Tt]hey|[Hh]e|[Ss]he|[Ii]t) will"+W,r"\1'll",t); t=re.sub(r"\b(I|[Yy]ou|[Ww]e|[Tt]hey|[Hh]e|[Ss]he) would"+W,r"\1'd",t)
    return t
STIFF=re.compile(r"secretary|magistrate|councillor|master|professor|judge|inspector|registrar|registry|clerk|physician|doctor|lawyer|advocate|notary|historian|archivist|census|auditor|assessor|minister|bishop|priest|lantern|conductor|governor|ambassador|butler|librarian|surveyor|engineer|machine|automat|bell",re.I)
S="'((?:[^'\\\\\\n]|\\\\.)*)'"; changed=[]
def q(m,t): return t.replace("'","\\'")
def fix(s):
    raw=s.replace("\\'","'"); n=con(raw)
    if n!=raw: changed.append((raw,n))
    return n.replace("'","\\'")
def run(f,arr=('calls','during','talk','say')):
    out=[]; stiff=set()
    for ln in open(f).read().split('\n'):
        if re.search(r"\{ id: '",ln): stiff=set()
        for k,body in re.findall(r"\b([abde]): \{ n: '(?:[^'\\]|\\.)*'([^}]*)\}",ln):
            (stiff.add if STIFF.search(body) else stiff.discard)(k)
        m=re.search(r"\ba: \['(?:[^'\\]|\\.)*', '\w', \d+, '((?:[^'\\]|\\.)*)'\]",ln)
        if m: stiff={'a'} if STIFF.search(m[1]) else set()
        ln=re.sub(r"\['([abden])', "+S,lambda m:m[0] if m[1] in stiff else f"['{m[1]}', '{fix(m[2])}'",ln)
        ln=re.sub(r"\b(cry|cry2|caught): "+S,lambda m:f"{m[1]}: '{fix(m[2])}'",ln)
        for k in arr: ln=re.sub(r"\b("+k+r"): \[((?:"+S+r"(?:, )?)+)\]",lambda m:f"{m[1]}: ["+re.sub(S,lambda z:"'"+fix(z[1])+"'",m[2])+"]",ln)
        # a clue somebody says out loud has a fourth part: who said it
        ln=re.sub(r"\[("+S+"), "+S+r", ('\w+'), ('(?:[^'\\]|\\.)*')\]",lambda m:f"[{m[1]}, '{fix(m[3])}', {m[4]}, {m[5]}]",ln)
        out.append(ln)
    open(f,'w').write('\n'.join(out))
for f in sys.argv[1:]: run(f)
print(len(changed),'lines changed'); random.seed(4)
for a,b in random.sample(changed,min(70,len(changed))): print('-',b)
