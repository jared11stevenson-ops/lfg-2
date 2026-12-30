"""Writes GAME_BIBLE.md: tools/bible.md (the words) with every {{table}} filled in from data/, so that the numbers cannot go stale. Run after gen_data.py."""
import json,re,os
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); g=lambda n:json.load(open(f'{R}/data/{n}.json')); T={}
def tab(h,rows): return '| '+' | '.join(h)+' |\n|'+'---|'*len(h)+'\n'+'\n'.join('| '+' | '.join(str(c).replace('\n',' ').replace('|','/') for c in r)+' |' for r in rows)
C,K,TR,W,B,E,BO,BI=[g(n) for n in 'classes skills trees weapons buildings enemies bosses biomes'.split()]
nm=lambda t,i:t.get(i,{}).get('name',i)
T['classes']=tab(['Hero','Title','Power','Weapons','Paths'],[(v['name'],v['title'],f"**{v['res']['name']}**",', '.join(nm(W,w) for w in v['weapons']),' or '.join(p['name'] for p in v['paths'])) for v in C.values()])
def sk(c):
    v=C[c]; own=[k for k in K if K[k].get('cls',k.split('_')[0])==c or k.startswith(c[:3]+'_')]; S=[k for k in own if not K[k].get('ult') and not k.endswith(('_ult','_ult2'))]; U=[k for k in own if k not in S]
    st=[n['name'] for k,n in TR[c].items() if n.get('stance') or n.get('style')] if isinstance(TR[c],dict) else []
    o=f"**{v['name']}, {v['title']}.** {v['desc']}\n\n"+'\n'.join(f"- {'*Ultimate:* ' if k in U else ''}**{K[k]['name']}.** {K[k].get('desc','')}" for k in S+U)
    return o
T['skills']='\n\n'.join(sk(c) for c in C)
import sys; sys.path.insert(0,R+'/tools'); import style_text as ST
T['styles']=tab(['Hero','Three ways to fight'],[(C[c]['name'],'; '.join(f"**{q['name']}**" if isinstance(q,dict) and 'name' in q else str(q)[:40] for q in v)) for c,v in ST.ST_.items()])
PL=g('places'); T['places']=tab(['Place','Forest','What happens when you touch it','Page'],[(v['name'],BI[v['forest']]['name'],v['stir'],v['title']) for v in PL.values()])
T['biomes']=tab(['Forest','Opens at town level','Common enemies','Lords'],[(v['name'],v.get('town',1),', '.join(nm(E,e) for e in v['fodder']),', '.join(nm(BO,b) for b in v['bosses'])) for v in BI.values()])
T['elites']=tab(['Name','Kind','Behavior'],[(v['name'],'mini boss' if v.get('mini') else v['tier'],v.get('behavior') or 'several attacks of its own') for v in E.values()])
T['buildings']=tab(['Building','What it is for'],[(v['name'],v.get('desc','')) for v in B.values()])
for n,h in [('jobs','Job'),('flaws','Flaw'),('survivor_skills','Trade'),('seats','Seat'),('defenses','Defense'),('duties','Duty'),('quests','Promise'),('beasts','Beast'),('sets','Set'),('traits','Trait'),('omens','Omen'),('council','Argument'),('boons','Special piece')]: T[n]=', '.join(v.get('name',v.get('title',k)) for k,v in g(n).items()).replace('{a}','someone')+'.'
SO=g('souls'); T['souls']=tab(['Who','Arrives','What they are','What comes for them'],[(v['name'],f"from day {v['day']}" if v['day']<900 else 'only if Maud is told',v['who'],nm(g('things'),v['thing']) or 'nothing') for v in SO.values()])
SC=g('scenes'); T['scenes']=tab(['Scene','Pictures','First words'],[(k,len(v),v[0]['text'][:110]) for k,v in SC.items()])
L=g('lore'); cats={}
for k,v in L.items(): cats.setdefault(v['cat'],[]).append(v['name'])
T['lore']=tab(['Section','Pages'],[(c,', '.join(n)) for c,n in cats.items()])
CH=g('changelog'); it=CH if isinstance(CH,list) else list(CH.values()) if not 'versions' in CH else CH['versions']
keys=list(CH) if isinstance(CH,dict) else None
T['versions']='\n'.join(f"- **{k}** {v.get('title',v.get('name','')) if isinstance(v,dict) else ''}" for k,v in (CH.items() if keys else [(v.get('version',v.get('v','')),v) for v in CH]))
T['counts']=', '.join(f"{len(g(n))} {w}" for n,w in [('classes','heroes'),('skills','skills'),('enemies','enemies and mini bosses'),('bosses','lords'),('weapons','weapons'),('sets','armor sets'),('traits','traits'),('omens','omens'),('buildings','buildings'),('survivor_skills','trades'),('flaws','flaws'),('secrets','secrets'),('town_events','town decisions'),('souls','people with stories'),('lore','Codex pages')])
s=open(R+'/tools/bible.md').read(); miss=set(re.findall(r'\{\{(\w+)\}\}',s))-set(T); assert not miss,miss
o=re.sub(r'\{\{(\w+)\}\}',lambda m:T[m[1]],s); open(R+'/GAME_BIBLE.md','w').write(o); print(len(o.split()),'words')
