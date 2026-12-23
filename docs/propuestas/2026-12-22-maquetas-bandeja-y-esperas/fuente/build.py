#!/usr/bin/env python3
"""Genera el lienzo de Design (project/) y la copia local (index.html) de las maquetas de Bandeja y esperas.
Uso: python3 build.py            (los artboards salen de aquí: no se editan a mano)
Medidas calcadas de la captura real de la Bandeja del 18-dic (img/13-bandeja-vacia.jpg de la revisión de la mascota) y
de los tokens de DesignTokens.swift / YalaTheme.swift. Referencias: referencias/, con su enlace a Mobbin."""
import json, pathlib, html, datetime
AQUI = pathlib.Path(__file__).parent; RAIZ = AQUI.parent; P = RAIZ / 'project'
IC = json.loads((AQUI / 'iconos.json').read_text())
BLOBS = json.loads((AQUI / 'blobs.json').read_text()) if (AQUI / 'blobs.json').exists() else {}
AN, AL, ALT = 482, 1206, 874   # ancho del artboard, alto, alto del iPhone 17 Pro (402 × 874)

def ic(k, pt, color='currentColor', extra=''):
    """Un SF Symbol a `pt` puntos (vectorizado del sistema a 100 pt)."""
    v = IC[k]; e = pt / 100
    return (f'<svg aria-hidden="true" viewBox="0 0 {v["w"]:g} {v["h"]:g}" width="{v["w"]*e:.1f}" height="{v["h"]*e:.1f}" '
            f'style="display: block; flex: none; {extra}"><path fill="{color}" fill-rule="evenodd" d="{v["d"]}"></path></svg>')

FUENTE = '-apple-system, BlinkMacSystemFont, \'SF Pro Text\', \'Inter\', system-ui, sans-serif'
CSS = '''
body{margin:0}
a{color:#4B4EDB}a:hover{color:#3D36B3}
.oscuro{--bg:#060612;--card:#101019;--linea:rgba(255,255,255,.1);--tinta:#fff;--sec:#9F9FA6;--ter:#5D5D66;--acento:#6063F1;--acentoT:#818CF8;--ok:#00C2CB;--ctl:#25252F;--ctlB:rgba(255,255,255,.14);--detras:#16173F;--sombra:none;--bandeja:#1D1E33;--bandejaB:#34365C;--halo:rgba(96,99,241,.26)}
.negro{--bg:#000;--card:#1C1C1E;--linea:rgba(255,255,255,.08);--tinta:#fff;--sec:#98989F;--ter:#5A5A5F;--acento:#6063F1;--acentoT:#818CF8;--ok:#00C2CB;--ctl:#1F1F21;--ctlB:rgba(255,255,255,.14);--detras:#1B1B1D;--sombra:none;--bandeja:#232326;--bandejaB:#3C3C42;--halo:rgba(96,99,241,.24)}
.claro{--bg:#F4F4F6;--card:#fff;--linea:rgba(0,0,0,.08);--tinta:#000;--sec:#6C6C72;--ter:#A9A9AF;--acento:#6063F1;--acentoT:#5B5EE4;--ok:#0F7A80;--ctl:#fff;--ctlB:rgba(0,0,0,.06);--detras:#C9C9CF;--sombra:0 2px 6px rgba(0,0,0,.07);--bandeja:#fff;--bandejaB:#D9D9E3;--halo:rgba(96,99,241,.16)}
.oscuro,.negro,.claro{transition:background-color .25s}
@keyframes gira{to{transform:rotate(360deg)}}
.giro{animation:gira .9s steps(8) infinite}
@keyframes entraA{from{opacity:0;transform:translateY(6px)}}
.entra{animation:entraA .3s ease-out}
@keyframes marca{0%{transform:scale(.3)}60%{transform:scale(1.18)}}
.marca{animation:marca .32s ease-out}
.ficha{transition:none}
@keyframes caeA{0%{transform:none;opacity:1}5%{transform:translate(var(--x),var(--y)) scale(.22);opacity:1}5.6%{transform:translate(var(--x),calc(var(--y) + 14px)) scale(.16);opacity:0}7%{transform:scale(.6);opacity:0}11%{transform:scale(1.06);opacity:1}13%,100%{transform:none;opacity:1}}
@keyframes caeB{0%{transform:none;opacity:1}5%{transform:translate(var(--x),var(--y)) scale(.22);opacity:1}5.6%{transform:translate(var(--x),calc(var(--y) + 14px)) scale(.16);opacity:0}7%{transform:scale(.6);opacity:0}11%{transform:scale(1.06);opacity:1}13%,100%{transform:none;opacity:1}}
.v0{animation:caeA 8s cubic-bezier(.5,0,.6,1) infinite}.v1{animation:caeB 8s cubic-bezier(.5,0,.6,1) infinite}
.f0{--x:118px;--y:21px;animation-delay:.5s}.f1{--x:89px;--y:80px;animation-delay:1.05s}.f2{--x:33px;--y:115px;animation-delay:1.6s}.f3{--x:-33px;--y:115px;animation-delay:2.15s}.f4{--x:-89px;--y:80px;animation-delay:2.7s}.f5{--x:-118px;--y:21px;animation-delay:3.25s}
@media(prefers-reduced-motion:reduce){.v0,.v1,.entra,.marca{animation:none}.giro{animation-duration:2.4s}}
'''

def pagina(titulo, cuerpo, js, w=AN, h=AL, css=CSS, props='{}'):
    pr = json.loads(props); pr['$preview'] = {'width': w, 'height': h}
    return f'''<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>{titulo}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<style>{css}</style>
</helmet>
{cuerpo}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{json.dumps(pr, ensure_ascii=False)}'>
{js}
</script>
</body>
</html>
'''

def gota(estado, lado, **k):
    a = ' '.join(f'{n.replace("_","-")}="{v}"' for n, v in k.items())
    return f'<dc-import name="Gota" estado="{estado}" lado="{lado}" fondo-oscuro="{{{{fondoOscuro}}}}" {a} hint-size="{lado if str(lado).isdigit() else 96}px,{lado if str(lado).isdigit() else 96}px"></dc-import>'

# ---------- El marco: cabecera del artboard, iPhone, hoja y botones ----------
def nav(serie, yo):
    q = []
    for arch, txt in serie:
        on = arch == yo
        q.append(f'<a href="{arch}.dc.html" style="flex: 1; text-align: center; padding: 9px 0; border-radius: 10px; font-size: 14px; font-weight: 600; text-decoration: none; color: {"#FFFFFF" if on else "#3A3A44"}; background: {"#6063F1" if on else "transparent"}">{txt}</a>')
    return '<nav aria-label="Opciones" style="display: flex; gap: 4px; padding: 4px; border-radius: 14px; background: #E2E2E9">' + ''.join(q) + '</nav>'

