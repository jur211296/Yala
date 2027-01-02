#!/usr/bin/env python3
"""Genera los textos de Ajustes que ya existen en la app: temas, la Gota, la línea de promedio, el idioma de voz, la foto y las ayudas.

Uso, desde `webapp/`: python3 scripts/textos_apariencia.py

Escribe `src/client/i18n/areas/apariencia.ts` con lo de `Yala/Resources/<idioma>.lproj`. Lo que la app no dice está en PROPIOS.
"""
import json
import re
from pathlib import Path

WEB = Path(__file__).resolve().parents[1]
RECURSOS = WEB.parent / "Yala" / "Resources"
IDIOMAS = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "pt", "pt-BR", "pt-PT", "fr", "de", "it", "nl", "pl", "ja", "zh-Hans"]
TABLAS = ["Localizable", "MascotaVacios", "PerfilPersonalizacion"]
LINEA = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', re.M)

# nombre en la web → clave de la app. Con %@, una función.
DE_LA_APP = {
    "temas": "settings.theme",
    "temasNota": "settings.themeDescription",
    "sistema": "settings.system",
    "claro": "settings.light",
    "oscuro": "settings.dark",
    "liquid": "settings.theme.liquidGlass",
    "indigo": "settings.theme.indigo",
    "rosa": "settings.theme.rosa",
    "teal": "settings.theme.teal",
    "minimalista": "settings.theme.minimalist",
    "traslucido": "settings.theme.translucent",
    "variaciones": "settings.showVariationsDescription",
    "decimales": "settings.decimalPlacesDescription",
    "formato": "l15.personalization.currencyFormatFooter",
    "periodo": "settings.defaultPeriodDescription",
    "primerDia": "settings.firstWeekdayDescription",
    "iconos": "l15.personalization.colorfulIconsFooter",
    "ayudas": "settings.widgetHints",
    "ayudasNota": "settings.widgetHintsDescription",
    "promedio": "settings.averageLine",
    "promedioNota": "l15.personalization.averageLineFooter",
    "sinPromedio": "settings.averageLine.off",
    "unPromedio": "settings.averageLine.total",
    "porTramos": "settings.averageLine.segmented",
    "promedioDe": "panel.trend.averageLabel",
    "voz": "settings.voiceLanguage",
    "vozNota": "l15.personalization.voiceLanguageFooter",
    "vozDeLaApp": "voiceLanguage.appLanguage",
    "dondeAparece": "mascotavacios.ajustes.dondeAparece",
    "gotaVacios": "mascotavacios.ajustes.vacios",
    "gotaPresupuestos": "mascotavacios.ajustes.presupuestos",
    "gotaGrupos": "mascotavacios.ajustes.grupos",
    "gotaPie": "mascotavacios.ajustes.pie",
    "nombreDeSerie": "profile.defaultName",
    "caracteres": "profile.characters",
    "foto": "perfil.kind.photo",
    "elegirFoto": "perfil.photo.choose",
    "cambiarFoto": "perfil.photo.change",
    "quitarFoto": "perfil.photo.remove",
    "fotoNota": "perfil.photo.detail",
    "mascota": "mascotavacios.ajustes.mascota",
    "registrosFavoritos": "settings.lote23chico.favoriteRecords",
    "exportarRegistros": "l20d.settings.exportRecords",
    "recomendar": "l15.recommend.row",
    "recomendarTexto": "l15.recommend.message",
}
ES = lambda x, ar=None, es=None: {"es": x, "es-419": x, "es-AR": ar or x, "es-ES": es or x}
PROPIOS = {
    "comoEnTuIphone": {
        **ES("Como en tu iPhone"), "en": "Same as your iPhone", "en-GB": "Same as your iPhone", "pt": "Como no seu iPhone", "pt-BR": "Como no seu iPhone",
        "pt-PT": "Como no teu iPhone", "fr": "Comme sur ton iPhone", "de": "Wie auf deinem iPhone", "it": "Come sul tuo iPhone", "nl": "Zoals op je iPhone",
        "pl": "Jak na iPhonie", "ja": "iPhone と同じ", "zh-Hans": "与 iPhone 一致",
    },
    "temaAqui": {
        **ES("El tema que elijas vale en este navegador y no cambia el de tu iPhone.", "El tema que elijas vale en este navegador y no cambia el de tu iPhone."),
        "en": "The theme you choose applies to this browser and doesn't change your iPhone's.",
        "en-GB": "The theme you choose applies to this browser and doesn't change your iPhone's.",
        "pt": "O tema que você escolher vale neste navegador e não muda o do seu iPhone.",
        "pt-BR": "O tema que você escolher vale neste navegador e não muda o do seu iPhone.",
        "pt-PT": "O tema que escolheres vale neste navegador e não muda o do teu iPhone.",
        "fr": "Le thème choisi vaut pour ce navigateur et ne change pas celui de ton iPhone.",
        "de": "Das gewählte Design gilt für diesen Browser und ändert das auf deinem iPhone nicht.",
        "it": "Il tema che scegli vale in questo browser e non cambia quello del tuo iPhone.",
        "nl": "Het thema dat je kiest geldt in deze browser en verandert dat op je iPhone niet.",
        "pl": "Wybrany motyw działa w tej przeglądarce i nie zmienia motywu na iPhonie.",
        "ja": "選んだテーマはこのブラウザだけに適用され、iPhone のテーマは変わりません。",
        "zh-Hans": "所选主题仅用于此浏览器，不会更改 iPhone 上的主题。",
    },
    "fotoFallo": {
        **ES("No se pudo abrir esa foto. Prueba con otra en JPG o PNG.", "No se pudo abrir esa foto. Probá con otra en JPG o PNG."),
        "en": "Couldn't open that photo. Try another one in JPG or PNG.", "en-GB": "Couldn't open that photo. Try another one in JPG or PNG.",
        "pt": "Não foi possível abrir essa foto. Tente outra em JPG ou PNG.", "pt-BR": "Não foi possível abrir essa foto. Tente outra em JPG ou PNG.",
        "pt-PT": "Não foi possível abrir essa foto. Experimenta outra em JPG ou PNG.", "fr": "Impossible d’ouvrir cette photo. Essaies-en une autre en JPG ou PNG.",
        "de": "Dieses Foto ließ sich nicht öffnen. Versuch ein anderes in JPG oder PNG.", "it": "Impossibile aprire questa foto. Provane un’altra in JPG o PNG.",
        "nl": "Deze foto kon niet worden geopend. Probeer een andere in JPG of PNG.", "pl": "Nie udało się otworzyć tego zdjęcia. Wypróbuj inne w JPG lub PNG.",
        "ja": "この写真を開けませんでした。JPG か PNG の別の写真を試してください。", "zh-Hans": "无法打开这张照片。请换一张 JPG 或 PNG 格式的照片。",
    },
    "enlaceCopiado": {
        **ES("Enlace copiado"), "en": "Link copied", "en-GB": "Link copied", "pt": "Link copiado", "pt-BR": "Link copiado", "pt-PT": "Ligação copiada", "fr": "Lien copié",
        "de": "Link kopiert", "it": "Link copiato", "nl": "Link gekopieerd", "pl": "Skopiowano link", "ja": "リンクをコピーしました", "zh-Hans": "链接已复制",
    },
    "repartoIgual": {
        **ES("Se reparte a partes iguales. Para otro reparto, edita el gasto en el grupo.", "Se reparte en partes iguales. Para otro reparto, editá el gasto en el grupo."),
        "en": "It's split equally. For a different split, edit the expense in the group.", "en-GB": "It's split equally. For a different split, edit the expense in the group.",
        "pt": "A divisão é em partes iguais. Para outra divisão, edite o gasto no grupo.", "pt-BR": "A divisão é em partes iguais. Para outra divisão, edite o gasto no grupo.",
        "pt-PT": "A divisão é em partes iguais. Para outra divisão, edita a despesa no grupo.", "fr": "Le partage est à parts égales. Pour un autre partage, modifie la dépense dans le groupe.",
        "de": "Es wird gleichmäßig geteilt. Für eine andere Aufteilung bearbeite die Ausgabe in der Gruppe.", "it": "Si divide in parti uguali. Per un’altra divisione, modifica la spesa nel gruppo.",
        "nl": "Het wordt gelijk verdeeld. Voor een andere verdeling bewerk je de uitgave in de groep.", "pl": "Podział jest po równo. Aby podzielić inaczej, edytuj wydatek w grupie.",
        "ja": "均等に分けます。別の分け方にするには、グループでその支出を編集してください。", "zh-Hans": "按均等分摊。如需其他分摊方式，请在群组中编辑该支出。",
    },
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
    if "%@" in v:
        return "(x: string) => `" + v.replace("%@", "${x}") + "`"
    return json.dumps(v, ensure_ascii=False)


textos = {}
for i in IDIOMAS:
    app = leer(i)
    faltan = [k for k in DE_LA_APP.values() if k not in app]
    if faltan:
        raise SystemExit(f"{i}: faltan {faltan}")
    textos[i] = {n: valor(app[k]) for n, k in DE_LA_APP.items()} | {n: json.dumps(v[i], ensure_ascii=False) for n, v in PROPIOS.items()}

salida = [
    "/**",
    " * Los textos de Ajustes que comparten la web y la app (YAL-883): los temas, la Gota, la línea de promedio, el idioma de voz, la foto y",
    " * qué hace cada ajuste. Generado por `scripts/textos_apariencia.py` desde `Yala/Resources`: se cambia allí, no aquí.",
    " */",
    'import { deArea, type PorIdioma } from "./comun";',
    "",
    "const ES = {",
    *[f"  {n}: {v}," for n, v in textos["es"].items()],
    "};",
    "type Apariencia = typeof ES;",
    "",
    "export const TEXTOS: PorIdioma<Apariencia> = {",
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
salida += ["};", "export const tApariencia = deArea(TEXTOS);", ""]
(WEB / "src/client/i18n/areas/apariencia.ts").write_text("\n".join(salida), encoding="utf-8")
