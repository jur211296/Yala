#!/usr/bin/env python3
"""Genera los textos de Notificaciones, «Tu IA», la guía del correo y «Qué sale en el resumen», que ya existen en la app (YAL-884).

Uso, desde `webapp/`: python3 scripts/textos_avisos_ia.py

Escribe `avisos.ts` e `integraciones.ts` en `src/client/i18n/areas/` con lo de `Yala/Resources/<idioma>.lproj`. Lo que la app no dice
está en PROPIOS.
"""
import json
import re
from pathlib import Path

WEB = Path(__file__).resolve().parents[1]
RECURSOS = WEB.parent / "Yala" / "Resources"
IDIOMAS = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "pt", "pt-BR", "pt-PT", "fr", "de", "it", "nl", "pl", "ja", "zh-Hans"]
TABLAS = ["Localizable", "Avisos24", "PresupuestosIAAvisos", "ConectaTuIA", "Integraciones24", "IntegracionesGuias24", "CorreosBancoGuia"]
LINEA = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', re.M)
A, I, P = "avisos24.ajustes.", "integraciones24.", "integracionesGuia.paso.correos."

# área → nombre en la web → clave de la app. Con %@, %1$@ o %d, una función.
AREAS = {
    "avisos": {
        "general": A + "general",
        "generalPie": A + "general.pie",
        "suenan": A + "suenan",
        "suenanPie": A + "suenan.pie",
        "gastosPorRevisar": A + "gastosPorRevisar",
        "gastosPorRevisarDetalle": A + "gastosPorRevisar.detalle",
        "pagos": A + "pagos",
        "pagosDetalle": A + "pagos.detalle",
        "tarjeta": A + "tarjeta",
        "grupos": A + "grupos",
        "gruposDetalle": A + "grupos.detalle",
        "deudas": A + "deudas",
        "deudasDetalle": A + "deudas.detalle",
        "deudasSinGrupos": A + "deudas.sinGrupos",
        "prestamos": A + "prestamos",
        "prestamosDetalle": A + "prestamos.detalle",
        "presupuesto": A + "presupuesto",
        "presupuestoDetalle": A + "presupuesto.detalle",
        "inteligentes": "presupuestosIA.ajustes.inteligentes",
        "inteligentesDetalle": "presupuestosIA.ajustes.inteligentes.detalle",
        "sinAnotar": A + "sinAnotar",
        "sinAnotarDetalle": A + "sinAnotar.detalle",
        "silencio": A + "silencio",
        "silencioRango": A + "silencio.rango",
        "silencioDetalle": A + "silencio.detalle",
        "silencioDesde": A + "silencio.desde",
        "silencioHasta": A + "silencio.hasta",
        "silencioPie": A + "silencio.pie",
        "enLaBandeja": A + "enLaBandeja",
        "enLaBandejaPie": A + "enLaBandeja.pie",
        "resumen": "settings.customizeAISummary",
        "resumenDonde": "settings.l14d.summaryWhere",
        "metricas": "insights.metricsSection",
        "resumenRapido": "insights.quickStats",
        "compromisos": "insights.commitments",
        "pagosPendientes": "insights.pendingPayments",
        "suscripciones": "insights.activeSubscriptions",
        "enRiesgo": "insights.budgetsAtRisk",
        "analisis": "insights.analysisSection",
        "necesidad": "insights.needDistribution",
        "observaciones": "insights.intelligentInsights",
        "deFabrica": "insights.restoreDefaults",
        "escritoCon": "insights.aiStale.writtenAt",
        "actualizar": "insights.aiStale.refresh",
    },
    "integraciones": {
        "tuIA": "conectaTuIA.title",
        "cuales": "conectaTuIA.row.subtitle",
        "descripcion": I + "desc.iaGrupo",
        "asistentes": I + "group.asistentes",
        "buscando": I + "ia.loading",
        "conectado": I + "chip.conectado",
        "sinConectar": I + "chip.sinConectar",
        "vuelve": I + "chip.vuelveAConectar",
        "desde": I + "ia.since",
        "perdio": I + "ia.lost",
        "conectar": "conectaTuIA.inbox.button",
        "otraVez": I + "ia.reconnect",
        "pasos": I + "stepsAgain",
        "desconectar": I + "ia.disconnectConfirm",
        "desconectarTitulo": I + "ia.disconnectTitle",
        "desconectarTexto": I + "ia.disconnectBody",
        "noSeDesconecto": I + "ia.disconnectFailed",
        "enTuComputadora": "conectaTuIA.connected.local",
        "tarda": "conectaTuIA.connected.footer",
        "puede": "conectaTuIA.can.header",
        "puedeLeer": "conectaTuIA.can.read",
        "puedeApuntar": "conectaTuIA.can.draft",
        "nunca": "conectaTuIA.can.never",
        "problemas": I + "problems",
        "problemasTexto": I + "problems.body",
        "guiaWeb": I + "problems.web",
        "guiaPdf": I + "problems.pdf",
        "candado": I + "lock",
        "queCorreo": P + "correo.titulo",
        "remitentes": P + "remitentes.titulo",
        "remitentesTexto": P + "remitentes.cuerpo",
        "direccion": P + "direccion.titulo",
        "direccionTexto": P + "direccion.cuerpo",
        "gmailReenvio": P + "gmail.reenvio.titulo",
        "gmailReenvioTexto": P + "gmail.reenvio.cuerpo",
        "gmailOjo": "integracionesGuia.gmail.forwardsEverything",
        "gmailCuenta": "correosGuia.gmail.account.label",
        "gmailEjemplo": "correosGuia.gmail.account.placeholder",
        "gmailConfirmar": P + "gmail.confirmar.titulo",
        "gmailConfirmarTexto": P + "gmail.confirmar.cuerpo",
        "gmailLlega": "correosGuia.gmail.confirm.working",
        "gmailFiltro": P + "gmail.filtro.titulo",
        "gmailFiltroTexto": P + "gmail.filtro.cuerpo",
        "outlookAbrir": P + "outlook.abrir.titulo",
        "outlookRegla": P + "outlook.regla.titulo",
        "outlookReglaTexto": P + "outlook.regla.cuerpo",
        "icloudAbrir": P + "icloud.abrir.titulo",
        "icloudRegla": P + "icloud.regla.titulo",
        "icloudReglaTexto": P + "icloud.regla.cuerpo",
        "espera": "correosGuia.wait.title",
        "esperaTexto": "correosGuia.wait.detail",
        "abrir": "bankEmail.openProvider",
        "buscarAhora": "bankEmail.checkCode",
        "buscandoGmail": "bankEmail.searching",
        "noLlego": "bankEmail.gmailGaveUp",
        "sinConexion": "bankEmail.gmailGaveUpOffline",
        "ningunCorreo": I + "correos.never",
    },
}