# Decisión de Jürgen, 22-dic-2026: A1 y B1; A3 le gustó para otras secciones más adelante.
DECISION = {'A1': ('Elegida', '#0F7A4B'), 'B1': ('Elegida', '#0F7A4B'), 'A3': ('Guardada', '#6D28D9')}
def marco(serie, yo, titulo, porque, hoja, botones):
    d = DECISION.get(yo)
    pill = f'<span style="font-size: 13px; font-weight: 700; color: #FFFFFF; background: {d[1]}; padding: 4px 10px; border-radius: 999px; white-space: nowrap">{d[0]}</span>' if d else ''
    return f'''<div style="width: {AN}px; height: {AL}px; box-sizing: border-box; padding: 24px 30px; display: flex; flex-direction: column; gap: 14px; background: #EFEFF3; color: #17151F; font-family: {FUENTE}">
{nav(serie, yo)}
<div style="display: flex; flex-direction: column; gap: 6px; height: 82px">
<div style="display: flex; align-items: center; gap: 10px"><h1 style="margin: 0; font-size: 23px; line-height: 28px; font-weight: 700; letter-spacing: -0.3px">{titulo}</h1>{pill}</div>
<p style="margin: 0; font-size: 15px; line-height: 21px; color: #45454F">{porque}</p>
</div>
<div style="width: 422px; height: 894px; box-sizing: border-box; padding: 10px; border-radius: 64px; background: #17171B; flex: none">
<div class="{{{{tema}}}}" style="position: relative; width: 402px; height: {ALT}px; border-radius: 54px; overflow: hidden; background: var(--detras); color: var(--tinta)">
<div aria-hidden="true" style="position: absolute; left: 0; top: 0; width: 402px; height: 54px; color: var(--tinta)">
<span style="position: absolute; left: 56px; top: 22px; font-size: 17px; line-height: 22px; font-weight: 600">9:41</span>
<span style="position: absolute; left: 138px; top: 12px; width: 126px; height: 37px; border-radius: 19px; background: #000000"></span>
<span style="position: absolute; right: 34px; top: 24px; display: flex; align-items: center; gap: 5px">{ic('cell',14)}{ic('wifi',14)}{ic('battery',15)}</span>
</div>
<div style="position: absolute; left: 0; top: 62px; width: 402px; height: {ALT-62}px; border-radius: 40px 40px 0 0; background: var(--bg); overflow: hidden">
<button type="button" aria-label="Cerrar" style="position: absolute; left: 16px; top: 16px; width: 44px; height: 44px; border-radius: 22px; border: 0.5px solid var(--ctlB); background: var(--ctl); box-shadow: var(--sombra); color: var(--tinta); display: flex; align-items: center; justify-content: center; padding: 0">{ic('xmark',18)}</button>
{hoja}
</div>
<span aria-hidden="true" style="position: absolute; left: 131px; bottom: 8px; width: 140px; height: 5px; border-radius: 3px; background: var(--tinta)"></span>
</div>
</div>
{botones}
</div>'''

BT = 'height: 44px; border: 1px solid #CFCFD9; border-radius: 12px; background: #FFFFFF; color: #17151F; font: inherit; font-size: 14px; font-weight: 600; padding: 0 12px; cursor: pointer; flex: 1; white-space: nowrap'
def tema_btns():
    return '<div style="display: flex; gap: 8px">' + '<sc-for list="{{temas}}" as="t" hint-placeholder-count="3"><button type="button" onClick="{{t.pon}}" style="height: 44px; border: 1px solid {{t.borde}}; border-radius: 12px; background: {{t.fondo}}; color: {{t.tinta}}; font: inherit; font-size: 14px; font-weight: 600; padding: 0 8px; cursor: pointer; flex: 1; white-space: nowrap">{{t.nombre}}</button></sc-for></div>'

JS_TEMA = '''
temas() { return [['oscuro','Oscuro (de fábrica)'],['negro','Negro'],['claro','Claro']].map(([id, nombre]) => { const on = this.state.tema === id; return { nombre, fondo: on ? '#17151F' : '#FFFFFF', tinta: on ? '#FFFFFF' : '#17151F', borde: on ? '#17151F' : '#CFCFD9', pon: () => this.setState({ tema: id }) }; }); }
'''

# ---------- A · Bandeja vacía ----------
A = [('Main', 'Hoy'), ('A1', 'A1'), ('A2', 'A2'), ('A3', 'A3')]
VACIO = 'Aquí llega lo que apunté por ti: voz, fotos, correo, Apple Pay, Siri y pagos planificados.'

def chips():
    def c(i, t, on):
        fondo = 'background: var(--acento); color: #FFFFFF; border: 0.5px solid rgba(255,255,255,.3)' if on else 'background: var(--ctl); color: var(--tinta); border: 0.5px solid var(--ctlB); box-shadow: var(--sombra)'
        return f'<div style="height: 44px; box-sizing: border-box; padding: 0 15.5px; border-radius: 22px; display: flex; align-items: center; gap: 4px; font-size: 15px; font-weight: 500; white-space: nowrap; {fondo}">{ic(i,12.5)}<span>{t}</span></div>'
    return f'<div style="position: absolute; left: 16px; top: 122px; display: flex; gap: 8px">{c("tray_full","Pendientes",True)}{c("bell","Avisos",False)}{c("archivebox","Archivados",False)}</div>'

CAB = f'''<div style="position: absolute; left: 16px; top: 70px; height: 44px; display: flex; align-items: center; gap: 15px"><h2 style="margin: 0; font-size: 34px; line-height: 41px; font-weight: 700; letter-spacing: 0.1px; white-space: nowrap">Bandeja de Entrada</h2><span style="width: 22px; height: 22px; border-radius: 11px; background: var(--ctl); box-shadow: var(--sombra); color: var(--sec); display: flex; align-items: center; justify-content: center">{ic('questionmark',11)}</span></div>
{chips()}'''

TARJETA_IA = f'''<sc-if value="{{{{conTarjeta}}}}" hint-placeholder-val="{{{{false}}}}"><div style="align-self: stretch; margin: 0 16px; box-sizing: border-box; padding: 16px; border-radius: 24px; border: 1px solid var(--linea); background: var(--card); box-shadow: var(--sombra); display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; gap: 12px"><span style="width: 40px; height: 40px; border-radius: 12px; background: var(--acento); display: flex; align-items: center; justify-content: center; flex: none">{ic('sparkles_sb',20,'#FFFFFF')}</span><div style="display: flex; flex-direction: column; gap: 2px"><span style="font-size: 17px; line-height: 22px; font-weight: 600">Apunta desde tu IA</span><span style="font-size: 15px; line-height: 20px; color: var(--sec)">Dile a Claude «apunta 25 de almuerzo» y llega aquí.</span></div></div>
<div style="height: 50px; box-sizing: border-box; border-radius: 25px; border: 1px solid var(--ter); display: flex; align-items: center; justify-content: center; gap: 8px; font-size: 15px; font-weight: 500">{ic('link',14)}Conectar</div>
</div></sc-if>'''

def zona(inner, gap=16, extra=''):
    # Lo que queda bajo los chips: 178 pt desde el borde de la hoja, hasta el área segura de abajo.
    return f'<div style="position: absolute; left: 0; top: 178px; width: 402px; height: 600px; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: {gap}px; {extra}">{inner}</div>'

TARJ_BTN = f'<button type="button" onClick="{{{{cambiaTarjeta}}}}" style="{BT}">{{{{txtTarjeta}}}}</button>'
def js_bandeja(extra_state='', extra_vals='', metodos=''):
    return f'''class Component extends DCLogic {{
constructor(props) {{ super(props); this.state = {{ tema: 'oscuro', conTarjeta: false, vez: 0{extra_state} }}; }}
{JS_TEMA}{metodos}
renderVals() {{
const s = this.state;
return {{ tema: s.tema, fondoOscuro: s.tema !== 'claro', temas: this.temas(), conTarjeta: s.conTarjeta, vez: s.vez,
txtTarjeta: s.conTarjeta ? 'Quitar «Apunta desde tu IA»' : 'Con «Apunta desde tu IA»',
cambiaTarjeta: () => this.setState({{ conTarjeta: !s.conTarjeta }}), repite: () => this.setState({{ vez: s.vez + 1 }}){extra_vals} }};
}}
}}'''
REPITE = f'<button type="button" onClick="{{{{repite}}}}" style="{BT}">Repetir animación</button>'
def pie(*b): return f'<div style="display: flex; flex-direction: column; gap: 8px">{tema_btns()}<div style="display: flex; gap: 8px">{"".join(b)}</div></div>'

