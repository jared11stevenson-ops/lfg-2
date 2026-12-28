"""Write assets/motion.js: gait cycles by speed and the two captured throws, in the animator's pose layout."""
from gait import *
HB,SB=.27,-.40
G=[]
for f,a,b in(('16_31-walk',1.2,3.5),('16_35-run-jog',0,9),('16_45-run-jog',0,9)):
    m,C=cycle(f'mo/{f}.glb',a,b); C[:,3]+=HB; C[:,6]+=SB; print(f,m,'lean',C[:,3].mean().round(2),C[:,6].mean().round(2)); G.append((m,C))
th={}
for n,f,t0 in(('backhand','79_92-frisbee',6.55),('forehand','124_09-frisbee',16.4)):
    T,P,_=tracks(f'mo/{f}.glb'); v=np.gradient(sg(P['hand_r'],9,2,axis=0),T,axis=0); sp=np.linalg.norm(v[:,[0,2]],axis=1); w=(np.abs(T-t0)<.25); i=np.argmax(np.where(w,sp,0)); yaw=np.arctan2(v[i,0],v[i,2]); print(n,'peak',T[i],sp[i],'throw yaw',np.degrees(yaw))
    T,X,mm=vec(f'mo/{f}.glb',yaw); X[:,3]+=HB; X[:,6]+=SB; X[:,0]-=X[i,0]; X[:,2]-=X[i,2]; ts=np.linspace(-.32,.52,15); R=np.stack([[np.interp(T[i]+d,T,X[:,k]) for k in range(36)] for d in ts]); th[n]=R
    print(n,'hipyaw',R[:,4].round(2).tolist(),'spyaw',R[:,7].round(2).tolist()); print('RH',R[:,12:15].round(2).tolist())
js=lambda A:json.dumps(np.round(A*1000).astype(int).ravel().tolist(),separators=(',',':'))
o="// Motion captured from real people (CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu), converted to the animator's pose vector.\n// Each frame is 36 numbers in thousandths: hips, spine, hands, elbows, feet.\nexport const GAITS = [\n"
for m,C in G: o+=f"  {{ speed: {m['speed']:.3f}, freq: {m['freq']:.3f}, k: {js(C)} }},\n"
o+="];\nexport const THROWS = {\n  t0: -.32, t1: .52,\n"+''.join(f"  {n}: {js(R)},\n" for n,R in th.items())+"};\n"; open('assets/motion.js','w').write(o); print(len(o))
