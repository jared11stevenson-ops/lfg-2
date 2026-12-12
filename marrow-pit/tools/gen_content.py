#!/usr/bin/env python3
"""Generates data/creatures/species.json, data/mutations/mutations.json and the matching
localization rows from the GDD tables. Re-run after editing the GDD tables."""
import re, json, csv, io, sys
gdd = open('docs/GDD.md', encoding='utf-8').read()
STAT = {'VIG':'vig','MIG':'mig','SPD':'spd','REF':'ref','HIDE':'hide','NERVE':'nerve','DIS':'dis'}
SIZE_SU = {'Small':1,'Medium':2,'Large':4,'Huge':8}
DIET = {'Carnivore':'carnivore','Omnivore':'omnivore','Scavenger':'scavenger','Marrow-eater':'marrow_eater','Herbivore':'herbivore','Rot-eater':'rot_eater'}
rows = [l for l in gdd.splitlines() if l.startswith('| ') and '`creature.' in l]
species = []; loc = {}
for l in rows:
    c = [x.strip() for x in l.strip('|').split('|')]
    name, sid, size, diet, life, vig, mig, spd, ref, hide, nerve, dis, atk, bone = c[:14]
    short = sid.strip('`').split('.')[1]
    d = re.sub(r'\s*\(.*\)', '', diet)
    species.append({'id': sid.strip('`'), 'name_key': f'CREATURE_{short.upper()}_NAME', 'art_id': f'art.creature.{short}',
      'size': size.lower(), 'size_su': SIZE_SU[size], 'diet': DIET[d], 'aquatic': 'aquatic' in diet,
      'lifespan_weeks': int(life), 'base_stats': {'vig':int(vig),'mig':int(mig),'spd':int(spd),'ref':int(ref),'hide':int(hide),'nerve':int(nerve),'dis':int(dis)},
      'base_attack': int(atk), 'bone_value': int(bone)})
    loc[f'CREATURE_{short.upper()}_NAME'] = name
json.dump({'type':'creature','entries':species}, open('data/creatures/species.json','w'), indent=1)
muts = []
for l in gdd.splitlines():
    if l.startswith('| `mutation.'):
        c = [x.strip() for x in l.strip('|').split('|')]
        mid, name, cat, rar, ben, dra = c[0].strip('`'), c[1], c[2], c[3], c[4], c[5]
        short = mid.split('.')[1].upper()
        eff = {}; life = 0
        for txt, sign_default in ((ben, 1), (dra, 1)):
            for m in re.finditer(r'([+-])(\d+) (VIG|MIG|SPD|REF|HIDE|NERVE|DIS)\b', txt):
                if 'while' in txt or 'vs.' in txt or 'wet' in txt or 'dry' in txt or 'below' in txt or 'when' in txt:
                    continue  # conditional effects handled by combat (M4)
                eff[STAT[m.group(3)]] = eff.get(STAT[m.group(3)],0) + (1 if m.group(1)=='+' else -1)*int(m.group(2))
            for m in re.finditer(r'\b(VIG|MIG|SPD|REF|HIDE|NERVE|DIS) ([+-])(\d+)\b', txt):
                if any(w in txt for w in ('while','vs.','wet','dry','below','when','per week')):
                    continue
                eff[STAT[m.group(1)]] = eff.get(STAT[m.group(1)],0) + (1 if m.group(2)=='+' else -1)*int(m.group(3))
            m = re.search(r'Lifespan ([+-])(\d+)%', txt)
            if m: life += (1 if m.group(1)=='+' else -1)*int(m.group(2))
        muts.append({'id': mid, 'name_key': f'MUTATION_{short}_NAME', 'category': cat.lower(), 'rarity': rar.lower(),
          'effects': eff, 'lifespan_pct': life, 'benefit_key': f'MUTATION_{short}_BENEFIT', 'drawback_key': f'MUTATION_{short}_DRAWBACK'})
        loc[f'MUTATION_{short}_NAME'] = name; loc[f'MUTATION_{short}_BENEFIT'] = ben; loc[f'MUTATION_{short}_DRAWBACK'] = dra
json.dump({'type':'mutation','entries':muts}, open('data/mutations/mutations.json','w'), indent=1)
# merge into strings.csv (keep hand-written rows)
existing = {}
for r in csv.reader(open('data/localization/strings.txt', encoding='utf-8')):
    if r and r[0] != 'key': existing[r[0]] = r[1]
existing.update(loc)
out = io.StringIO(); w = csv.writer(out, lineterminator='\n'); w.writerow(['key','en'])
for k in sorted(existing): w.writerow([k, existing[k]])
open('data/localization/strings.txt','w',encoding='utf-8').write(out.getvalue())
print(len(species),'species',len(muts),'mutations',len(existing),'strings')