def globo(inner, cola_y=48, ancho='1'):
    return f'''<div style="position: relative; flex: {ancho}; min-width: 0; margin-left: 7px; box-sizing: border-box; padding: 12px; border-radius: 16px; border: 1px solid var(--linea); background: var(--card); box-shadow: var(--sombra)">
<svg aria-hidden="true" width="9" height="16" viewBox="0 0 9 16" style="position: absolute; left: -8px; top: {cola_y-9}px; display: block"><path d="M9 1Q6 6 1 8Q6 10 9 15Z" fill="var(--card)"></path><path d="M8 1Q5 6 1 8Q5 10 8 15" fill="none" stroke="var(--linea)" stroke-width="1"></path></svg>
{inner}</div>'''

HOY_A = zona(f'''<div style="align-self: stretch; padding: 0 16px; display: flex; align-items: flex-start; gap: 4px">
{gota('reposo', 96, ritmo='saludo', clave='{{vez}}')}
{globo('<p style="margin: 0; font-size: 15px; line-height: 20px"><strong style="font-weight: 600">Sin borradores pendientes</strong><br>Aquí llega lo que apunte por ti: voz, fotos, Apple Pay, Siri y pagos planificados.</p>')}
</div>
{TARJETA_IA}''')

FUENTES = [('mic', 'Voz', 'Dictas y yo lo apunto', '#6063F1'), ('camera', 'Fotos', 'Boletas y capturas', '#0E7490'),
           ('envelope', 'Correo', 'Los avisos de tu banco', '#C2410C'), ('apple', 'Apple Pay', 'Tus pagos con el iPhone', '#3A3A44'),
           ('waveform', 'Siri', 'Lo dices sin abrir Yala', '#6D28D9'), ('calendar', 'Pagos planificados', 'El día que vencen', '#D6006B')]

def ficha(i):
    pos = [(14, 112), (43, 53), (99, 18), (165, 18), (221, 53), (250, 112)][i]; k, n, _, col = FUENTES[i]
    borde = 'border: 1px solid rgba(255,255,255,.22);' if k == 'apple' else ''
    return f'<div class="{{{{vuela}}}} f{i}" style="position: absolute; left: {pos[0]}px; top: {pos[1]}px; width: 48px; height: 48px; box-sizing: border-box; border-radius: 14px; {borde} background: {col}; display: flex; align-items: center; justify-content: center">{ic(k, 21, "#FFFFFF")}</div>'

A1 = zona(f'''<div style="position: relative; width: 312px; height: 258px; flex: none; margin-top: -20px">
<div aria-hidden="true" style="position: absolute; left: 6px; top: 20px; width: 300px; height: 240px; border-radius: 50%; background: radial-gradient(closest-side, var(--halo), transparent)"></div>
<div style="position: absolute; left: 76px; top: 92px">{gota('reposo', 160, ritmo='recibe', clave='{{vez}}')}</div>
{''.join(ficha(i) for i in range(6))}
</div>
<div style="display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 0 40px; text-align: center"><h3 style="margin: 0; font-size: 20px; line-height: 25px; font-weight: 600">Sin borradores pendientes</h3><p style="margin: 0; font-size: 15px; line-height: 20px; color: var(--sec); text-wrap: balance">{VACIO}</p></div>
{TARJETA_IA}''', 16)

def fila_f(i, ult=False):
    k, n, d, col = FUENTES[i]
    borde = 'box-shadow: inset 0 0 0 1px rgba(255,255,255,.22);' if k == 'apple' else ''
    return f'''<div style="display: flex; align-items: center; gap: 12px; padding: 0 16px; height: 54px"><span style="width: 32px; height: 32px; border-radius: 9px; {borde} background: {col}; display: flex; align-items: center; justify-content: center; flex: none">{ic(k, 15, '#FFFFFF')}</span><div style="flex: 1; height: 54px; display: flex; flex-direction: column; justify-content: center; {'' if ult else 'border-bottom: 0.5px solid var(--linea)'}"><span style="font-size: 15px; line-height: 20px; font-weight: 500">{n}</span><span style="font-size: 12px; line-height: 16px; color: var(--sec)">{d}</span></div></div>'''
FILA_IA = f'''<div style="display: flex; align-items: center; gap: 12px; padding: 0 16px; height: 54px"><span style="width: 32px; height: 32px; border-radius: 9px; background: var(--acento); display: flex; align-items: center; justify-content: center; flex: none">{ic('sparkles_sb', 15, '#FFFFFF')}</span><div style="flex: 1; display: flex; flex-direction: column"><span style="font-size: 15px; line-height: 20px; font-weight: 500">Tu IA</span><span style="font-size: 12px; line-height: 16px; color: var(--sec)">Dile «apunta 25 de almuerzo»</span></div><span style="height: 32px; padding: 0 12px; border-radius: 16px; background: var(--acento); color: #FFFFFF; font-size: 13px; font-weight: 600; display: flex; align-items: center">Conectar</span></div>'''
A2 = zona(f'''<div style="align-self: stretch; margin: 0 16px; display: flex; flex-direction: column">
<div style="display: flex; align-items: flex-end; gap: 6px; padding: 0 12px 0 4px; height: 104px"><div style="position: relative; z-index: 2; margin-bottom: -10px">{gota('bienvenida', 108, ritmo='saludo', clave='{{vez}}', cara='feliz')}</div><div style="flex: 1; padding-bottom: 16px; display: flex; flex-direction: column; gap: 2px"><h3 style="margin: 0; font-size: 20px; line-height: 25px; font-weight: 600">Sin borradores pendientes</h3><p style="margin: 0; font-size: 15px; line-height: 20px; color: var(--sec)">Aquí llega lo que apunté por ti:</p></div></div>
<div style="border-radius: 24px; border: 1px solid var(--linea); background: var(--card); box-shadow: var(--sombra); padding: 5px 0">{''.join(fila_f(i) for i in range(6))}{FILA_IA}</div>
</div>''')

