#!/usr/bin/env python3
"""Cut the Ashwick v1.0 showcase from the Movie Maker recordings (tools/reel/batch.sh).

  python3 tools/reel/cut.py <out.mp4> [--crf 19] [--scale 1920:1080] [--abr 192k] [--preset slow]

Each segment: (recording, seconds after its REEL START, duration, title, subline[, label y as a fraction of h]). title '' = no label;
title None = the end card plate (blurred and darkened, the game's name on top). Labels use the game's own serif
(DejaVu Serif Bold, as UiTheme.serif() resolves on Linux) in bone, the version line in gold.
"""
import re, subprocess, sys

R = '/home/user/rec_ashwick/'
SERIF = '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
SANS = '/usr/share/fonts/opentype/inter/Inter-SemiBold.otf'
SANS_M = '/usr/share/fonts/opentype/inter/Inter-Medium.otf'
BONE = '0xE8DCC2'
GOLD = '0xD4A24C'

SEGS = [
    ('title', 0.2, 5.2, '', ''),
    ('c_nazarite2', 0.3, 3.4, 'SEVEN CALLINGS', 'v0.1 – v0.4'),
    ('c_prophet2', 0.3, 2.6, '', ''),
    ('c_shepherd', 0.3, 2.8, '', ''),
    ('woods', 0.3, 3.6, 'ROADS THAT RETURN', 'six woods · a new road every time'),
    ('milepost', 0.4, 2.2, '', ''),
    ('refuge', 0.3, 3.8, 'THE REFUGE', 'rescue survivors · raise the buildings'),
    ('b_moon', 0.3, 4.4, 'ALPHA OF THE HOLLOW MOON', 'bosses · v0.1 – v0.4'),
    ('b_count', 2.2, 3.2, 'COUNT VASILE MORROW', ''),
    ('b_maw', 0.3, 3.2, 'THE MAW OF MANY', ''),
    ('b_stone', 0.3, 3.2, 'MOTHER OF STONE', ''),
    ('siege3', 0.3, 3.4, 'NIGHT SIEGE', 'v0.5'),
    ('knocker3', 0.5, 4.2, 'THE KNOCKER', 'the siege boss'),
    ('mastery', 0.3, 4.0, 'RELICS AND MASTERIES', 'v0.6'),
    ('mastery_ui', 0.3, 2.2, '', ''),
    ('town', 0.9, 4.1, 'THE TOWN REMEMBERS', 'v0.7', 0.10),
    ('questlog', 0.3, 2.2, '', ''),
    ('orchard', 0.3, 3.2, 'DEEPER WOODS', 'v0.8 · the Orchard of Hands'),
    ('mill_rise', 0.6, 3.6, 'THE DROWNED MILL', 'the water rises'),
    ('b_orchardist2', 0.3, 3.2, 'THE ORCHARDIST', ''),
    ('b_millwife', 0.2, 2.8, 'THE MILLWIFE', ''),
    ('kin_occultist', 1.7, 4.3, 'KINDRED', 'v0.9 · survivors fight beside you'),
    ('kin_scout', 0.3, 2.6, '', ''),
    ('endless_run', 0.2, 2.8, 'THE ENDLESS COUNT', 'v0.95 · cycles, curses, the weekly Tallied Road'),
    ('picker', 0.3, 2.5, '', ''),
    ('weekly', 0.3, 2.2, '', ''),
    ('book', 0.2, 3.6, '', ''),
    ('dawn2', 0.9, 5.3, 'THE DAWN ROAD', 'v1.0 · the final chapter', 0.10),
    ('ending', 0.3, 5.6, '', ''),
    ('endplate', 0.3, 4.6, None, None),
]


def start_of(name):
    log = open(R + name + '.log').read()
    m = re.search(r'REEL START (\d+)', log)
    return int(m.group(1)) / 30.0 if m else 0.0


def esc(t):
    return t.replace('\\', '\\\\').replace(':', '\\:').replace("'", '\u2019').replace('%', '\\%')


