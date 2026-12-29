/**
 * Textos de la navegación: el enlace para saltar la barra lateral con el teclado, un enlace a un registro que no aparece y
 * los del marco (rediseño del 28-dic-2026).
 * `registroNoEsta` sigue a `budgets.detail.notFound` de la app («Presupuesto no encontrado»), con su palabra para registro.
 * `tusCuentas` es `tipkit.settings.accounts.title`; `quePreguntas` acorta `chat.greeting`; `registrar` sale de
 * `primerosPasosPaso7.deck.step.firstExpense` y `saludDetalle.streak.cta`. `planes` es Planificación en la barra del celular,
 * donde el nombre entero no cabe.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  saltar: "Saltar al contenido",
  registroNoEsta: "Registro no encontrado",
  registrar: "Registrar",
  tusCuentas: "Tus cuentas",
  quePreguntas: "¿Qué quieres saber?",
  planes: "Planes",
};
type Navegacion = typeof ES;

const EN: Navegacion = { saltar: "Skip to content", registroNoEsta: "Record not found", registrar: "Log", tusCuentas: "Your accounts", quePreguntas: "What do you want to know?", planes: "Plans" };
const PT_BR: Navegacion = { saltar: "Pular para o conteúdo", registroNoEsta: "Registro não encontrado", registrar: "Registrar", tusCuentas: "Suas contas", quePreguntas: "O que você quer saber?", planes: "Planos" };

export const TEXTOS: PorIdioma<Navegacion> = {
  es: ES,
  "es-419": ES,
  "es-AR": { ...ES, quePreguntas: "¿Qué querés saber?" },
  "es-ES": ES,
  en: EN,
  "en-GB": EN,
  de: { saltar: "Zum Inhalt springen", registroNoEsta: "Eintrag nicht gefunden", registrar: "Erfassen", tusCuentas: "Deine Konten", quePreguntas: "Was möchtest du wissen?", planes: "Pläne" },
  fr: { saltar: "Aller au contenu", registroNoEsta: "Enregistrement introuvable", registrar: "Noter", tusCuentas: "Tes comptes", quePreguntas: "Que veux-tu savoir ?", planes: "Plans" },
  it: { saltar: "Vai al contenuto", registroNoEsta: "Registrazione non trovata", registrar: "Registra", tusCuentas: "I tuoi conti", quePreguntas: "Cosa vuoi sapere?", planes: "Piani" },
  ja: { saltar: "コンテンツへスキップ", registroNoEsta: "記録が見つかりません", registrar: "記録する", tusCuentas: "口座", quePreguntas: "何が知りたいですか？", planes: "計画" },
  nl: { saltar: "Naar de inhoud", registroNoEsta: "Boeking niet gevonden", registrar: "Boeken", tusCuentas: "Je rekeningen", quePreguntas: "Wat wil je weten?", planes: "Plannen" },
  pl: { saltar: "Przejdź do treści", registroNoEsta: "Nie znaleziono wpisu", registrar: "Dodaj wpis", tusCuentas: "Twoje konta", quePreguntas: "Co chcesz wiedzieć?", planes: "Plany" },
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": { saltar: "Saltar para o conteúdo", registroNoEsta: "Registo não encontrado", registrar: "Registar", tusCuentas: "As tuas contas", quePreguntas: "O que queres saber?", planes: "Planos" },
  "zh-Hans": { saltar: "跳到内容", registroNoEsta: "未找到记录", registrar: "记账", tusCuentas: "你的账户", quePreguntas: "你想了解什么？", planes: "计划" },
};

export const tNavegacion = deArea(TEXTOS);