def ESCENA_A3(estado, ritmo):
    return f'''<div style="position: relative; width: 300px; height: 232px; flex: none; margin-top: -20px">
<div aria-hidden="true" style="position: absolute; left: 0; top: 30px; width: 300px; height: 200px; border-radius: 50%; background: radial-gradient(closest-side, var(--halo), transparent)"></div>
<svg aria-hidden="true" width="300" height="232" viewBox="0 0 300 232" style="position: absolute; left: 0; top: 0; display: block"><ellipse cx="150" cy="222" rx="118" ry="7" fill="rgba(0,0,0,.22)"></ellipse><path d="M62 142L238 142L262 184L38 184Z" fill="var(--bandejaB)"></path></svg>
<div style="position: absolute; left: 67px; top: 8px">{gota(estado, 166, ritmo=ritmo, sombra='{{no}}')}</div>
<svg aria-hidden="true" width="300" height="232" viewBox="0 0 300 232" style="position: absolute; left: 0; top: 0; display: block; pointer-events: none"><path d="M46 152Q38 152 38 162L38 202Q38 220 56 220L244 220Q262 220 262 202L262 162Q262 152 254 152L204 152Q194 152 191 161Q187 174 174 174L126 174Q113 174 109 161Q106 152 96 152Z" fill="var(--bandeja)" stroke="var(--bandejaB)" stroke-width="1.5"></path></svg>
</div>'''
A3 = zona(f'''<div style="position: relative; width: 300px; height: 232px; flex: none; margin-top: -20px">
<div aria-hidden="true" style="position: absolute; left: 0; top: 30px; width: 300px; height: 200px; border-radius: 50%; background: radial-gradient(closest-side, var(--halo), transparent)"></div>
<svg aria-hidden="true" width="300" height="232" viewBox="0 0 300 232" style="position: absolute; left: 0; top: 0; display: block"><ellipse cx="150" cy="222" rx="118" ry="7" fill="rgba(0,0,0,.22)"></ellipse><path d="M62 142L238 142L262 184L38 184Z" fill="var(--bandejaB)"></path></svg>
<button type="button" onClick="{{{{despierta}}}}" aria-label="Despertar a Yala IA" style="position: absolute; left: 67px; top: 8px; width: 166px; height: 166px; padding: 0; border: 0; background: none; cursor: pointer">{gota('{{estadoA3}}', 166, ritmo='{{ritmoA3}}', clave='{{claveA3}}', sombra='{{no}}')}</button>
<svg aria-hidden="true" width="300" height="232" viewBox="0 0 300 232" style="position: absolute; left: 0; top: 0; display: block; pointer-events: none"><path d="M46 152Q38 152 38 162L38 202Q38 220 56 220L244 220Q262 220 262 202L262 162Q262 152 254 152L204 152Q194 152 191 161Q187 174 174 174L126 174Q113 174 109 161Q106 152 96 152Z" fill="var(--bandeja)" stroke="var(--bandejaB)" stroke-width="1.5"></path></svg>
</div>
<div style="display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 0 40px; text-align: center"><h3 style="margin: 0; font-size: 20px; line-height: 25px; font-weight: 600">Sin borradores pendientes</h3><p style="margin: 0; font-size: 15px; line-height: 20px; color: var(--sec); text-wrap: balance">{VACIO}</p></div>
{TARJETA_IA}''', 16)

# ---------- B · Esperas ----------
B = [('B0', 'Hoy'), ('B1', 'B1'), ('B2', 'B2'), ('B3', 'B3')]
SPIN = '<svg aria-hidden="true" class="giro" width="20" height="20" viewBox="0 0 20 20" style="display: block; flex: none">' + ''.join(
    f'<rect x="9.1" y="1.4" width="1.8" height="5" rx=".9" fill="var(--sec)" opacity="{0.25+0.75*i/7:.2f}" transform="rotate({i*45} 10 10)"></rect>' for i in range(8)) + '</svg>'
HECHO = lambda cls='': f'<span class="{cls}" style="display: block; flex: none; width: 20px">{ic("check_fill", 17, "var(--ok)")}</span>'
VACIO_M = f'<span style="display: block; flex: none; width: 20px">{ic("circle", 17, "var(--sec)")}</span>'
def tres(h, c, v): return f'<sc-if value="{{{{p.hecho}}}}" hint-placeholder-val="{{{{false}}}}">{h}</sc-if><sc-if value="{{{{p.activo}}}}" hint-placeholder-val="{{{{false}}}}">{c}</sc-if><sc-if value="{{{{p.falta}}}}" hint-placeholder-val="{{{{true}}}}">{v}</sc-if>'
NOTA = f'<div style="display: flex; gap: 6px; color: var(--sec); font-size: 12px; line-height: 16px">{ic("sparkles",12)}<span>La IA lee el estado de cuenta y sugiere nombre y categoría para lo que falta.</span></div>'

HOY_B = f'''<div style="position: absolute; left: 16px; top: 84px; width: 370px; display: flex; flex-direction: column; gap: 16px">
<div style="display: flex; flex-direction: column; gap: 4px"><h2 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 600">Comparando 11 de nov. – 10 de dic.</h2><span style="font-size: 15px; line-height: 20px; color: var(--sec)">Visa Signature</span></div>
<div style="padding: 12px; border-radius: 16px; background: var(--card); box-shadow: var(--sombra); display: flex; flex-direction: column; gap: 12px"><sc-for list="{{{{pasosHoy}}}}" as="p" hint-placeholder-count="4"><div style="display: flex; align-items: center; gap: 12px; color: {{{{p.color}}}}; font-size: 17px; line-height: 22px">{tres(HECHO(), SPIN, VACIO_M)}<span>{{{{p.texto}}}}</span></div></sc-for></div>
{NOTA}</div>'''

B1 = f'''<div style="position: absolute; left: 16px; top: 74px; width: 370px; height: 690px; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 20px">
<div style="position: relative; width: 300px; height: 176px; flex: none"><div aria-hidden="true" style="position: absolute; left: 10px; top: -6px; width: 280px; height: 200px; border-radius: 50%; background: radial-gradient(closest-side, var(--halo), transparent)"></div><div style="position: absolute; left: 70px; top: 10px">{gota('{{estado}}', 160, directo='{{si}}', clave='{{vez}}')}</div></div>
<div style="display: flex; flex-direction: column; align-items: center; gap: 4px; text-align: center"><h2 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 600">Comparando 11 de nov. – 10 de dic.</h2><span style="font-size: 15px; line-height: 20px; color: var(--sec)">Visa Signature</span></div>
<div style="align-self: stretch; padding: 4px 16px; border-radius: 24px; border: 1px solid var(--linea); background: var(--card); box-shadow: var(--sombra)"><sc-for list="{{{{pasos}}}}" as="p" hint-placeholder-count="4"><div style="display: flex; align-items: flex-start; gap: 12px; padding: 13px 0; color: {{{{p.color}}}}; border-top: {{{{p.linea}}}}">
<span style="height: 22px; display: flex; align-items: center">{tres(HECHO('marca'), SPIN, VACIO_M)}</span><div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 17px; line-height: 22px; font-weight: {{{{p.peso}}}}">{{{{p.texto}}}}</span><sc-if value="{{{{p.detalle}}}}" hint-placeholder-val="{{{{false}}}}"><span class="entra" style="font-size: 13px; line-height: 18px; color: var(--sec)">{{{{p.detalle}}}}</span></sc-if></div></div></sc-for></div>
{NOTA}</div>'''

