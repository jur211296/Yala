/**
 * Lo que viaja entre la app y el servidor para la tarjeta de un gasto del correo del banco (2.4, YAL-560 y YAL-561): la
 * plantilla que manda la app, el estado que pinta la tarjeta y el push que la abre. Sin red ni base: todo puro.
 *
 * Los textos llegan traducidos de la app (la tarjeta no traduce y el servidor tampoco). Los nombres de campo del estado
 * son los de `TarjetaVivaEstado` (`Yala/App/Logic/LiveActivities24/LiveActivities24Atributos.swift`): si falta uno
 * obligatorio, iOS no puede leer el push y la tarjeta no sale. Contrato completo y ejemplos:
 * `docs/propuestas/live-activity-correo-banco/servidor.md`.
 */
import { APNS_LIVEACTIVITY_MAX_BYTES, liveActivityPayload, type ApnsPushRequest } from "../../push/apns";
import { bankMailSuggestion, formatNoticeAmount, noticeMerchant } from "../notify";
import type { DraftPayload } from "../store";

/** Una tarjeta que nadie toca vive 5 minutos (la de Apple Pay, igual: `LiveActivities24Logica.vidaSinUsar`). */
export const CORREO_TARJETA_VIDA_MS = 5 * 60 * 1000;
export const CORREO_TARJETA_ATRIBUTOS = "TarjetaBancoCorreoAtributos";
/** El mismo símbolo que la tarjeta de Apple Pay. */
export const CORREO_TARJETA_ICONO = "creditcard.fill";

const TEXTOS = [
  "cabecera",
  "titulo",
  "guardar",
  "guardarAccesible",
  "editar",
  "editarAccesible",
  "aprobarEnYala",
  "elegirEnYala",
  "resumenAccesible",
  "avisoTitulo",
  "avisoCuerpo",
] as const;

/** Los textos de la tarjeta en el idioma de la app. `resumenAccesible` y `avisoCuerpo` llevan `{monto}` y `{comercio}`. */
export type Plantilla = Record<(typeof TEXTOS)[number], string> & {
  mascota: boolean;
  /** Opcional: la moneda principal de la persona, para el monto corto de la isla (sin ella va con su código delante). */
  monedaPrincipal?: string;
};

/** Tope de cada texto. Con los once al tope el push no cabría en 4 KB, y entonces sale el aviso de siempre. */
export const PLANTILLA_TEXTO_MAX = 300;

/** Valida la plantilla: los once textos con algo escrito y `mascota`. `null` = inválida. Lo que sobre no se guarda. */
export function parsePlantilla(raw: unknown): Plantilla | null {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const r = raw as Record<string, unknown>;
  const out: Record<string, unknown> = {};
  for (const clave of TEXTOS) {
    const v = r[clave];
    if (typeof v !== "string") return null;
    const limpio = v.trim();
    if (limpio.length === 0 || limpio.length > PLANTILLA_TEXTO_MAX) return null;
    out[clave] = limpio;
  }
  if (typeof r.mascota !== "boolean") return null;
  out.mascota = r.mascota;
  if (typeof r.monedaPrincipal === "string" && /^[A-Za-z]{3}$/.test(r.monedaPrincipal)) {
    out.monedaPrincipal = r.monedaPrincipal.toUpperCase();
  }
  return out as Plantilla;
}

/**
 * Llena `{monto}` y `{comercio}` de una pasada: un comercio que contenga `{monto}` o `$&` sale tal cual. Sin comercio la
 * frase quedaría coja («Gasto de S/ 25 en ») y el servidor no sabe reescribirla en 16 idiomas: queda solo el monto.
 */
export function llenar(texto: string, monto: string, comercio: string): string {
  if (comercio.length === 0 && texto.includes("{comercio}")) return monto;
  return texto.replace(/\{(monto|comercio)\}/g, (_, hueco: string) => (hueco === "monto" ? monto : comercio));
}

/**
 * El monto corto de la isla, con la regla de `LiveActivities24Logica.montoCompacto`: sin decimales desde 1 000 y, si no es
 * la moneda principal (o no se sabe cuál es), con su código delante.
 */
export function montoCompacto(amount: number, currency: string | null, principal?: string): string {
  const valor = Math.round(Math.abs(amount) * 100) / 100;
  const decimales = valor >= 1000 ? 0 : 2;
  const numero = new Intl.NumberFormat("en-US", { minimumFractionDigits: decimales, maximumFractionDigits: decimales }).format(valor);
  const codigo = currency?.toUpperCase();
  return !codigo || codigo === principal?.toUpperCase() ? numero : `${codigo} ${numero}`;
}

