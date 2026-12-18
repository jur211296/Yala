/**
 * El correo de invitación a un grupo, en los 16 idiomas de la app (YAL-40, opción B). Puro: recibe nombres y enlace,
 * devuelve asunto, texto y HTML.
 *
 * El idioma es el de quien invita: de quien recibe no se sabe nada, y preguntarlo diría si tiene cuenta.
 *
 * Los nombres los escribe una persona y viajan con la marca de Yala, así que pasan por `nombreSeguro`: sin saltos de línea,
 * cortos y sin nada que un cliente de correo convierta en enlace. El único enlace del correo es el de la invitación.
 */

export interface TextosDelCorreo {
  asunto: string;
  titulo: string;
  cuerpo: string;
  boton: string;
  ayuda: string;
  vence: string;
  pie: string;
  /** Cuando quien invita no tiene nombre en el grupo. */
  alguien: string;
}

const ES: TextosDelCorreo = {
  asunto: "{quien} te invita a «{grupo}» en Yala",
  titulo: "{quien} te invita a «{grupo}»",
  cuerpo: "En Yala llevan juntos las cuentas del grupo: quién pagó, cuánto le toca a cada uno y cómo quedar a mano.",
  boton: "Unirme al grupo",
  ayuda: "Abre el enlace en tu iPhone. Si aún no tienes Yala, descárgala y vuelve a tocar el enlace.",
  vence: "El enlace vence en 7 días.",
  pie: "Recibes este correo porque {quien} escribió tu dirección en Yala. Si no sabes quién es, ignóralo.",
  alguien: "Alguien",
};

const PT_BR: TextosDelCorreo = {
  asunto: "{quien} convidou você para “{grupo}” no Yala",
  titulo: "{quien} convidou você para “{grupo}”",
  cuerpo: "No Yala vocês cuidam juntos das contas do grupo: quem pagou, quanto cabe a cada um e como acertar.",
  boton: "Entrar no grupo",
  ayuda: "Abra o link no seu iPhone. Se ainda não tem o Yala, baixe o app e toque no link de novo.",
  vence: "O link vence em 7 dias.",
  pie: "Você recebeu este e-mail porque {quien} digitou seu endereço no Yala. Se não sabe quem é, ignore.",
  alguien: "Alguém",
};

const EN: TextosDelCorreo = {
  asunto: "{quien} invited you to “{grupo}” on Yala",
  titulo: "{quien} invited you to “{grupo}”",
  cuerpo: "On Yala you keep track of the group's expenses together: who paid, what each person owes and how to settle up.",
  boton: "Join the group",
  ayuda: "Open the link on your iPhone. If you don't have Yala yet, download it and tap the link again.",
  vence: "The link expires in 7 days.",
  pie: "You're getting this email because {quien} entered your address in Yala. If you don't know them, ignore it.",
  alguien: "Someone",
};

