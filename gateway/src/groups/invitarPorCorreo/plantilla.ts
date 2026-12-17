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
  const e = escapar;
  const html = `<!DOCTYPE html>
<html lang="${idioma}">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>${e(asunto)}</title></head>
<body style="margin:0;background:#F4F4F6;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif;color:#111111;">
<div style="max-width:480px;margin:0 auto;padding:32px 16px;">
<p style="margin:0 0 16px;font-size:20px;font-weight:700;color:#5B5EE4;">Yala</p>
<div style="background:#FFFFFF;border-radius:20px;padding:28px 24px;">
<h1 style="margin:0 0 12px;font-size:22px;line-height:1.3;">${e(titulo)}</h1>
<p style="margin:0 0 24px;font-size:16px;line-height:1.5;color:#45454D;">${e(t.cuerpo)}</p>
<p style="margin:0 0 24px;"><a href="${e(d.enlace)}" style="display:inline-block;background:#5B5EE4;color:#FFFFFF;text-decoration:none;font-size:16px;font-weight:600;padding:14px 28px;border-radius:999px;">${e(t.boton)}</a></p>
<p style="margin:0 0 4px;font-size:14px;line-height:1.5;color:#5F5F68;">${e(t.ayuda)}</p>
<p style="margin:0;font-size:14px;line-height:1.5;color:#5F5F68;">${e(t.vence)}</p>
</div>
<p style="margin:16px 8px 0;font-size:12px;line-height:1.5;color:#6B6B73;">${e(pie)}</p>
</div>
</body>
</html>`;
  return { asunto, texto, html, idioma };
}
