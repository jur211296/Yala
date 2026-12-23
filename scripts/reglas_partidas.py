#!/usr/bin/env python3
"""Índice y comprobación de las dos reglas de `.claude/rules/` que viven partidas en carpetas.

Por qué: Claude Code entrega cada regla cortada a los 150.000 caracteres («Only the start of this
file is shown»). `swiftdata-cloudkit.md` (368 KB) y `swiftui-ds.md` (169 KB) llegaban a medias. Desde
el 2026-12-22 cada una es un ÍNDICE con las rutas de siempre, y su texto vive en partes por tema que
se cargan con las rutas de su tema.

Qué comprueba (sale 1 si algo falla):
  1. ninguna parte ni índice pasa de TOPE caracteres (el corte medido es 150.000);
  2. el índice está al día: cada regla de cada parte sale en él;
  3. las partes cubren todas las rutas del índice, y ninguna ruta de una parte está fuera de ellas;
  4. todo archivo que una regla NOMBRA, dentro de las rutas del índice, activa la parte donde vive.
     Cuenta como nombrar: la ruta o el nombre del archivo, y un tipo de primer nivel declarado en él. Un tipo que
     declaran varios archivos se da por bueno si uno activa la parte. Los modelos de `Yala/Models/`
     cuentan por archivo o por miembro (`TransactionItem.tagIDs`), no por el nombre suelto: «una
     `TransactionItem`» habla del dato, y exigirlo cargaría todas las partes al tocar un modelo.

Uso: python3 scripts/reglas_partidas.py [--apply]     # --apply reescribe los dos índices
"""
import os
import re
import subprocess
import sys

TOPE = 140_000
REGLAS = '.claude/rules'
FAMILIAS = {'swiftdata-cloudkit.md': 'datos-y-nube', 'swiftui-ds.md': 'diseno'}
INI = '<!-- PARTES:inicio — generado por scripts/reglas_partidas.py, no editar a mano -->'
FIN = '<!-- PARTES:fin -->'


def leer(f):
    with open(f, encoding='utf-8') as h:
        return h.read()


def a_regex(glob):
    """Los globs de `paths:`: `**` cruza carpetas, `*` no."""
    r = re.escape(glob).replace(r'\*\*', '\0').replace(r'\*', '[^/]*').replace('\0', '.*')
    return re.compile('^' + r + '$')


def cabecera(texto):
    m = re.match(r'(?s)\A---\n(.*?)\n---\n', texto)
    fm = m.group(1) if m else ''
    desc = re.search(r'^description: (.+)$', fm, re.M)
    return (desc.group(1) if desc else ''), re.findall(r'^  - "(.+)"$', fm, re.M)


def reglas(texto):
    """Las viñetas de primer nivel de una parte: [(título, cuerpo)]."""
    cuerpo = re.sub(r'(?s)\A---\n.*?\n---\n', '', texto)
    out, actual = [], None
    for linea in cuerpo.split('\n'):
        if linea.startswith('- '):
            actual = [linea]
            out.append(actual)
        elif re.match(r'#{1,6} ', linea):
            actual = None
        elif actual is not None:
            actual.append(linea)
    res = []
    for b in out:
        t = '\n'.join(b)
        m = re.match(r'(?s)- \*\*(.+?)\*\*', t)
        tit = m.group(1) if m else t[2:].split('\n')[0]
        res.append((re.sub(r'\s+', ' ', tit).strip(), t))
    return res


def recortar(t, n=130):
    return t if len(t) <= n else t[:n].rsplit(' ', 1)[0] + '…'


def declaraciones(ficheros):
    por = {}
    for f in ficheros:
        base = os.path.basename(f)
        por.setdefault(base, set()).add(f)
        if f.endswith('.swift'):
            por.setdefault(base[:-6], set()).add(f)
            for m in re.finditer(r'(?m)^(?:[\w@()]+ )*(?:class|struct|enum|actor|protocol) ([A-Z]\w+)', leer(f)):
                por.setdefault(m.group(1), set()).add(f)
    return por


def nombrados(cuerpo, ficheros, decl):
    """[(cita, candidatos)] de los archivos del ámbito que nombra una regla."""
    citas = {}
    for q in re.findall(r'`([^`\n]+)`', cuerpo):
        for p in re.findall(r'[\w+./-]+\.(?:swift|ckdb|json|plist|md)\b', q):
            hay = {f for f in ficheros if f == p or f.endswith('/' + p)}
            if hay:
                citas[p] = hay
        for m in re.finditer(r'(?<![\w./+-])([A-Z][\w+]*)(\.\w+)?', q):
            w, miembro = m.group(1), m.group(2)
            hay = decl.get(w, set())
            if hay and all(f.startswith('Yala/Models/') for f in hay) and (not miembro or miembro == '.self'):
                continue
            if hay:
                citas.setdefault(w, hay)
    return citas.items()