B2 = f'''<div style="position: absolute; left: 16px; top: 84px; width: 370px; display: flex; flex-direction: column; gap: 20px">
<div style="display: flex; flex-direction: column; gap: 4px"><h2 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 600">Comparando 11 de nov. – 10 de dic.</h2><span style="font-size: 15px; line-height: 20px; color: var(--sec)">Visa Signature</span></div>
<div style="position: relative; padding: 14px 16px 14px 14px; border-radius: 24px; border: 1px solid var(--linea); background: var(--card); box-shadow: var(--sombra)">
<div aria-hidden="true" style="position: absolute; left: 40px; top: 50px; width: 2px; height: 216px; border-radius: 1px; background: var(--linea)"></div>
<div aria-hidden="true" style="position: absolute; left: 40px; top: 50px; width: 2px; height: {{{{hilo}}}}px; border-radius: 1px; background: var(--ok); transition: height .45s ease-in-out"></div>
<div style="position: absolute; z-index: 2; left: 13px; top: {{{{topGota}}}}px; transition: top .45s cubic-bezier(.4,0,.2,1)">{gota('{{estadoB2}}', 56, ritmo='saludo', clave='{{claveB2}}', cara='{{caraB2}}', sombra='{{no}}')}</div>
<sc-for list="{{{{pasos}}}}" as="p" hint-placeholder-count="4"><div style="display: flex; align-items: center; gap: 14px; height: 72px; color: {{{{p.color}}}}"><span style="width: 54px; height: 24px; display: flex; align-items: center; justify-content: center; flex: none; position: relative; z-index: 1"><sc-if value="{{{{p.hecho}}}}" hint-placeholder-val="{{{{false}}}}"><span class="marca" style="display: block; border-radius: 12px; background: var(--card)">{ic('check_fill', 19, 'var(--ok)')}</span></sc-if><sc-if value="{{{{p.falta}}}}" hint-placeholder-val="{{{{true}}}}"><span style="display: block; width: 12px; height: 12px; border-radius: 6px; background: var(--ter); box-shadow: 0 0 0 4px var(--card)"></span></sc-if></span><div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px"><span style="font-size: {{{{p.cuerpo}}}}px; line-height: 21px; font-weight: {{{{p.peso}}}}">{{{{p.texto}}}}</span><sc-if value="{{{{p.detalle}}}}" hint-placeholder-val="{{{{false}}}}"><span class="entra" style="font-size: 13px; line-height: 18px; color: var(--sec)">{{{{p.detalle}}}}</span></sc-if></div></div></sc-for>
</div>
{NOTA}</div>'''

B3 = f'''<div style="position: absolute; left: 16px; top: 74px; width: 370px; height: 690px; display: flex; flex-direction: column; justify-content: center; gap: 20px">
<div style="display: flex; flex-direction: column; gap: 4px"><h2 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 600">Comparando 11 de nov. – 10 de dic.</h2><span style="font-size: 15px; line-height: 20px; color: var(--sec)">Visa Signature</span></div>
<div style="display: flex; align-items: flex-start; gap: 4px; min-height: 104px">{gota('{{estado}}', 96, directo='{{si}}', clave='{{vez}}')}{globo('<p style="margin: 0; min-height: 60px; font-size: 17px; line-height: 23px"><strong style="display: block; font-weight: 600">{{dice}}</strong><span>{{sigue}}</span></p>')}</div>
<div role="img" aria-label="Avance por pasos" style="display: flex; gap: 6px"><sc-for list="{{{{pasos}}}}" as="p" hint-placeholder-count="4"><span style="flex: 1; height: 6px; border-radius: 3px; background: var(--ctl); overflow: hidden"><span style="display: block; height: 6px; border-radius: 3px; width: {{{{p.lleno}}}}%; background: {{{{p.barra}}}}; transition: width .4s ease-out"></span></span></sc-for></div>
<div style="min-height: 104px; display: flex; flex-direction: column; gap: 10px"><sc-for list="{{{{listos}}}}" as="l" hint-placeholder-count="0"><div class="entra" style="display: flex; align-items: center; gap: 10px; font-size: 15px; line-height: 20px; color: var(--sec)">{HECHO()}<span>{{{{l.texto}}}}</span></div></sc-for></div>
{NOTA}</div>'''

JS_B = '''class Component extends DCLogic {
// Las fases de la demo. En la app casi todo el tiempo se va leyendo páginas; comparar es casi instantáneo.
constructor(props) { super(props); this.state = { tema: 'oscuro', fase: 0, pausa: false, vez: 0 }; this.dura = [2600, 2600, 2600, 1900, 2600, 2400, 3400]; }
componentDidMount() { this.programa(); }
componentWillUnmount() { clearTimeout(this.reloj); }
programa() { clearTimeout(this.reloj); if (this.state.pausa) return; this.reloj = setTimeout(() => { this.setState((s) => ({ fase: (s.fase + 1) % 7 })); this.programaLuego(); }, this.dura[this.state.fase]); }
programaLuego() { setTimeout(() => this.programa(), 0); }
va(d) { clearTimeout(this.reloj); this.setState((s) => ({ fase: Math.max(0, Math.min(6, s.fase + d)), pausa: true })); }
''' + JS_TEMA + '''
renderVals() {
const s = this.state, f = s.fase, paso = f < 3 ? 0 : f - 2, pag = Math.min(3, f + 1), leidos = [0, 9, 17, 24, 24, 24, 24][f], seg = !matchMedia('(prefers-reduced-motion: reduce)').matches;
const T = [f < 3 ? `Leyendo la página ${pag} de 3` : 'Leyendo el estado de cuenta', `Leí ${leidos} movimientos`, 'Comparando con tus registros del 11 de nov. al 10 de dic.', 'Buscando el mismo pago con otro nombre'];
const N = [paso === 0 ? T[0] : 'Leí las 3 páginas', paso < 1 ? 'Contar los movimientos' : 'Leí 24 movimientos', paso > 2 ? 'Comparé con tus registros' : 'Comparar con tus registros', paso > 3 ? 'Busqué otros nombres' : 'Buscar el mismo pago con otro nombre'];
if (paso === 2) N[2] = 'Comparando con tus registros'; if (paso === 3) N[3] = 'Buscando el mismo pago con otro nombre';
const D = [leidos ? `${leidos} movimientos hasta ahora` : 'Puede tardar unos segundos', null, 'Del 11 de nov. al 10 de dic.', 'Por ejemplo, «PYU*Rappi» y «Rappi»'];
const base = (i) => ({ hecho: i < paso, activo: i === paso, falta: i > paso, color: i <= paso ? 'var(--tinta)' : 'var(--sec)', peso: i === paso ? 600 : 400, cuerpo: i === paso ? 17 : 16, linea: i ? '0.5px solid var(--linea)' : '0', lleno: i < paso ? 100 : i === paso ? (i === 0 ? 30 * pag : 60) : 0, barra: i < paso ? 'var(--ok)' : 'var(--acento)' });
const E = ['pensando', 'propone', 'cuentaSinTomarPartido', 'ayuda', 'loHizo'], C = ['pensando', 'curioso', 'mira', 'curioso', 'feliz'];
const dice = [['Estoy leyendo la página ' + pag + ' de 3.', leidos ? `Ya van ${leidos} movimientos.` : 'Dame unos segundos.'], ['Leí 24 movimientos.', 'Ahora los comparo con los tuyos.'], ['Los comparo con tus registros', 'del 11 de nov. al 10 de dic.'], ['Busco el mismo pago con otro nombre,', 'como «PYU*Rappi» y «Rappi».'], ['¡Listo!', 'Ya te enseño qué falta.']][paso];
const y = Math.min(paso, 3);
return { tema: s.tema, fondoOscuro: s.tema !== 'claro', temas: this.temas(), vez: s.vez, si: true, no: false,
pasosHoy: T.map((texto, i) => ({ ...base(i), texto })), pasos: N.map((texto, i) => ({ ...base(i), texto, detalle: i === paso ? D[i] : null })),
estado: E[paso], estadoB2: 'reposo', caraB2: C[paso], claveB2: paso + '-' + s.vez, topGota: 18 + 72 * y, hilo: 72 * y,
dice: dice[0], sigue: dice[1], listos: ['Leí las 3 páginas', 'Leí 24 movimientos', 'Comparé con tus registros', 'Busqué otros nombres'].slice(0, paso).slice(-3).map((texto) => ({ texto })),
txtPausa: s.pausa ? 'Seguir' : 'Pausar', atras: () => this.va(-1), adelante: () => this.va(1),
pausa: () => { this.setState({ pausa: !s.pausa }); this.programaLuego(); }, repite: () => { this.setState({ fase: 0, pausa: false, vez: s.vez + 1 }); this.programaLuego(); } };
}
}'''
def b(ev, t): return f'<button type="button" onClick="{{{{{ev}}}}}" style="{BT}">{t}</button>'
PIE_B = pie(b('atras', '‹ Paso'), b('pausa', '{{txtPausa}}'), b('adelante', 'Paso ›'), b('repite', 'Repetir'))

