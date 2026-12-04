"""LIMI — mesure de continuité visuelle d'une vidéo : écart moyen entre images consécutives
(niveaux de gris 240×126). Imprime les pics et extrait une planche autour du plus grand saut
d'une fenêtre donnée.  python tools/frame_jumps.py video.mp4 [t0 t1] [planche.png]"""
import subprocess
import sys

import numpy as np

v = sys.argv[1]
t0, t1 = (float(sys.argv[2]), float(sys.argv[3])) if len(sys.argv) > 3 else (0, 1e9)
w, h = 240, 126
dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", v], capture_output=True, text=True).stdout)
p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", v, "-vf", f"scale={w}:{h},format=gray", "-f", "rawvideo", "-"], capture_output=True)
a = np.frombuffer(p.stdout, dtype=np.uint8).reshape(-1, h, w).astype(np.float32)
fps = len(a) / dur
d = np.abs(np.diff(a, axis=0)).mean(axis=(1, 2))
sel = [(i, d[i]) for i in range(len(d)) if t0 <= i / fps <= t1]
med = float(np.median([x for _, x in sel]))
top = sorted(sel, key=lambda x: -x[1])[:6]
print(f"images={len(a)} fps={fps:.1f} fenêtre {t0}-{t1}s médiane={med:.2f}")
for i, x in sorted(top):
    print(f"  t={i / fps:.2f}s diff={x:.1f} ({x / max(med, 0.01):.1f}× médiane)")
if len(sys.argv) > 4:
    i = top[0][0]
    ts = max(0, i / fps - 0.35)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-ss", f"{ts:.2f}", "-t", "0.7", "-i", v, "-vf", "fps=30,scale=400:-1,tile=7x3", "-frames:v", "1", sys.argv[4]], check=True)