export function enlaceCorreo(draftId: string): string {
  return `yala://inbox/mail/${draftId}`;
}

export function referenciaCorreo(draftId: string): string {
  return `mail:${draftId}`;
}

/** Un `TarjetaVivaEstado`, con los campos que la app exige. */
export interface EstadoTarjetaCorreo {
  cabecera: string;
  icono: string;
  tono: "accion" | "saber" | "hecho";
  titulo: string;
  cifra: string;
  detalle: string;
  pildoras: { texto: string; tono?: "saber" }[];
  botones: { titulo: string; accion: "guardarCorreo" | "abrir"; principal: boolean; enlace: string; etiquetaAccesible: string }[];
  compacto: string;
  terminado: boolean;
  enlace: string;
  resumenAccesible: string;
}

/**
 * Lo que enseña la tarjeta. La cuenta y la categoría, solo si la lectura se fía lo bastante (`bankMailSuggestion`); si
 * falta alguna, una sola píldora «Elige en Yala». Sin cuenta no se ofrece «Guardar»: solo «Aprobar en Yala».
 */
export function estadoTarjetaCorreo(draftId: string, payload: DraftPayload, p: Plantilla): EstadoTarjetaCorreo {
  const monto = formatNoticeAmount(payload.amount, payload.currency);
  const comercio = noticeMerchant(payload);
  const { cuenta, categoria } = bankMailSuggestion(payload);
  const enlace = enlaceCorreo(draftId);

  const pildoras: EstadoTarjetaCorreo["pildoras"] = [];
  if (cuenta) pildoras.push({ texto: cuenta });
  if (categoria) pildoras.push({ texto: categoria });
  if (!cuenta || !categoria) pildoras.push({ texto: p.elegirEnYala, tono: "saber" });

  // El orden es el de Apple Pay: «Editar» y después «Guardar». `enlace` de «Guardar» lleva la referencia, como allí.
  const botones: EstadoTarjetaCorreo["botones"] = cuenta
    ? [
        { titulo: p.editar, accion: "abrir", principal: false, enlace, etiquetaAccesible: p.editarAccesible },
        {
          titulo: p.guardar,
          accion: "guardarCorreo",
          principal: true,
          enlace: referenciaCorreo(draftId),
          etiquetaAccesible: p.guardarAccesible,
        },
      ]
    : [{ titulo: p.aprobarEnYala, accion: "abrir", principal: true, enlace, etiquetaAccesible: p.aprobarEnYala }];

  return {
    cabecera: p.cabecera,
    icono: CORREO_TARJETA_ICONO,
    tono: "accion",
    titulo: p.titulo,
    cifra: monto,
    detalle: comercio,
    pildoras,
    botones,
    compacto: montoCompacto(payload.amount, payload.currency, p.monedaPrincipal),
    terminado: false,
    enlace,
    resumenAccesible: llenar(p.resumenAccesible, monto, comercio),
  };
}

export interface TokenInicio {
  token: string;
  sandbox: boolean;
  plantilla: Plantilla;
}

/** El push que abre la tarjeta en un teléfono, o `null` si no cabe en los 4 KB de APNs. */
export function pushDeInicio(draftId: string, payload: DraftPayload, t: TokenInicio, now: number): ApnsPushRequest | null {
  const monto = formatNoticeAmount(payload.amount, payload.currency);
  const body = liveActivityPayload({
    event: "start",
    timestamp: now / 1000,
    contentState: estadoTarjetaCorreo(draftId, payload, t.plantilla),
    staleDate: (now + CORREO_TARJETA_VIDA_MS) / 1000,
    attributesType: CORREO_TARJETA_ATRIBUTOS,
    attributes: { referencia: referenciaCorreo(draftId), mascota: t.plantilla.mascota },
    inputPushToken: true,
    alert: {
      title: t.plantilla.avisoTitulo,
      body: llenar(t.plantilla.avisoCuerpo, monto, noticeMerchant(payload)),
      // Suena como el aviso al que reemplaza.
      sound: "default",
    },
  });
  if (new TextEncoder().encode(JSON.stringify(body)).length > APNS_LIVEACTIVITY_MAX_BYTES) return null;
  return {
    deviceToken: t.token,
    sandbox: t.sandbox,
    pushType: "liveactivity",
    priority: 10,
    payload: body,
    // Un teléfono que vuelve a tener red después de los 5 minutos ya no abre la tarjeta: para entonces va el aviso.
    expirationSeconds: CORREO_TARJETA_VIDA_MS / 1000,
  };
}