# ---------- C · Dónde más, qué cara pone y referencias ----------
FILAS = [
 ('Conciliar con tu banco', 'Título y cuatro pasos con ruedita', 'Grande, arriba', 'Es la espera que señalaste. Leer cada página toma varios segundos.', 'Sí'),
 ('Empieza con tu último mes', 'Lista de páginas y registros con ruedita', 'Grande, arriba', 'Mismo lector y mismo tipo de espera, y es de lo primero que ve alguien nuevo.', 'Sí'),
 ('Restaurar desde iCloud', 'Círculo que gira, barra y cifras sin nombre', 'Grande, arriba', 'Puede tardar hasta 90 segundos y la persona teme perder sus datos.', 'Sí'),
 ('Cambiar la divisa de una cuenta', 'Porcentaje, barra y pasos', 'Grande, sobre el porcentaje', 'Ya tiene pasos y minutos; el número grande se queda.', 'Sí'),
 ('Activar la nube o volver a iCloud', 'Lista de pasos dentro de Ajustes', 'Chica, en el paso activo', 'Vive dentro de una lista de ajustes: arriba no cabe una Gota grande.', 'Sí'),
 ('Leer una foto o una boleta', 'La foto con un barrido y «Buscando el importe»', 'Chica, junto al texto', 'La foto es la protagonista. Vale también para la boleta por dividir y la foto en un grupo.', 'Sí'),
 ('Buscar el aviso del banco en la Bandeja', 'Ruedita y texto', 'Descansando en su bandeja', 'Espera contigo encima de tus registros y despierta cuando llega.', 'Sí'),
 ('Abrir una invitación a un grupo', 'Logo, ruedita y texto', 'Grande, con el sobre', 'Primer contacto con Yala. La cara «invita» ya existe.', 'Sí'),
 ('Cerrar sesión, borrar datos o la cuenta', 'Ruedita y texto', 'Sin mascota', 'Es un momento serio. Una Gota contenta ahí cae mal.', 'No'),
 ('Exportar y botones que cargan', 'Ruedita chica', 'Sin mascota', 'Duran un instante: la Gota aparecería y se iría como un parpadeo.', 'No'),
]
def tabla():
    th = lambda t, w: f'<th scope="col" style="width: {w}%; text-align: left; padding: 12px 14px; font-size: 14px; font-weight: 600; color: #45454F; border-bottom: 1px solid #D5D5DE">{t}</th>'
    r = ''
    for a, hoy, como, por, si in FILAS:
        col = {'Sí': ('#0F7A4B', '#DFF3E8'), 'Después': ('#8A4B00', '#FBEBD3'), 'No': ('#5A5A66', '#E8E8EE')}[si]
        td = lambda t, e='': f'<td style="padding: 13px 14px; font-size: 15px; line-height: 21px; vertical-align: top; border-bottom: 1px solid #E6E6EC; {e}">{t}</td>'
        r += f'<tr><th scope="row" style="text-align: left; padding: 13px 14px; font-size: 15px; line-height: 21px; font-weight: 600; vertical-align: top; border-bottom: 1px solid #E6E6EC">{a}</th>{td(hoy, "color: #45454F")}{td(como)}{td(por, "color: #45454F")}{td(f"""<span style="display: inline-block; padding: 3px 10px; border-radius: 999px; font-size: 14px; font-weight: 600; color: {col[0]}; background: {col[1]}">{si}</span>""")}</tr>'
    return f'<table class="t" style="width: 100%; border-collapse: separate; border-spacing: 0; background: #FFFFFF; border-radius: 16px; overflow: clip"><thead><tr>{th("Pantalla",20)}{th("Hoy",20)}{th("Mascota",17)}{th("Por qué",31)}{th("¿La pongo?",12)}</tr></thead><tbody>{r}</tbody></table>'
LUGARES = f'''<div style="width: 1120px; height: 900px; box-sizing: border-box; padding: 32px; display: flex; flex-direction: column; gap: 18px; background: #EFEFF3; color: #17151F; font-family: {FUENTE}">
<div style="display: flex; flex-direction: column; gap: 6px"><h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700">En qué otras esperas pondría a la mascota</h1><p style="margin: 0; font-size: 16px; line-height: 23px; color: #45454F; max-width: 900px">Regla propuesta: sale si la espera suele pasar de 2 segundos y la pantalla es solo de espera. Se apaga con «Vacíos, errores y carga», y con «Reducir movimiento» queda quieta.</p></div>
{tabla()}</div>'''
CSS_T = 'body{margin:0}a{color:#4B4EDB}a:hover{color:#3D36B3}.t tbody tr:last-child td,.t tbody tr:last-child th{border-bottom:0!important}'

CARAS = [('pensando', 'Leyendo la página', 'Pensando'), ('propone', 'Leí 24 movimientos', 'Trae el papel leído'), ('cuentaSinTomarPartido', 'Comparando', 'La balanza: lo del banco y lo tuyo'), ('ayuda', 'Otro nombre', 'Se pregunta si es el mismo'), ('loHizo', 'Listo', 'Salta con la chispa')]
def cara_js(): return 'class Component extends DCLogic {\nrenderVals() { return { fondoOscuro: true, si: true, no: false }; }\n}'
CARAS_H = f'''<div class="oscuro" style="width: 1120px; height: 350px; box-sizing: border-box; padding: 32px; display: flex; flex-direction: column; gap: 20px; background: var(--bg); color: var(--tinta); font-family: {FUENTE}">
<div style="display: flex; flex-direction: column; gap: 6px"><h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700">Qué hace en cada paso</h1><p style="margin: 0; font-size: 16px; line-height: 23px; color: var(--sec)">Son cinco gestos que la mascota ya tiene en la app: no hay que dibujar nada nuevo.</p></div>
<div style="display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 16px">{''.join(f'<div style="display: flex; flex-direction: column; align-items: center; gap: 4px; text-align: center">{gota(e,120)}<span style="font-size: 16px; line-height: 22px; font-weight: 600">{t}</span><span style="font-size: 14px; line-height: 19px; color: var(--sec)">{d}</span></div>' for e,t,d in CARAS)}</div></div>'''

M = 'https://mobbin.com/screens/'
REFS = [('brainly', 'Brainly', '7680e340-23ff-4307-8f94-1e06dc92b599', 'El personaje arriba y los pasos en tarjetas, con el activo destacado y un detalle debajo.', 'B1'),
        ('bitepal', 'BitePal', 'b9b346a7-8a54-4825-ab5f-f6d29ea5579d', 'El personaje hace la tarea: lee la hoja mientras la lista avanza.', 'B1 y sus gestos'),
        ('canva', 'Canva', '398b9a3c-7853-44bc-8a80-4de4b1f1c87d', 'El paso en curso crece y lleva su propia marca; los demás se apagan.', 'B2'),
        ('monarch', 'Monarch', '5fa31955-8e9c-4f6e-b7f1-4e4443b098fa', 'En finanzas: pocos pasos, dichos con calma y sin porcentajes inventados.', 'B3'),
        ('airalo', 'Airalo', '460d78fd-bc6f-4830-99e3-3266f96a544f', 'El vacío enseña con objetos lo que va a llegar ahí.', 'A1 y A2'),
        ('notion', 'Notion Mail', '69dd5df2-5dbf-48f5-919c-8252cb081d31', 'Un personaje que descansa junto al buzón: vacío es buena noticia.', 'A3')]
