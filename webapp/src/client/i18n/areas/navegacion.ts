/**
 * Textos de la navegación: el enlace para saltar la barra lateral con el teclado y un enlace a un registro que no aparece.
 * `registroNoEsta` sigue a `budgets.detail.notFound` de la app («Presupuesto no encontrado»), con su palabra para registro.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  saltar: "Saltar al contenido",
  registroNoEsta: "Registro no encontrado",
};
type Navegacion = typeof ES;

const EN: Navegacion = { saltar: "Skip to content", registroNoEsta: "Record not found" };
const PT_BR: Navegacion = { saltar: "Pular para o conteúdo", registroNoEsta: "Registro não encontrado" };

export const TEXTOS: PorIdioma<Navegacion> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES,
  "es-ES": ES,
  en: EN,
  "en-GB": EN,
  de: { saltar: "Zum Inhalt springen", registroNoEsta: "Eintrag nicht gefunden" },
  fr: { saltar: "Aller au contenu", registroNoEsta: "Enregistrement introuvable" },
  it: { saltar: "Vai al contenuto", registroNoEsta: "Registrazione non trovata" },
  ja: { saltar: "コンテンツへスキップ", registroNoEsta: "記録が見つかりません" },
  nl: { saltar: "Naar de inhoud", registroNoEsta: "Boeking niet gevonden" },
  pl: { saltar: "Przejdź do treści", registroNoEsta: "Nie znaleziono wpisu" },
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": { saltar: "Saltar para o conteúdo", registroNoEsta: "Registo não encontrado" },
  "zh-Hans": { saltar: "跳到内容", registroNoEsta: "未找到记录" },
};

export const tNavegacion = deArea(TEXTOS);
