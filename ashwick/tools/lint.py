"""Flags 'dangling else' traps: a one-line if containing another one-line if, followed by elif/else at the same indent."""
import re,sys,glob
for f in glob.glob('**/*.gd',recursive=True):
    L=open(f).read().split('\n')
    for i,l in enumerate(L[1:],1):
        m=re.match(r'(\t*)(elif|else)\b',l)
        if m:
            j=i-1
            while not L[j].strip(): j-=1
            p=L[j]
            if re.match(r'\t*',p).group()==m[1] and len(re.findall(r'(?:^|[:;]\s|\t)(?:if|elif) ',p))>1: print(f'{f}:{j+1}: {p.strip()[:150]}')