export const TEXTOS: Record<string, TextosDelCorreo> = {
  es: ES,
  "es-419": ES,
  "es-ES": {
    ...ES,
    cuerpo: "En Yala lleváis juntos las cuentas del grupo: quién pagó, cuánto le toca a cada uno y cómo quedar en paz.",
  },
  "es-AR": {
    ...ES,
    boton: "Sumarme al grupo",
    ayuda: "Abrí el enlace en tu iPhone. Si todavía no tenés Yala, descargala y volvé a tocar el enlace.",
    pie: "Recibís este correo porque {quien} escribió tu dirección en Yala. Si no sabés quién es, ignoralo.",
  },
  en: EN,
  "en-GB": EN,
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": {
    asunto: "{quien} convidou-te para «{grupo}» no Yala",
    titulo: "{quien} convidou-te para «{grupo}»",
    cuerpo: "No Yala tratam juntos das contas do grupo: quem pagou, quanto cabe a cada um e como acertar.",
    boton: "Entrar no grupo",
    ayuda: "Abre a ligação no teu iPhone. Se ainda não tens o Yala, descarrega a app e toca outra vez na ligação.",
    vence: "A ligação expira em 7 dias.",
    pie: "Recebes este e-mail porque {quien} escreveu o teu endereço no Yala. Se não sabes quem é, ignora-o.",
    alguien: "Alguém",
  },
  fr: {
    asunto: "{quien} t’invite à rejoindre « {grupo} » sur Yala",
    titulo: "{quien} t’invite à rejoindre « {grupo} »",
    cuerpo: "Sur Yala, vous suivez ensemble les comptes du groupe : qui a payé, la part de chacun et comment régler.",
    boton: "Rejoindre le groupe",
    ayuda: "Ouvre le lien sur ton iPhone. Si tu n’as pas encore Yala, télécharge l’app et touche de nouveau le lien.",
    vence: "Le lien expire dans 7 jours.",
    pie: "Tu reçois cet e-mail parce que {quien} a saisi ton adresse dans Yala. Si tu ne sais pas qui c’est, ignore-le.",
    alguien: "Quelqu’un",
  },
  de: {
    asunto: "{quien} lädt dich zu „{grupo}“ in Yala ein",
    titulo: "{quien} lädt dich zu „{grupo}“ ein",
    cuerpo: "In Yala behaltet ihr die Ausgaben der Gruppe gemeinsam im Blick: wer bezahlt hat, wie viel auf jeden entfällt und wie ihr abrechnet.",
    boton: "Der Gruppe beitreten",
    ayuda: "Öffne den Link auf deinem iPhone. Wenn du Yala noch nicht hast, lade die App und tippe noch einmal auf den Link.",
    vence: "Der Link läuft in 7 Tagen ab.",
    pie: "Du bekommst diese E-Mail, weil {quien} deine Adresse in Yala eingegeben hat. Wenn du nicht weißt, wer das ist, ignoriere sie.",
    alguien: "Jemand",
  },
  it: {
    asunto: "{quien} ti invita in «{grupo}» su Yala",
    titulo: "{quien} ti invita in «{grupo}»",
    cuerpo: "Su Yala tenete insieme i conti del gruppo: chi ha pagato, quanto spetta a ciascuno e come saldare.",
    boton: "Entra nel gruppo",
    ayuda: "Apri il link sul tuo iPhone. Se non hai ancora Yala, scaricala e tocca di nuovo il link.",
    vence: "Il link scade tra 7 giorni.",
    pie: "Ricevi questa e-mail perché {quien} ha scritto il tuo indirizzo in Yala. Se non sai chi è, ignorala.",
    alguien: "Qualcuno",
  },
  nl: {
    asunto: "{quien} nodigt je uit voor ‘{grupo}’ in Yala",
    titulo: "{quien} nodigt je uit voor ‘{grupo}’",
    cuerpo: "In Yala houden jullie samen de uitgaven van de groep bij: wie betaalde, wat ieders deel is en hoe je afrekent.",
    boton: "Lid worden van de groep",
    ayuda: "Open de link op je iPhone. Heb je Yala nog niet? Download de app en tik nog een keer op de link.",
    vence: "De link verloopt over 7 dagen.",
    pie: "Je krijgt deze e-mail omdat {quien} je adres in Yala heeft ingevuld. Weet je niet wie dit is, negeer hem dan.",
    alguien: "Iemand",
  },
  pl: {
    asunto: "{quien} zaprasza cię do „{grupo}” w Yala",
    titulo: "{quien} zaprasza cię do „{grupo}”",
    cuerpo: "W Yala razem pilnujecie rozliczeń grupy: kto zapłacił, ile przypada na każdego i jak się rozliczyć.",
    boton: "Dołącz do grupy",
    ayuda: "Otwórz link na iPhonie. Jeśli nie masz jeszcze Yala, pobierz aplikację i dotknij linku ponownie.",
    vence: "Link wygaśnie za 7 dni.",
    pie: "Dostajesz tę wiadomość, bo {quien} wpisał(a) twój adres w Yala. Jeśli nie wiesz, kto to, zignoruj ją.",
    alguien: "Ktoś",
  },
  ja: {
    asunto: "{quien}さんがYalaの「{grupo}」に招待しています",
    titulo: "{quien}さんが「{grupo}」に招待しています",
    cuerpo: "Yalaなら、誰が支払ったか、それぞれの負担額、精算の方法をグループみんなで確認できます。",
    boton: "グループに参加",
    ayuda: "iPhoneでリンクを開いてください。Yalaをお持ちでない場合は、ダウンロードしてからもう一度リンクをタップしてください。",
    vence: "リンクの有効期限は7日間です。",
    pie: "{quien}さんがYalaであなたのアドレスを入力したため、このメールをお送りしています。心当たりがない場合は無視してください。",
    alguien: "どなたか",
  },
  "zh-Hans": {
    asunto: "{quien} 邀请你加入 Yala 群组“{grupo}”",
    titulo: "{quien} 邀请你加入“{grupo}”",
    cuerpo: "在 Yala 里一起记录群组的账目：谁付了钱、每人该付多少、怎么结清。",
    boton: "加入群组",
    ayuda: "请在 iPhone 上打开链接。如果还没有 Yala，请先下载，再点一次链接。",
    vence: "链接 7 天后失效。",
    pie: "你收到这封邮件，是因为 {quien} 在 Yala 里填写了你的邮箱。如果你不认识对方，请忽略。",
    alguien: "有人",
  },
};

