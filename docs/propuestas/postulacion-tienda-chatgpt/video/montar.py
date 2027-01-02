#!/usr/bin/env python3
"""Monta el video demo de 90 s para la tienda de ChatGPT a partir de las tomas grabadas.

Uso: python3 montar.py <carpeta-de-tomas> <salida.mp4> [--ensayo]

Lee tomas.json (escenas, subtítulos y recortes). Si falta una toma, no monta nada y dice cuál. Con --ensayo pone un
cartel «MISSING TAKE» en su lugar, para probar el montaje: ese resultado no se publica. Necesita ffmpeg y Pillow."""
import json, pathlib, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFont

W, H, BANDA, FPS, TOPE = 1920, 1080, 130, 30, 90
FONDO = "0x0B0B1A"
FUENTE = "/System/Library/Fonts/Helvetica.ttc"


def ff(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, args)], check=True)


def sonda(f, campos):
    return subprocess.run(["ffprobe", "-v", "error", "-show_entries", campos, "-of", "csv=p=0", str(f)],
                          check=True, capture_output=True, text=True).stdout.split()


def texto(d, caja, t, tam, color):
    d.text(caja, t, font=ImageFont.truetype(FUENTE, tam, index=1), fill=color, anchor="mm")


def capa(destino, sub, etiqueta):
    """Banda inferior con el subtítulo; la etiqueta va arriba a la izquierda."""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((0, H - BANDA, W, H), fill=(11, 11, 26, 255))
    texto(d, (W / 2, H - BANDA / 2), sub, 50, "white")
    if etiqueta:
        d.rounded_rectangle((60, 50, 330, 114), 32, fill=(79, 70, 229, 255))
        texto(d, (195, 82), etiqueta, 32, "white")
    im.save(destino)


def cartel(destino, nombre):
    im = Image.new("RGB", (W, H - BANDA), (120, 20, 40))
    d = ImageDraw.Draw(im)
    texto(d, (W / 2, 400), "MISSING TAKE", 110, "white")
    texto(d, (W / 2, 530), nombre, 56, "white")
    im.save(destino)


def main():
    ensayo = "--ensayo" in sys.argv
    args = [a for a in sys.argv[1:] if a != "--ensayo"]
    if len(args) != 2:
        sys.exit(__doc__)
    tomas, salida = map(pathlib.Path, args)
    escenas = json.loads((pathlib.Path(__file__).parent / "tomas.json").read_text())["escenas"]
    total = sum(e["dur"] for e in escenas)
    if total > TOPE:
        sys.exit(f"El guion suma {total} s; el tope es {TOPE}.")
    faltan = [t[0] for e in escenas for t in e["tomas"] if not (tomas / t[0]).exists()]
    if faltan and not ensayo:
        sys.exit("Faltan tomas: " + ", ".join(faltan))

    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        lista = []
        for i, e in enumerate(escenas):
            if sum(b - a for _, a, b in e["tomas"]) != e["dur"]:
                sys.exit(f"Los recortes de la escena {i + 1} no suman {e['dur']} s.")
            capa(tmp / f"c{i}.png", e["sub"], e.get("etiqueta"))
            for j, (nombre, a, b) in enumerate(e["tomas"]):
                f, dur, trozo = tomas / nombre, b - a, tmp / f"{i}-{j}.mp4"
                if f.exists():
                    # El recorte va por filtro: el video del simulador solo guarda fotogramas cuando cambia la pantalla.
                    entrada = ["-i", f]
                    corte = f"fps={FPS},trim=start={a},setpts=PTS-STARTPTS,"
                else:
                    cartel(tmp / f"x{i}{j}.png", nombre)
                    entrada, corte = ["-loop", "1", "-t", dur, "-i", tmp / f"x{i}{j}.png"], f"fps={FPS},"
                margen = 40 if e.get("movil") else 0
                alto = H - BANDA
                filtro = (f"[0:v]{corte}scale={W}:{alto - margen}:force_original_aspect_ratio=decrease,"
                          f"pad={W}:{H}:(ow-iw)/2:({alto}-ih)/2:color={FONDO},setsar=1,"
                          f"tpad=stop_mode=clone:stop_duration={dur}[v];[v][1:v]overlay,format=yuv420p")
                ff(*entrada, "-i", tmp / f"c{i}.png", "-filter_complex", filtro, "-t", dur, "-an",
                   "-c:v", "libx264", "-crf", "20", "-r", FPS, trozo)
                lista.append(f"file '{trozo}'")
        (tmp / "lista.txt").write_text("\n".join(lista))
        ff("-f", "concat", "-safe", "0", "-i", tmp / "lista.txt", "-an", "-c:v", "libx264", "-preset", "slow",
           "-crf", "23", "-pix_fmt", "yuv420p", "-movflags", "+faststart", salida)

    dur = float(sonda(salida, "format=duration")[0])
    tipos = sonda(salida, "stream=codec_type")
    if dur > TOPE + 0.05 or tipos != ["video"]:
        sys.exit(f"Salida incorrecta: {dur} s, pistas {tipos}.")
    # Un cuadro por escena, para revisar subtítulos y que no se vea ninguna credencial.
    hoja = salida.with_name(salida.stem + "-cuadros.png")
    centros, t = [], 0
    for e in escenas:
        centros.append(int((t + e["dur"] * 0.8) * FPS))
        t += e["dur"]
    sel = "+".join(f"eq(n\\,{n})" for n in centros)
    ff("-i", salida, "-vf", f"select='{sel}',scale=640:-1,tile=3x3", "-frames:v", "1", hoja)
    print(f"{'ENSAYO, no publicar · ' if faltan else ''}{salida} · {dur:.1f} s · "
          f"{salida.stat().st_size / 1e6:.1f} MB · cuadros: {hoja}")


if __name__ == "__main__":
    main()
