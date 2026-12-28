import json,struct,numpy as np
def load(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bo=20+n; bn=struct.unpack('<I',b[bo:bo+4])[0]; B=b[bo+8:bo+8+bn]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; T={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); return np.frombuffer(B,T,a['count']*c,o).reshape(a['count'],c)
    return j,acc
if __name__=='__main__':
    import sys
    for f in sys.argv[1:]:
        j,acc=load(f); N=j['nodes']; an=j['animations'][0]; t=acc(an['samplers'][0]['input']); print(f,len(N),len(an['channels']),t.shape,t[-1]); 
    print([(i,n.get('name'),np.round(n.get('translation',[0,0,0]),3).tolist(),np.round(n.get('rotation',[0,0,0,1]),2).tolist(),n.get('children')) for i,n in enumerate(N)][:40])