/** El idioma de la plantilla: el exacto, el de su familia (`es-MX` → `es`) o inglés. */
export function idiomaDePlantilla(raw: unknown): string {
  const pedido = typeof raw === "string" ? raw.trim().replace(/_/g, "-").toLowerCase() : "";
  const claves = Object.keys(TEXTOS);
  const exacto = claves.find((k) => k.toLowerCase() === pedido);
  if (exacto) return exacto;
  const familia = pedido.split("-")[0];
  if (familia === "zh") return "zh-Hans";
  return claves.find((k) => k === familia) ?? "en";
}

/** Un nombre escrito por una persona, listo para un correo: una línea, corto y sin nada que se vuelva enlace. */
export function nombreSeguro(raw: unknown, max: number): string {
  if (typeof raw !== "string") return "";
  const limpio = raw
    .replace(/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]+/gu, " ")
    .replace(/:\/\//g, " ")
    .replace(/@/g, " ")
    // «evil.com» → «evil. com»: los clientes de correo enlazan un dominio pelado.
    .replace(/\.(?=\S)/g, ". ")
    .replace(/\s+/g, " ")
    .trim();
  return [...limpio].slice(0, max).join("").trim();
}

function escapar(s: string): string {
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}

export interface DatosDelCorreo {
  idioma: unknown;
  quien: unknown;
  grupo: unknown;
  enlace: string;
}

export function componerCorreo(d: DatosDelCorreo): { asunto: string; texto: string; html: string; idioma: string } {
  const idioma = idiomaDePlantilla(d.idioma);
  const t = TEXTOS[idioma]!;
  const quien = nombreSeguro(d.quien, 40) || t.alguien;
  const grupo = nombreSeguro(d.grupo, 60) || "Yala";
  // Función y no string: un `$&` dentro de un nombre no puede reescribir la plantilla.
  const poner = (s: string) => s.replace(/\{quien\}|\{grupo\}/g, (m) => (m === "{quien}" ? quien : grupo));
  const [asunto, titulo, pie] = [poner(t.asunto), poner(t.titulo), poner(t.pie)];

  const texto = [titulo, "", t.cuerpo, "", `${t.boton}:`, d.enlace, "", t.ayuda, t.vence, "", "—", pie].join("\n");
  const html = componerHtml({ idioma, asunto, titulo, cuerpo: t.cuerpo, boton: t.boton, ayuda: t.ayuda, vence: t.vence, pie, grupo, enlace: d.enlace });
  return { asunto, texto, html, idioma };
}

/**
 * La identidad del correo (YAL-562). Los colores salen de la app y de la web: acento `#6063F1` (AccentColor de la app,
 * blanco encima da 4,61:1, AA), y la estrella cian y la raya rosa del logotipo en la franja de la tarjeta. El fondo
 * oscuro es el de la web (`#0F172A`).
 *
 * Lo que pide cada cliente, y por qué está así:
 * - Tablas y estilos en línea: Outlook de escritorio pinta con Word y no entiende `div` con `max-width` ni `border-radius`.
 * - El logo es PNG remoto de yala-app.pe con ancho y alto fijos: Gmail no muestra SVG y recorta los `data:`. El PNG
 *   publicado tiene margen (1200×400 con el logotipo centrado), así que se pinta centrado y el margen hace de aire.
 *   No es enlace: el único enlace del correo es el de la invitación.
 * - Con las imágenes bloqueadas queda el `alt` «Yala» con la letra y el color de la marca.
 * - Modo oscuro: Apple Mail y Outlook.com leen `prefers-color-scheme` (y `[data-ogsc]`) y cambian el logo por clase.
 *   Gmail no los lee y, si invierte, invierte colores pero no imágenes: el logo índigo se sigue leyendo sobre oscuro.
 * - El botón es una celda con fondo (funciona aunque se ignore el radio) y, para Outlook de escritorio, un `v:roundrect`.
 */