def todos(es, en, pt, pt_pt, fr, de, it, nl, pl, ja, zh, ar=None):
    return {"es": es, "es-419": es, "es-AR": ar or es, "es-ES": es, "en": en, "en-GB": en, "pt": pt, "pt-BR": pt, "pt-PT": pt_pt,
            "fr": fr, "de": de, "it": it, "nl": nl, "pl": pl, "ja": ja, "zh-Hans": zh}


PROPIOS = {
    "avisos": {},
    "integraciones": {
        # Los de la app dicen «en Safari»: aquí se abre en otra pestaña.
        "outlookAbrirTexto": todos(
            "Se abre en otra pestaña, en la sección de reglas. Si te lo pide, inicia sesión.",
            "It opens in another tab, in the rules section. If it asks, sign in.",
            "Abre em outra aba, na seção de regras. Se pedir, faça login.",
            "Abre noutro separador, na secção de regras. Se pedir, inicia sessão.",
            "Il s’ouvre dans un autre onglet, à la section des règles. S’il te le demande, connecte-toi.",
            "Es öffnet sich in einem anderen Tab, im Bereich für Regeln. Melde dich an, falls du dazu aufgefordert wirst.",
            "Si apre in un’altra scheda, nella sezione delle regole. Se te lo chiede, accedi.",
            "Het opent in een ander tabblad, bij de regels. Log in als daarom wordt gevraagd.",
            "Otworzy się w innej karcie, w sekcji reguł. Jeśli pojawi się prośba, zaloguj się.",
            "別のタブでルールの画面が開きます。求められたらサインインしてください。",
            "它会在另一个标签页中打开规则部分。如有提示，请登录。",
            "Se abre en otra pestaña, en la sección de reglas. Si te lo pide, iniciá sesión."),
        "icloudAbrirTexto": todos(
            "Se abre en otra pestaña. Si te lo pide, inicia sesión con tu cuenta de Apple. Haz clic en el engranaje y elige «Reglas».",
            "It opens in another tab. If it asks, sign in with your Apple Account. Click the gear and choose “Rules”.",
            "Abre em outra aba. Se pedir, faça login com sua Conta Apple. Clique na engrenagem e escolha “Regras”.",
            "Abre noutro separador. Se pedir, inicia sessão com a tua conta Apple. Clica na roda dentada e escolhe “Regras”.",
            "Il s’ouvre dans un autre onglet. S’il te le demande, connecte-toi avec ton compte Apple. Clique sur la roue dentée et choisis « Règles ».",
            "Es öffnet sich in einem anderen Tab. Melde dich mit deinem Apple Account an, falls du dazu aufgefordert wirst. Klicke auf das Zahnrad und wähle „Regeln“.",
            "Si apre in un’altra scheda. Se te lo chiede, accedi con il tuo Account Apple. Fai clic sull’ingranaggio e scegli “Regole”.",
            "Het opent in een ander tabblad. Log in met je Apple Account als daarom wordt gevraagd. Klik op het tandwiel en kies ‘Regels’.",
            "Otworzy się w innej karcie. Jeśli pojawi się prośba, zaloguj się na konto Apple. Kliknij koło zębate i wybierz „Reguły”.",
            "別のタブで開きます。求められたらApple Accountでサインインしてください。歯車をクリックし、「ルール」を選びます。",
            "它会在另一个标签页中打开。如有提示，请用 Apple 账户登录。点击齿轮图标，然后选择“规则”。",
            "Se abre en otra pestaña. Si te lo pide, iniciá sesión con tu cuenta de Apple. Hacé clic en el engranaje y elegí «Reglas»."),
        "noDisponible": todos(
            "Todavía no se puede ver aquí qué IA tienes conectadas. Míralo en Yala, en tu iPhone.",
            "You can't see your connected AIs here yet. Check them in Yala, on your iPhone.",
            "Ainda não dá para ver aqui quais IAs você conectou. Veja no Yala, no seu iPhone.",
            "Ainda não é possível ver aqui que IA tens ligadas. Vê no Yala, no teu iPhone.",
            "Tu ne peux pas encore voir ici les IA connectées. Regarde dans Yala, sur ton iPhone.",
            "Welche KIs du verbunden hast, siehst du hier noch nicht. Schau in Yala auf deinem iPhone nach.",
            "Qui non puoi ancora vedere quali IA hai collegato. Guardale in Yala, sul tuo iPhone.",
            "Je kunt hier nog niet zien welke AI’s je hebt gekoppeld. Bekijk ze in Yala op je iPhone.",
            "Tutaj nie zobaczysz jeszcze połączonych AI. Sprawdź je w Yala na iPhonie.",
            "接続中のAIは、ここではまだ確認できません。iPhoneのYalaで確認してください。",
            "目前还不能在这里查看已连接的 AI。请在 iPhone 上的 Yala 中查看。",
            "Todavía no se puede ver acá qué IA tenés conectadas. Miralo en Yala, en tu iPhone."),
        "guiaEnEspanol": todos(
            "La guía de la web está en español.", "The web guide is in Spanish.", "O guia da web está em espanhol.", "O guia da web está em espanhol.",
            "Le guide du site est en espagnol.", "Die Anleitung im Web ist auf Spanisch.", "La guida sul web è in spagnolo.", "De webgids is in het Spaans.",
            "Przewodnik w sieci jest po hiszpańsku.", "ウェブのガイドはスペイン語です。", "网页指南为西班牙语。"),
    },
}
CABECERA = {
    "avisos": "Los textos de Notificaciones y de «Qué sale en el resumen»: los mismos nombres y grupos que el iPhone (YAL-884).",
    "integraciones": "Los textos de «Tu IA» y de la guía del correo por proveedor, los de Integraciones en el iPhone (YAL-884).",
}


