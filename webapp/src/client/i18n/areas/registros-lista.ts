/**
 * Textos de la lista y el calendario de Registros (YAL-866): el menú de meses y lo que te deben en una venta de grupo. Son los de la
 * app, copiados de `Yala/Resources/*.lproj` (`records23.month.goToAnotherMonth`, `records.count`, `records.receivable` y
 * `records.collected`): si cambia uno allí, cámbialo aquí. Lo fija `test/paridad3-registros-lista/`.
 */
import { lang, localeNumeros } from "../../i18n";
import { deArea, type PorIdioma } from "./comun";

type Formas = { one?: string; few?: string; many?: string; other: string };
/** «182 registros», con la forma del plural del idioma de la página, como el `.stringsdict` de la app. */
const contar = (n: number, formas: Formas): string =>
  `${new Intl.NumberFormat(localeNumeros()).format(n)} ${formas[new Intl.PluralRules(lang()).select(n) as keyof Formas] ?? formas.other}`;

const ES = {
  otroMes: "Ir a otro mes",
  registros: (n: number) => contar(n, { one: "registro", other: "registros" }),
  porCobrar: "Por cobrar",
  cobrado: "Cobrado",
};
type Lista = typeof ES;

const DE: Lista = {
  otroMes: "Zu einem anderen Monat",
  registros: (n) => contar(n, { one: "Eintrag", other: "Einträge" }),
  porCobrar: "Ausstehend",
  cobrado: "Erhalten",
};
const EN: Lista = {
  otroMes: "Go to another month",
  registros: (n) => contar(n, { one: "record", other: "records" }),
  porCobrar: "Owed to you",
  cobrado: "Collected",
};
const FR: Lista = {
  otroMes: "Aller à un autre mois",
  registros: (n) => contar(n, { one: "enregistrement", other: "enregistrements" }),
  porCobrar: "À encaisser",
  cobrado: "Encaissé",
};
const IT: Lista = {
  otroMes: "Vai a un altro mese",
  registros: (n) => contar(n, { one: "registrazione", other: "registrazioni" }),
  porCobrar: "Da incassare",
  cobrado: "Incassato",
};
const NL: Lista = {
  otroMes: "Naar een andere maand",
  registros: (n) => contar(n, { one: "boeking", other: "boekingen" }),
  porCobrar: "Te ontvangen",
  cobrado: "Ontvangen",
};
const PL: Lista = {
  otroMes: "Przejdź do innego miesiąca",
  registros: (n) => contar(n, { one: "wpis", few: "wpisy", many: "wpisów", other: "wpisu" }),
  porCobrar: "Do odebrania",
  cobrado: "Odebrano",
};
const PTBR: Lista = {
  otroMes: "Ir para outro mês",
  registros: (n) => contar(n, { one: "registro", other: "registros" }),
  porCobrar: "A receber",
  cobrado: "Recebido",
};
const PTPT: Lista = {
  otroMes: "Ir para outro mês",
  registros: (n) => contar(n, { one: "registo", other: "registos" }),
  porCobrar: "A receber",
  cobrado: "Recebido",
};
const JA: Lista = {
  otroMes: "別の月へ移動",
  registros: (n) => `${new Intl.NumberFormat(localeNumeros()).format(n)}件の記録`,
  porCobrar: "未回収",
  cobrado: "回収済み",
};
const ZHHANS: Lista = {
  otroMes: "前往其他月份",
  registros: (n) => `${new Intl.NumberFormat(localeNumeros()).format(n)} 条记录`,
  porCobrar: "待收款",
  cobrado: "已收款",
};

export const TEXTOS: PorIdioma<Lista> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES,
  "es-ES": ES,
  en: EN,
  "en-GB": EN,
  pt: PTBR,
  "pt-BR": PTBR,
  "pt-PT": PTPT,
  fr: FR,
  de: DE,
  it: IT,
  nl: NL,
  pl: PL,
  ja: JA,
  "zh-Hans": ZHHANS,
};
export const tLista = deArea(TEXTOS);