def main():
    out = sys.argv[1]
    opts = dict(zip(sys.argv[2::2], sys.argv[3::2]))
    crf = opts.get('--crf', '19')
    scale = opts.get('--scale', '1920:1080')
    abr = opts.get('--abr', '192k')
    preset = opts.get('--preset', 'slow')
    inputs, vparts, aparts = [], [], []
    for i, seg in enumerate(SEGS):
        f, s, d, lab, sub = seg[:5]
        ly = seg[5] if len(seg) > 5 else 0.70
        ss = start_of(f) + s
        inputs += ['-ss', '%.3f' % ss, '-t', str(d), '-i', R + f + '.avi']
        v = f'[{i}:v]setpts=PTS-STARTPTS,fps=30,scale=1920:1080,format=yuv420p'
        if lab:
            a_in = f"min(1,max(0,(t-0.2)/0.35))*min(1,max(0,({d}-t)/0.3))"
            v += (f",drawtext=fontfile={SERIF}:text='{esc(lab)}':fontsize=54:fontcolor={BONE}:"
                  f"x=(w-text_w)/2:y=h*{ly}:alpha='{a_in}':"
                  f"box=1:boxcolor=black@0.45:boxborderw=24|40:shadowcolor=black@0.7:shadowx=3:shadowy=3")
            if sub:
                sub_txt = re.sub(r'V(\d)', r'v\1', sub.upper())
                a_sub = f"min(1,max(0,(t-0.45)/0.35))*min(1,max(0,({d}-t)/0.3))"
                v += (f",drawtext=fontfile={SANS}:text='{esc(sub_txt)}':fontsize=30:fontcolor={GOLD}:"
                      f"x=(w-text_w)/2:y=h*{ly}+84:alpha='{a_sub}':shadowcolor=black@0.85:shadowx=2:shadowy=2")
        if lab is None:
            v += (",gblur=sigma=9,eq=brightness=-0.22:saturation=0.7,drawbox=x=0:y=ih*0.86:w=iw:h=ih*0.14:color=black:t=fill,"
                  f"drawtext=fontfile={SERIF}:text='ASHWICK':fontsize=176:fontcolor={BONE}:"
                  f"x=(w-text_w)/2:y=(h/2)-200:alpha='min(1,max(0,(t-0.2)/0.6))':shadowcolor=black@0.7:shadowx=5:shadowy=5,"
                  f"drawtext=fontfile={SERIF}:text='Roads That Return':fontsize=64:fontcolor={GOLD}:"
                  f"x=(w-text_w)/2:y=(h/2)+10:alpha='min(1,max(0,(t-0.6)/0.6))':shadowcolor=black@0.7:shadowx=3:shadowy=3,"
                  f"drawtext=fontfile={SANS_M}:text='Real gameplay  ·  v1.0  ·  Android':fontsize=34:fontcolor=0xC8C2B4:"
                  f"x=(w-text_w)/2:y=(h/2)+120:alpha='min(1,max(0,(t-1.0)/0.6))'")
        vparts.append(v + f'[v{i}]')
        fo = max(0.0, d - 0.08)
        aparts.append(f'[{i}:a]asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo,'
                      f'apad,atrim=0:{d},afade=t=in:st=0:d=0.06,afade=t=out:st={fo:.2f}:d=0.08[a{i}]')
    n = len(SEGS)
    total = sum(x[2] for x in SEGS)
    labels = ''.join(f'[v{i}][a{i}]' for i in range(n))
    graph = ';'.join(vparts + aparts) + ';' + labels + f'concat=n={n}:v=1:a=1[vc][ac];' \
        f'[vc]fade=t=in:st=0:d=0.6,fade=t=out:st={total - 1.0:.2f}:d=1.0,scale={scale}[out];' \
        f'[ac]afade=t=in:st=0:d=0.4,afade=t=out:st={total - 1.4:.2f}:d=1.4,loudnorm=I=-16:TP=-1.5:LRA=11,aresample=48000[aout]'
    cmd = ['ffmpeg', '-v', 'error', '-y'] + inputs + ['-filter_complex', graph, '-map', '[out]', '-map', '[aout]',
           '-c:v', 'libx264', '-preset', preset, '-crf', crf, '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-r', '30',
           '-c:a', 'aac', '-b:a', abr, '-movflags', '+faststart', out]
    print('total', round(total, 1), 's,', n, 'segments')
    subprocess.run(cmd, check=True)


if __name__ == '__main__':
    main()