def indice(carpeta, partes):
    n = sum(len(p['reglas']) for p in partes)
    b = [INI, '', '## Las partes (%d reglas en %d archivos)' % (n, len(partes)), '',
         '> Cada parte se carga sola al tocar un archivo de sus rutas. **Si tu tarea es de un tema cuya parte no',
         '> se ha cargado, ábrela entera con `Read`**: caben sin cortarse. Una cita del tipo «regla «X» de este',
         '> archivo» se busca aquí por su título, y la parte está encima.', '']
    for p in partes:
        b += ['### [`%s/%s`](%s/%s)' % (carpeta, p['nombre'], carpeta, p['nombre']), '', p['desc'], '']
        b += ['- ' + recortar(t) for t, _ in p['reglas']] + ['']
    return '\n'.join(b + [FIN])


def main():
    aplicar = '--apply' in sys.argv
    repo = subprocess.run(['git', 'ls-files', '-co', '--exclude-standard'], capture_output=True, text=True,
                          check=True).stdout.splitlines()
    repo = [f for f in repo if os.path.isfile(f)]
    errores = []
    for madre, carpeta in FAMILIAS.items():
        ruta = os.path.join(REGLAS, madre)
        texto = leer(ruta)
        _, globs = cabecera(texto)
        madre_rx = [a_regex(g) for g in globs]
        ambito = [f for f in repo if any(r.match(f) for r in madre_rx)]
        decl = declaraciones(ambito)
        partes = []
        for nombre in sorted(os.listdir(os.path.join(REGLAS, carpeta))):
            t = leer(os.path.join(REGLAS, carpeta, nombre))
            desc, gs = cabecera(t)
            partes.append({'nombre': nombre, 'desc': desc, 'globs': gs, 'reglas': reglas(t), 'largo': len(t),
                           'rx': [a_regex(g) for g in gs]})
        nuevo = re.sub(r'(?s)' + re.escape(INI) + '.*?' + re.escape(FIN), lambda _: indice(carpeta, partes), texto)
        if INI not in texto:
            errores.append('%s: falta el bloque PARTES' % madre)
        elif nuevo != texto:
            if aplicar:
                with open(ruta, 'w', encoding='utf-8') as h:
                    h.write(nuevo)
                texto = nuevo
            else:
                errores.append('%s: el índice no está al día (corre --apply)' % madre)
        for n, largo in [(madre, len(texto))] + [(carpeta + '/' + p['nombre'], p['largo']) for p in partes]:
            if largo > TOPE:
                errores.append('%s: %d caracteres, más de %d' % (n, largo, TOPE))
        for f in ambito:
            if not any(r.match(f) for p in partes for r in p['rx']):
                errores.append('%s: %s no activa ninguna parte' % (madre, f))
        for p in partes:
            nom = carpeta + '/' + p['nombre']
            activa = {f for f in repo if any(r.match(f) for r in p['rx'])}
            for g, r in zip(p['globs'], p['rx']):
                casan = [f for f in repo if r.match(f)]
                if not casan:
                    errores.append('%s: la ruta `%s` no casa con nada' % (nom, g))
                if any(f not in set(ambito) for f in casan):
                    errores.append('%s: la ruta `%s` se sale de las de %s' % (nom, g, madre))
            faltan = {}
            citas = 0
            for tit, cuerpo in p['reglas']:
                for cita, hay in nombrados(cuerpo, ambito, decl):
                    citas += 1
                    if not hay & activa:
                        faltan.setdefault(' o '.join(sorted(hay)), recortar(tit, 60))
            for f, tit in sorted(faltan.items()):
                errores.append('%s: «%s» nombra %s, que no la activa' % (nom, tit, f))
            print('  %-48s %7d caracteres · %3d reglas · %4d citas · %d archivos la activan'
                  % (nom, p['largo'], len(p['reglas']), citas, len(activa)))
        print('  %-48s %7d caracteres (índice)' % (madre, len(texto)))
    for e in errores:
        print('ERROR ' + e)
    print('reglas partidas: %s' % ('%d errores' % len(errores) if errores else 'en orden'))
    return 1 if errores else 0


if __name__ == '__main__':
    sys.exit(main())
