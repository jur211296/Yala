#!/usr/bin/env python3
"""Busca parpadeos en un vídeo de pantalla: una zona cambia y vuelve a lo que había en menos de medio segundo.

Uso: parpadeos.py <video.mp4> [umbral=14] · imprime segundo, duración, zona (filas y columnas de una rejilla de 12 pt)
Compara cada cuadro con los de 2 a 30 cuadros después, por bloques de 12 pt. No distingue un parpadeo de una animación de
ida y vuelta (la Gota, un botón pulsado): cada aviso se mira después en los cuadros.
"""
import subprocess, sys, numpy as np
v = sys.argv[1]; um = float(sys.argv[2]) if len(sys.argv) > 2 else 14
W, H, B = 192, 416, 6                                # medio punto por píxel; bloques de 6 px = 12 pt
t = [float(x.split(",")[0]) for x in subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "frame=pts_time", "-of", "csv=p=0", v], capture_output=True, text=True).stdout.split()]
p = subprocess.Popen(["ffmpeg", "-v", "fatal", "-i", v, "-vf", f"scale={W}:{H}:flags=area,format=gray", "-fps_mode", "passthrough", "-f", "rawvideo", "-"], stdout=subprocess.PIPE)
f = []
while len(b := p.stdout.read(W * H)) == W * H:
    a = np.frombuffer(b, np.uint8).reshape(H, W)[: H // B * B].astype(np.float32); f.append(a.reshape(H // B, B, W // B, B).mean((1, 3)))
f = np.stack(f); n = min(len(f), len(t)); ult = -9
for i in range(n - 3):
    for k in range(2, 31):
        if i + k >= n or t[i + k] - t[i] > 0.5: break
        medio = np.abs(f[i + 1:i + k] - f[i]).max(0); vuelve = np.abs(f[i + k] - f[i]) < 2
        z = (medio > um) & vuelve; z[52:64, 24:] = False           # la Gota y el «+»
        if z.sum() >= 24 and t[i] - ult > 0.3:
            r, c = np.where(z); ult = t[i]
            print(f"{t[i]:7.2f}s {1000 * (t[i + k] - t[i]):4.0f} ms bloques {z.sum():4} y {r.min() * 12}-{r.max() * 12 + 12} x {c.min() * 12}-{c.max() * 12 + 12} cambio {medio[z].mean():.0f}")
            break