def ref(k, app, idd, que, en):
    src = BLOBS.get(k, f'../referencias/{k}.jpg')
    return f'<div style="display: flex; flex-direction: column; gap: 10px"><img src="{src}" alt="Pantalla de {app}" style="width: 100%; height: 352px; object-fit: cover; object-position: top; border-radius: 16px; border: 1px solid #D5D5DE; box-sizing: border-box"><span style="font-size: 16px; line-height: 22px; font-weight: 600">{app} <span style="font-weight: 400; color: #45454F">· en {en}</span></span><span style="font-size: 14px; line-height: 20px; color: #45454F">{que}</span><a href="{M}{idd}" style="font-size: 14px; line-height: 20px; font-weight: 600">Ver en Mobbin</a></div>'
REFS_H = f'''<div style="width: 1120px; height: 660px; box-sizing: border-box; padding: 32px; display: flex; flex-direction: column; gap: 20px; background: #EFEFF3; color: #17151F; font-family: {FUENTE}">
<h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700">Referencias y qué tomé de cada una</h1>
<div style="display: grid; grid-template-columns: repeat(6, minmax(0, 1fr)); gap: 16px">{''.join(ref(*r) for r in REFS)}</div></div>'''

# ---------- Escribir ----------
F = {}
no_si = ', si: true, no: false'
F['Main'] = pagina('Bandeja vacía, hoy', marco(A, 'Main', 'Hoy', 'La Gota a un lado con su globo, sola en medio de la pantalla. Dice «apunte», sin tilde, y no menciona el correo.', CAB + HOY_A, pie(REPITE, TARJ_BTN)), js_bandeja(extra_vals=no_si))
F['A1'] = pagina('Bandeja vacía, A1', marco(A, 'A1', 'A1 · Todo cae en la alcancía', 'La Gota es una alcancía: cada cosa que Yala apunta por ti cae por su ranura. Llena el espacio y explica la Bandeja sin leer.', CAB + A1, pie(REPITE, TARJ_BTN)), js_bandeja(extra_vals=no_si + ", vuela: 'v' + (s.vez % 2)"))
F['A2'] = pagina('Bandeja vacía, A2', marco(A, 'A2', 'A2 · Lo que llega aquí', 'La Gota se apoya en una lista con cada fuente. Es la más útil para alguien nuevo, y «Tu IA» pasa a ser una fila más.', CAB + A2, pie(REPITE)), js_bandeja(extra_vals=no_si))
A3JS = js_bandeja(", despierta: false", no_si + ", estadoA3: s.despierta ? 'bienvenida' : 'dormido', ritmoA3: s.despierta ? 'saludo' : 'estado', claveA3: (s.despierta ? 'd' : 'z') + s.vez, txtDespierta: s.despierta ? 'Dormir' : 'Despertar', despierta: () => this.setState({ despierta: !s.despierta })")
F['A3'] = pagina('Bandeja vacía, A3', marco(A, 'A3', 'A3 · Descansa en su bandeja', 'No hay nada que revisar, así que duerme. Vacío se siente como buena noticia. Si la tocas, despierta y salta.', CAB + A3, pie(b('despierta', '{{txtDespierta}}'), TARJ_BTN)), A3JS)
F['B0'] = pagina('Espera, hoy', marco(B, 'B0', 'Hoy', 'Una lista con ruedita arriba y media pantalla vacía. Mientras lee, dice «Leí 0 movimientos» antes de terminar.', HOY_B, PIE_B), JS_B)
F['B1'] = pagina('Espera, B1', marco(B, 'B1', 'B1 · Trabaja contigo', 'La Gota grande arriba cambia de gesto en cada paso: lee, trae el papel, compara con la balanza, duda y celebra.', B1, PIE_B), JS_B)
F['B2'] = pagina('Espera, B2', marco(B, 'B2', 'B2 · Baja paso a paso', 'La Gota reemplaza la ruedita: salta de un paso al siguiente y deja un ✓ atrás. Cabe en cualquier lista que ya exista.', B2, PIE_B), JS_B)
F['B3'] = pagina('Espera, B3', marco(B, 'B3', 'B3 · Te lo va contando', 'El globo que ya usa en la app: te dice en primera persona qué hace ahora. Lo terminado queda debajo.', B3, PIE_B), JS_B)
F['Lugares'] = pagina('En qué otras esperas', LUGARES, 'class Component extends DCLogic {\nrenderVals() { return {}; }\n}', 1120, 900, CSS_T)
F['Gestos'] = pagina('Qué hace en cada paso', CARAS_H, cara_js(), 1120, 350)
F['Referencias'] = pagina('Referencias', REFS_H, 'class Component extends DCLogic {\nrenderVals() { return {}; }\n}', 1120, 660, CSS_T)
G = (AQUI / 'gota.js').read_text()
G = G[:G.index('  renderVals()')] + "  renderVals() { return { lienzo: this.lienzo, l: +(this.props.lado ?? 96) }; }\n}"
F['Gota'] = pagina('La Gota', '<canvas ref="{{lienzo}}" aria-hidden="true" style="display: block; flex: none; width: {{l}}px; height: {{l}}px"></canvas>', G, 200, 200, 'body{margin:0}',
    json.dumps({'estado': {'editor': 'enum', 'options': ['reposo', 'bienvenida', 'pensando', 'propone', 'cuentaSinTomarPartido', 'ayuda', 'loHizo', 'sincronizando', 'invita', 'dormido'], 'default': 'reposo'}, 'lado': {'editor': 'int', 'default': 200}}))
import escenarios, asistentes
ESC = escenarios.hacer(globals()); F.update(ESC); F.update(asistentes.hacer(globals(), escenarios.PIEZAS))
P.mkdir(exist_ok=True)
for n, t in F.items(): (P / f'{n}.dc.html').write_text(t)

# El índice del lienzo: dos filas de cuatro y, debajo, lo demás. Una nota por opción para comentar.
X = lambda i: i * (AN + 80); idx = {'v': 3, 'createdOnFiles': {'v': 1, 'at': '2026-12-22T22:30:00Z'}, 'title': 'Bandeja vacía y mascota en las esperas', 'launch': {'view': 'canvas', 'page': 'asistentes'},
  'pages': [{'id': 'bandeja', 'name': 'A · Bandeja vacía'}, {'id': 'esperas', 'name': 'B · Esperas por pasos'}, {'id': 'otras', 'name': 'C · Las otras esperas'}, {'id': 'inicio', 'name': 'D · Bienvenida y Primeros pasos'}, {'id': 'asistentes', 'name': 'E · Asistentes con preguntas'}, {'id': 'mas', 'name': 'Lista y referencias'}], 'boards': {}, 'order': [], 'notes': {}, 'designSystems': []}