def leer(idioma: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for t in TABLAS:
        f = RECURSOS / f"{idioma}.lproj" / f"{t}.strings"
        if f.exists():
            out.update(dict(LINEA.findall(f.read_text(encoding="utf-8"))))
    return out


def valor(crudo: str) -> str:
    v = crudo.replace('\\"', '"').replace("\\n", "\n").replace("\\'", "'")
    if "%2$@" in v:
        return "(x: string, y: string) => `" + v.replace("%1$@", "${x}").replace("%2$@", "${y}") + "`"
    if "%@" in v or "%1$@" in v:
        return "(x: string) => `" + v.replace("%1$@", "${x}").replace("%@", "${x}") + "`"
    return json.dumps(v, ensure_ascii=False)


for area, claves in AREAS.items():
    textos = {}
    for i in IDIOMAS:
        app = leer(i)
        faltan = [k for k in claves.values() if k not in app]
        if faltan:
            raise SystemExit(f"{i}: faltan {faltan}")
        textos[i] = {n: valor(app[k]) for n, k in claves.items()} | {n: json.dumps(v[i], ensure_ascii=False) for n, v in PROPIOS[area].items()}
    salida = [
        "/**",
        f" * {CABECERA[area]}",
        " * Generado por `scripts/textos_avisos_ia.py` desde `Yala/Resources`: se cambia allí, no aquí.",
        " */",
        'import { deArea, type PorIdioma } from "./comun";',
        "",
        "const ES = {",
        *[f"  {n}: {v}," for n, v in textos["es"].items()],
        "};",
        "type Textos = typeof ES;",
        "",
        "export const TEXTOS: PorIdioma<Textos> = {",
        "  es: ES,",
    ]
    for i in IDIOMAS[1:]:
        iguales = i.startswith("es-")
        propios = {n: v for n, v in textos[i].items() if not iguales or v != textos["es"][n]}
        clave = i if re.fullmatch(r"\w+", i) else f'"{i}"'
        if iguales and not propios:
            salida.append(f"  {clave}: ES,")
            continue
        salida += [f"  {clave}: {{", *(["    ...ES,"] if iguales else []), *[f"    {n}: {v}," for n, v in propios.items()], "  },"]
    nombre = {"avisos": "tAvisos", "integraciones": "tIntegraciones"}[area]
    salida += ["};", f"export const {nombre} = deArea(TEXTOS);", ""]
    (WEB / f"src/client/i18n/areas/{area}.ts").write_text("\n".join(salida), encoding="utf-8")