const MARCA = {
  acento: "#6063F1",
  cian: "#00F3FF",
  rosa: "#FF5CA8",
  logoClaro: "https://yala-app.pe/images/logo-light.png",
  logoOscuro: "https://yala-app.pe/images/logo.png",
} as const;

/** La primera letra (o emoji entero) del grupo, para su insignia. `Intl.Segmenter` no parte un emoji compuesto. */
function inicial(nombre: string): string {
  const seg = new Intl.Segmenter(undefined, { granularity: "grapheme" }).segment(nombre)[Symbol.iterator]().next();
  const primera = seg.done ? "" : seg.value.segment;
  return primera.toLocaleUpperCase() || "Y";
}

interface PiezasDelHtml {
  idioma: string;
  asunto: string;
  titulo: string;
  cuerpo: string;
  boton: string;
  ayuda: string;
  vence: string;
  pie: string;
  grupo: string;
  enlace: string;
}

function componerHtml(p: PiezasDelHtml): string {
  const e = escapar;
  const fuente = "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,'Hiragino Sans','PingFang SC','Noto Sans',Helvetica,Arial,sans-serif";
  const href = e(p.enlace);
  return `<!DOCTYPE html>
<html lang="${p.idioma}" xmlns="http://www.w3.org/1999/xhtml" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="X-UA-Compatible" content="IE=edge">
<meta name="x-apple-disable-message-reformatting">
<meta name="format-detection" content="telephone=no, date=no, address=no, email=no, url=no">
<meta name="color-scheme" content="light dark">
<meta name="supported-color-schemes" content="light dark">
<title>${e(p.asunto)}</title>
<!--[if mso]><noscript><xml><o:OfficeDocumentSettings><o:PixelsPerInch>96</o:PixelsPerInch></o:OfficeDocumentSettings></xml></noscript><![endif]-->
<style>
:root { color-scheme: light dark; supported-color-schemes: light dark; }
body { margin:0; padding:0; width:100% !important; -webkit-text-size-adjust:100%; -ms-text-size-adjust:100%; }
table { border-collapse:collapse; mso-table-lspace:0pt; mso-table-rspace:0pt; }
img { border:0; outline:none; text-decoration:none; -ms-interpolation-mode:bicubic; }
.y-titulo { word-break:break-word; overflow-wrap:anywhere; text-wrap:balance; }
@media (max-width:600px) {
  .y-marco { padding:24px 12px !important; }
  .y-cuerpo { padding:28px 22px 24px !important; }
  .y-titulo { font-size:22px !important; }
}
@media (prefers-color-scheme: dark) {
  .y-fondo { background-color:#0F172A !important; }
  .y-tarjeta { background-color:#1E293B !important; }
  .y-titulo { color:#F8FAFC !important; }
  .y-texto { color:#CBD5E1 !important; }
  .y-suave { color:#94A3B8 !important; }
  .y-insignia { background-color:#312E81 !important; color:#C7D2FE !important; }
  .y-logo-claro { display:none !important; }
  .y-logo-oscuro { display:block !important; max-height:none !important; overflow:visible !important; }
}
[data-ogsc] .y-fondo { background-color:#0F172A !important; }
[data-ogsc] .y-tarjeta { background-color:#1E293B !important; }
[data-ogsc] .y-titulo { color:#F8FAFC !important; }
[data-ogsc] .y-texto { color:#CBD5E1 !important; }
[data-ogsc] .y-suave { color:#94A3B8 !important; }
[data-ogsc] .y-logo-claro { display:none !important; }
[data-ogsc] .y-logo-oscuro { display:block !important; max-height:none !important; overflow:visible !important; }
</style>
</head>
<body class="y-fondo" style="margin:0;padding:0;background-color:#F2F2F7;">
<div style="display:none;font-size:1px;line-height:1px;max-height:0;max-width:0;opacity:0;overflow:hidden;mso-hide:all;">${e(p.cuerpo)}${"&#8199;&#65279;&#847; ".repeat(40)}</div>
<table role="presentation" class="y-fondo" width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#F2F2F7;">
<tr><td align="center" class="y-marco" style="padding:40px 16px;">
<!--[if mso]><table role="presentation" width="520" cellpadding="0" cellspacing="0" border="0"><tr><td><![endif]-->
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:520px;width:100%;">
<tr><td align="center" style="padding:0 0 12px;">
<div class="y-logo-claro"><img src="${MARCA.logoClaro}" width="240" height="80" alt="Yala" style="display:block;width:240px;height:80px;border:0;margin:0 auto;font-family:${fuente};font-size:30px;font-weight:800;line-height:80px;color:${MARCA.acento};text-align:center;"></div>
<!--[if !mso]><!--><div class="y-logo-oscuro" style="display:none;max-height:0;overflow:hidden;mso-hide:all;"><img src="${MARCA.logoOscuro}" width="240" height="80" alt="Yala" style="display:block;width:240px;height:80px;border:0;margin:0 auto;font-family:${fuente};font-size:30px;font-weight:800;line-height:80px;color:#FFFFFF;text-align:center;"></div><!--<![endif]-->
</td></tr>
<tr><td class="y-tarjeta" style="background-color:#FFFFFF;border-radius:24px;overflow:hidden;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
<tr><td height="6" bgcolor="${MARCA.acento}" style="height:6px;line-height:6px;font-size:0;background-color:${MARCA.acento};background-image:linear-gradient(90deg,${MARCA.cian} 0%,${MARCA.acento} 50%,${MARCA.rosa} 100%);border-radius:24px 24px 0 0;">&nbsp;</td></tr>
<tr><td class="y-cuerpo" align="center" style="padding:36px 32px 28px;font-family:${fuente};text-align:center;">
<table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:0 auto 20px;">
<tr><td class="y-insignia" width="56" height="56" align="center" valign="middle" style="width:56px;height:56px;border-radius:16px;background-color:#EEEFFE;color:${MARCA.acento};font-family:${fuente};font-size:24px;font-weight:700;line-height:56px;text-align:center;">${e(inicial(p.grupo))}</td></tr>
</table>
<h1 class="y-titulo" style="margin:0 0 12px;font-family:${fuente};font-size:24px;line-height:1.3;font-weight:700;color:#111111;">${e(p.titulo)}</h1>
<p class="y-texto" style="margin:0 0 28px;font-family:${fuente};font-size:16px;line-height:1.55;color:#45454D;">${e(p.cuerpo)}</p>
<table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:0 auto;">
<tr><td align="center" bgcolor="${MARCA.acento}" style="border-radius:999px;background-color:${MARCA.acento};">
<!--[if mso]><v:roundrect xmlns:v="urn:schemas-microsoft-com:vml" xmlns:w="urn:schemas-microsoft-com:office:word" href="${href}" style="height:52px;v-text-anchor:middle;width:280px;" arcsize="50%" stroke="f" fillcolor="${MARCA.acento}"><w:anchorlock/><center style="color:#FFFFFF;font-family:Segoe UI,Arial,sans-serif;font-size:16px;font-weight:bold;">${e(p.boton)}</center></v:roundrect><![endif]-->
<!--[if !mso]><!--><a href="${href}" target="_blank" style="display:inline-block;padding:16px 36px;font-family:${fuente};font-size:16px;font-weight:700;line-height:20px;color:#FFFFFF;text-decoration:none;border-radius:999px;background-color:${MARCA.acento};mso-hide:all;">${e(p.boton)}</a><!--<![endif]-->
</td></tr>
</table>
<p class="y-suave" style="margin:24px 0 4px;font-family:${fuente};font-size:14px;line-height:1.5;color:#5F5F68;">${e(p.ayuda)}</p>
<p class="y-suave" style="margin:0;font-family:${fuente};font-size:14px;line-height:1.5;color:#5F5F68;font-weight:600;">${e(p.vence)}</p>
</td></tr>
</table>
</td></tr>
<tr><td style="padding:20px 24px 0;font-family:${fuente};text-align:center;">
<p class="y-suave" style="margin:0;font-size:12px;line-height:1.6;color:#6B6B73;">${e(p.pie)}</p>
</td></tr>
</table>
<!--[if mso]></td></tr></table><![endif]-->
</td></tr>
</table>
</body>
</html>`;
}