def pon(n, x, y, w, h, page, titulo, inter=False):
    e = {'x': x, 'y': y, 'w': w, 'h': h, 'page': page, 'title': titulo}
    if inter: e['is_interactive'] = True
    idx['boards'][f'{n}.dc.html'] = e; idx['order'].append(f'{n}.dc.html')
FILA = AN * 4 + 240
for page, serie, tit in (('bandeja', A, 'A · Bandeja vacía: hoy y tres opciones'), ('esperas', B, 'B · La mascota en las esperas por pasos')):
    idx['notes'][f't-{page}'] = {'x': 0, 'y': -240, 'text': tit, 'kind': 'title1', 'maxW': FILA, 'page': page}
    for i, (n, t) in enumerate(serie):
        nombre = {'Main': 'Hoy', 'B0': 'Hoy', 'A1': 'A1 · Todo cae en la alcancía (elegida)', 'A2': 'A2 · Lo que llega aquí', 'A3': 'A3 · Descansa en su bandeja (guardada para otras secciones)', 'B1': 'B1 · Trabaja contigo (elegida)', 'B2': 'B2 · Baja paso a paso', 'B3': 'B3 · Te lo va contando'}[n]
        pon(n, X(i), 0, AN, AL, page, nombre, True)
        idx['notes'][f'c-{n.lower()}'] = {'x': X(i), 'y': AL + 60, 'w': AN, 'text': f'Jürgen, comenta {"lo de hoy" if t == "Hoy" else t} aquí:\n', 'size': 'm', 'fill': 'purple' if n in ('A1', 'B1') else 'gray', 'page': page}
idx['notes']['t-otras'] = {'x': 0, 'y': -240, 'text': 'C · Las otras esperas: hoy y propuesta', 'kind': 'title1', 'maxW': 3952, 'page': 'otras'}
TIT = {'U1': 'Empieza con tu último mes (fija)', 'C1': 'Restaurar desde iCloud', 'C2': 'Cambiar la divisa de una cuenta', 'C3': 'Activar la nube o volver a iCloud', 'C4': 'Leer una foto o una boleta', 'C5': 'Buscar el aviso del banco', 'C6': 'Abrir una invitación a un grupo'}
TIT.update({'D1': 'Registro por voz', 'D2': 'Foto de práctica en Primeros pasos', 'D3': 'Entrar a tu cuenta', 'Revisado': 'Todo lo que revisé'})
idx['notes']['t-inicio'] = {'x': 0, 'y': -240, 'text': 'D · La mascota en la bienvenida y Primeros pasos', 'kind': 'title1', 'maxW': 3952, 'page': 'inicio'}
def fila_de(nombres, page, y):
    x = 0
    for n in nombres:
        w, h = json.loads(F[n].split("data-props='")[1].split("'>")[0])['$preview'].values()
        pon(n, x, y, w, h, page, TIT[n], n not in ('Revisado', 'Cambia', 'RefAsis'))
        idx['notes'][f'c-{n.lower()}'] = {'x': x, 'y': y + h + 60, 'w': 928, 'text': f'Jürgen, comenta «{TIT[n]}» aquí:\n', 'size': 'm', 'fill': 'gray', 'page': page}
        x += w + 80
fila_de(['U1', 'C1', 'C2', 'C3'], 'otras', 0); fila_de(['C4', 'C5', 'C6'], 'otras', escenarios.H + 340)
fila_de(['D1', 'D2', 'D3', 'Revisado'], 'inicio', 0)
TIT.update({'E1': 'Bienvenida', 'E2': 'Primeros pasos: tu primera cuenta', 'E3': 'Nuevo presupuesto y las demás creaciones', 'Cambia': 'Qué cambia y qué no', 'E4': 'Dentro del chat', 'RefAsis': 'Referencias de Mobbin'})
idx['notes']['t-asistentes'] = {'x': 0, 'y': -240, 'text': 'E · Asistentes con preguntas: hoy y dos opciones', 'kind': 'title1', 'maxW': 3952, 'page': 'asistentes'}
fila_de(['E1', 'E2', 'E3'], 'asistentes', 0); fila_de(['E4', 'Cambia', 'RefAsis'], 'asistentes', escenarios.H + 340)
pon('Lugares', 0, 0, 1120, 900, 'mas', 'En qué otras esperas'); pon('Gestos', 0, 1020, 1120, 350, 'mas', 'Qué hace en cada paso'); pon('Referencias', 1200, 0, 1120, 660, 'mas', 'Referencias de Mobbin'); pon('Gota', 1200, 780, 200, 200, 'mas', 'Pieza: la Gota')
idx['notes']['c-mas'] = {'x': 1480, 'y': 780, 'w': AN, 'text': 'Jürgen, comenta aquí qué pantallas sí y cuáles no:\n', 'size': 'm', 'fill': 'gray', 'page': 'mas'}
(P / 'canvas.json').write_text(json.dumps(idx, ensure_ascii=False, indent=1))

# La copia local: cada artboard en su marco, con el motor mínimo de fuente/runtime.js. Se abre sin conexión.
loc = {n: t.replace('../referencias/', 'referencias/') for n, t in F.items()}
for k, u in BLOBS.items():
    for n in loc: loc[n] = loc[n].replace(u, f'referencias/{k}.jpg')
esc = lambda s: json.dumps(s, ensure_ascii=False).replace('</', '<\\/')
if __name__ == '__main__':
    sec = ''
    for page, tit in (('bandeja', 'A · Bandeja vacía'), ('esperas', 'B · Esperas por pasos'), ('otras', 'C · Las otras esperas'), ('inicio', 'D · Bienvenida y Primeros pasos'), ('asistentes', 'E · Asistentes con preguntas'), ('mas', 'Lista y referencias')):
        fr = ''.join(f'<iframe title="{html.escape(e["title"])}" data-n="{k[:-8]}" width="{e["w"]}" height="{e["h"]}"></iframe>' for k, e in idx['boards'].items() if e['page'] == page and k != 'Gota.dc.html')
        sec += f'<h2>{tit}</h2><div class="fila">{fr}</div>'
    (RAIZ / 'index.html').write_text(f'''<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Bandeja vacía y mascota en las esperas</title>
<style>body{{margin:0;padding:24px;background:#fff;color:#17151F;font:16px/1.5 -apple-system,system-ui,sans-serif}}.fila{{display:flex;flex-wrap:wrap;gap:24px}}iframe{{border:0;border-radius:20px;flex:none;max-width:none}}</style></head>
<body><h1>Bandeja vacía y mascota en las esperas</h1><p>Copia local del lienzo de Design. La versión para comentar está en claude.ai.</p>{sec}
<script>const F={esc(loc)},R={esc((AQUI/"runtime.js").read_text())};const base=location.href.replace(/[^/]*$/,'');
const abre=(f,n)=>{{const d=f.contentDocument;d.open();d.write('<!doctype html><html lang="es"><head><base href="'+base+'"></head><body></body></html>');d.close();const w=f.contentWindow;w.__FUENTES=F;const s=d.createElement('script');s.textContent=R;d.head.appendChild(s);w.__abre(n);d.addEventListener('click',e=>{{const a=e.target.closest('a');if(!a)return;e.preventDefault();const h=a.getAttribute('href');if(h.endsWith('.dc.html'))abre(f,h.slice(0,-8));else open(h,'_blank','noopener')}})}};
document.querySelectorAll('iframe').forEach(f=>abre(f,f.dataset.n));</script></body></html>''')
    print(len(F), 'artboards', sum(len(t) for t in F.values()) // 1024, 'KB')
