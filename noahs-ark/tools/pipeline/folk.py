# The cast. Everyone is measured against Noah, the approved standard, and comes off the same line: base body, face, dress, hair.
#   python folk.py list | json <id>
import sys, json
Y, W, N = 'ny', 'nw', 'n'
dark = ['#1d130c', '#3a281b']; brown = ['#3a2415', '#6b4526']
FOLK = {
 'noah': dict(src=N, tris=(5200, 6200)),
 'lamech': dict(src=N, robe='#8f8a70', mantle='#5a6146', band=['#a89a6a', '#c4b888', '#2c3326'], skin='#8a6046', face=dict(old=1, nose=1.1, jaw=-.5, chin=-.4, neck=-.6), hair=['#cfcac0', '#fbf8f0'], beardL=1.45, hairL=1.1, h=.97, want=dict(h=320, b=340)),
 'japheth': dict(src=Y, age=.18, robe='#cfa766', mantle='#45705a', band=['#d8c48a', '#efe0b0', '#20382c'], skin='#a47856', face=dict(nose=.2, jaw=.5, brow=.4), hair=['#4a2f18', '#7d5530'], stub='#6a4c34', beardL=.42, hairL=.55, iris='#5f6a45'),
 'shem': dict(src=Y, age=.30, robe='#d9cdb4', mantle='#34597f', band=['#c9a35c', '#e0c68a', '#1b2a44'], skin='#946a4c', face=dict(nose=.8, brow=.6, cheek=.4), hair=['#1e140d', '#3c2a1c'], stub='#4a382c', beardL=.75, hairL=.8),
 'ham': dict(src=Y, age=.15, robe='#c09a76', mantle='#85472c', band=['#d9b45c', '#f0d890', '#3a1c14'], skin='#6e452c', face=dict(nose=-.3, jaw=.8, lips=1.4, cheek=.7), hair=['#120c09', '#2a1d16'], stub='#2e2019', beardL=.32, hairL=.38, want=dict(b=240)),
 'jabal': dict(src=Y, age=.55, robe='#a87d52', mantle='#644630', band=['#b59566', '#d2b88a', '#33241a'], skin='#80563a', face=dict(old=.5, nose=1.2, cheek=.5), hair=['#3b2a1c', '#7a6350'], stub='#5c4a3c', beardL=1.0, hairL=.9),
 'tubal': dict(src=Y, age=.40, robe='#5d4f47', mantle='#3a2c26', bare=1, sash=['#3e2414', '#7a5233'], skin='#7c5038', face=dict(jaw=1.6, brow=1.2, nose=.6, neck=1.2), hair=['#17100c', '#30231b'], stub='#33261e', beardL=.55, hairL=.35, bulk=1.12),
 'jubal': dict(src=Y, age=.10, robe='#694a78', mantle='#c9983a', band=['#6b2a4a', '#8f4466', '#efe0b0'], sash=['#c9983a', '#e6c56a'], skin='#a07252', face=dict(nose=-.4, jaw=-.7, chin=-.2, cheek=.3), hair=['#2a1a10', '#573820'], stub='#6b4e3a', beardL=.22, hairL=1.0, want=dict(b=140, s=60)),
 'raider': dict(src=Y, age=.65, robe='#4a3c36', mantle='#6e2a24', band=['#2a1c18', '#3a2a22', '#0f0b0a'], skin='#7a5038', face=dict(jaw=1.2, brow=1.6, nose=1.0, old=.4), hair=['#120d0a', '#2a211c'], stub='#2a201a', beardL=.7, hairL=1.05, bulk=1.08),
 'giant': dict(src=Y, age=.75, robe='#3f3431', mantle='#561e1c', band=['#8a6a3a', '#b08a4c', '#1a100c'], skin='#7e5640', face=dict(jaw=2.2, brow=2.4, nose=1.4, chin=1.6, neck=2.0, old=.6), hair=['#2a130c', '#5a2a18'], stub='#4a2a1e', beardL=1.25, hairL=1.2, bulk=1.16),
 'wife': dict(src=W, woman=1, age=.62, robe='#5d7389', mantle='#e2d0ac', band=['#b08a4c', '#d2b27a', '#3a5270'], skin='#96694c', lips='#8a4a40', face=dict(old=.8, cheek=-.2), hair=['#8a8078', '#cfc8be'], beard=0, want=dict(b=0, s=0, m=0, e=60, h=130), h=.955),
 'japhethw': dict(src=W, woman=1, age=.05, robe='#6d8871', mantle='#eadfc4', band=['#6a9474', '#8fb598', '#d8b26a'], skin='#ac7f60', lips='#9a5248', face=dict(cheek=.2, nose=-.4), hair=['#5a3a1e', '#8c6236'], beard=0, want=dict(b=0, s=0, m=0, e=60, h=130), h=.94, iris='#5f6a45'),
 'shemw': dict(src=W, woman=1, age=.05, robe='#8c6473', mantle='#ecdcc8', band=['#7e3a54', '#a85a78', '#e0c68a'], skin='#a07052', lips='#94463e', face=dict(cheek=.5, nose=.1), hair=dark, beard=0, want=dict(b=0, s=0, m=0, e=64, h=130), h=.94),
 'hamw': dict(src=W, woman=1, age=.05, robe='#b38a50', mantle='#8a4a38', band=['#e0b85a', '#f0d490', '#3a1c14'], skin='#744a30', lips='#7a3a34', face=dict(cheek=.8, lips=1.0, nose=-.2), hair=['#120c09', '#241812'], beard=0, want=dict(b=0, s=0, m=0, e=60, h=130), h=.945),
}
if __name__ == '__main__': print('\n'.join(FOLK) if sys.argv[1] == 'list' else json.dumps(FOLK[sys.argv[2]]))
