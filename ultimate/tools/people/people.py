import human as H
def F(**k): return {n.replace('__','/').replace('_','-'):v for n,v in k.items()}
c,a,k='caucasian','asian','african'
# sex, race mix, muscle, weight, height, face targets
PEOPLE=[
 ('male',{c:1},.78,.42,.1,{'nose/nose-hump-incr':.35,'chin/chin-width-incr':.4,'head/head-square':.5,'cheek/*-cheek-bones-incr':.4}),
 ('male',{k:1},.82,.42,.2,{'head/head-oval':.5,'nose/nose-scale-horiz-incr':.2,'cheek/*-cheek-bones-incr':.5,'mouth/mouth-lowerlip-volume-incr':.3}),
 ('male',{a:1},.72,.40,0,{'head/head-round':.35,'chin/chin-prominent-incr':.3,'eyes/*-eye-scale-incr':.2}),
 ('male',{c:.55,k:.45},.80,.45,.1,{'head/head-rectangular':.45,'chin/chin-jaw-drop-incr':.3,'nose/nose-width2-incr':.3}),
 ('male',{c:.7,a:.3},.70,.36,.25,{'head/head-triangular':.4,'nose/nose-curve-convex':.4,'cheek/*-cheek-inner-decr':.4,'ears/*-ear-wing-incr':.35}),
 ('male',{k:.75,c:.25},.88,.50,.0,{'head/head-diamond':.4,'chin/chin-cleft-incr':.5,'forehead/forehead-nubian-incr':.2}),
 ('female',{c:1},.72,.42,.1,{'head/head-oval':.6,'nose/nose-point-up':.3,'cheek/*-cheek-bones-incr':.4}),
 ('female',{k:1},.78,.42,.15,{'head/head-oval':.4,'cheek/*-cheek-bones-incr':.5}),
 ('female',{a:1},.70,.40,0,{'head/head-round':.3,'mouth/mouth-scale-horiz-incr':.2}),
 ('female',{c:.55,k:.45},.75,.44,.1,{'head/head-diamond':.4,'nose/nose-scale-vert-incr':.2}),
 ('female',{c:.6,a:.4},.72,.40,.2,{'head/head-invertedtriangular':.4,'eyes/*-eye-scale-incr':.2,'chin/chin-triangle':.4}),
 ('female',{k:.7,c:.3},.82,.46,.1,{'head/head-square':.3,'nose/nose-width2-incr':.2,'mouth/mouth-upperlip-volume-incr':.3}),
]
SK='pk/makehuman_system_assets_cc0/skins/'
SKIN=['young_caucasian_male2','young_african_male','young_asian_male','young_african_male','young_caucasian_male','young_african_male','young_caucasian_female','young_african_female','young_asian_female','young_african_female','young_caucasian_female2','young_african_female']
