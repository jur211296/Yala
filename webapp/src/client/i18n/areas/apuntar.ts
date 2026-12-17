/**
 * Textos de «Nuevo registro» desde el lote 18 de la auditoría (días a un toque, divisa, sugerencias, selector de
 * categoría y «Enviar y registrar otro»). Los anteriores siguen en `t.app`. Las claves de la app van al lado de cada uno.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  /** `date.today`. */
  hoy: "Hoy",
  /** `date.yesterday`. */
  ayer: "Ayer",
  /** `l2d.date.dayBeforeYesterday`. */
  anteayer: "Anteayer",
  /** `account.currency`. */
  divisa: "Moneda",
  /** `transaction.descriptionSuggestions`. */
  sugerencias: "Descripciones que ya usaste",
  /** `records23.category.searchPrompt`. */
  buscarCategoria: "Busca una categoría",
  /** `records23.category.noResults`. */
  sinCategoria: (q: string) => `Ninguna categoría con «${q}»`,
  /** `transaction.createAnother`, con el envío delante. */
  enviarYOtro: "Enviar y registrar otro",
};
type Apuntar = typeof ES;

const EN: Apuntar = {
  hoy: "Today",
  ayer: "Yesterday",
  anteayer: "2 days ago",
  divisa: "Currency",
  sugerencias: "Descriptions you've used before",
  buscarCategoria: "Search a category",
  sinCategoria: (q) => `No category matches “${q}”`,
  enviarYOtro: "Send and add another",
};

const PT_BR: Apuntar = {
  hoy: "Hoje",
  ayer: "Ontem",
  anteayer: "Anteontem",
  divisa: "Moeda",
  sugerencias: "Descrições que você já usou",
  buscarCategoria: "Busque uma categoria",
  sinCategoria: (q) => `Nenhuma categoria com “${q}”`,
  enviarYOtro: "Enviar e registrar outro",
};

export const TEXTOS: PorIdioma<Apuntar> = {
  es: ES,
  "es-419": ES,
  "es-AR": { ...ES, buscarCategoria: "Buscá una categoría" },
  "es-ES": { ...ES, sugerencias: "Descripciones que ya has usado" },
  en: EN,
  "en-GB": { ...EN, sinCategoria: (q) => `No category matches ‘${q}’` },
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": {
    ...PT_BR,
    sugerencias: "Descrições que já usaste",
    buscarCategoria: "Pesquisa uma categoria",
    sinCategoria: (q) => `Nenhuma categoria com «${q}»`,
    enviarYOtro: "Enviar e registar outro",
  },
  fr: {
    hoy: "Aujourd'hui",
    ayer: "Hier",
    anteayer: "Avant-hier",
    divisa: "Devise",
    sugerencias: "Descriptions déjà utilisées",
    buscarCategoria: "Rechercher une catégorie",
    sinCategoria: (q) => `Aucune catégorie pour « ${q} »`,
    enviarYOtro: "Envoyer et en ajouter un autre",
  },
  de: {
    hoy: "Heute",
    ayer: "Gestern",
    anteayer: "Vorgestern",
    divisa: "Währung",
    sugerencias: "Beschreibungen, die du schon verwendet hast",
    buscarCategoria: "Kategorie suchen",
    sinCategoria: (q) => `Keine Kategorie mit „${q}“`,
    enviarYOtro: "Senden und weitere erfassen",
  },
  it: {
    hoy: "Oggi",
    ayer: "Ieri",
    anteayer: "L'altro ieri",
    divisa: "Valuta",
    sugerencias: "Descrizioni che hai già usato",
    buscarCategoria: "Cerca una categoria",
    sinCategoria: (q) => `Nessuna categoria con «${q}»`,
    enviarYOtro: "Invia e registra un altro",
  },
  nl: {
    hoy: "Vandaag",
    ayer: "Gisteren",
    anteayer: "Eergisteren",
    divisa: "Valuta",
    sugerencias: "Omschrijvingen die je al gebruikte",
    buscarCategoria: "Zoek een categorie",
    sinCategoria: (q) => `Geen categorie met ‘${q}’`,
    enviarYOtro: "Versturen en nog een toevoegen",
  },
  pl: {
    hoy: "Dzisiaj",
    ayer: "Wczoraj",
    anteayer: "Przedwczoraj",
    divisa: "Waluta",
    sugerencias: "Opisy, których już używałeś",
    buscarCategoria: "Szukaj kategorii",
    sinCategoria: (q) => `Brak kategorii „${q}”`,
    enviarYOtro: "Wyślij i dodaj kolejny",
  },
  ja: {
    hoy: "今日",
    ayer: "昨日",
    anteayer: "一昨日",
    divisa: "通貨",
    sugerencias: "以前に使った説明",
    buscarCategoria: "カテゴリを検索",
    sinCategoria: (q) => `「${q}」に一致するカテゴリはありません`,
    enviarYOtro: "送信してもう1件追加",
  },
  "zh-Hans": {
    hoy: "今天",
    ayer: "昨天",
    anteayer: "前天",
    divisa: "货币",
    sugerencias: "你用过的描述",
    buscarCategoria: "搜索类别",
    sinCategoria: (q) => `没有与“${q}”匹配的类别`,
    enviarYOtro: "发送并再添加一笔",
  },
};

export const tApuntar = deArea(TEXTOS);
