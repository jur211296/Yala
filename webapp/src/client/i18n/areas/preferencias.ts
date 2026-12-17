/**
 * Textos de «cómo tienes configurada tu app» (lote 11 de la auditoría del 16-dic-2026): el rótulo del Panel en «Solo
 * gastos» y la sección de solo lectura de Ajustes. Casi todos son los de la app (`Localizable.strings`); la clave va al
 * lado. La nota de solo lectura es nueva.
 */
import type { PorIdioma } from "./comun";
import { deArea } from "./comun";

const ES = {
  /** `panel.hero.expensesOfMonth`. */
  gastosDe: (mes: string) => `Gastos de ${mes}`,
  /** `stats.hero.captionExpensePeriod`. */
  gastosDelPeriodo: "Gastos del período",
  /** `settings.personalization`. */
  seccion: "Personalización",
  nota: "Es lo que elegiste en la app. Se cambia en el iPhone, en Ajustes › Personalización.",
  /** `settings.decimalPlaces` y sus tres valores. */
  decimales: "Decimales",
  sinDecimales: "Sin decimales",
  unDecimal: "1 decimal",
  dosDecimales: "2 decimales",
  /** `settings.currencyFormat`, `settings.currencySymbol`, `settings.currencyCode`. */
  formato: "Formato de moneda",
  simbolo: "Símbolo (S/, $)",
  codigo: "Código (PEN, USD)",
  /** `settings.showVariations`. */
  variaciones: "Comparar con el período anterior",
  /** `settings.defaultPeriod`. */
  periodo: "Período predeterminado",
  /** `settings.firstWeekday`, `settings.sunday`, `settings.monday`. */
  primerDia: "Primer día de la semana",
  domingo: "Domingo",
  lunes: "Lunes",
  /** `settings.expensesOnlyMode`. */
  soloGastos: "Solo gastos",
  /** `settings.colorfulIcons`. */
  iconos: "Iconos coloridos",
  /** `settings.secondaryCurrencies`. */
  divisasSecundarias: "Monedas secundarias",
  si: "Sí",
  no: "No",
  /** `common.none`. */
  ninguna: "Ninguna",
};

type Textos = typeof ES;

const EN: Textos = {
  gastosDe: (mes) => `${mes} expenses`,
  gastosDelPeriodo: "Expenses for the period",
  seccion: "Personalization",
  nota: "This is what you chose in the app. You change it on your iPhone, in Settings › Personalization.",
  decimales: "Decimal places",
  sinDecimales: "No decimals",
  unDecimal: "1 decimal place",
  dosDecimales: "2 decimals",
  formato: "Currency format",
  simbolo: "Symbol (S/, $)",
  codigo: "Code (PEN, USD)",
  variaciones: "Compare with previous period",
  periodo: "Default Period",
  primerDia: "First day of week",
  domingo: "Sunday",
  lunes: "Monday",
  soloGastos: "Expenses only",
  iconos: "Colorful Icons",
  divisasSecundarias: "Secondary Currencies",
  si: "Yes",
  no: "No",
  ninguna: "None",
};

const EN_GB: Textos = {
  ...EN,
  seccion: "Personalisation",
  nota: "This is what you chose in the app. You change it on your iPhone, in Settings › Personalisation.",
  iconos: "Colourful Icons",
};

const PT_BR: Textos = {
  gastosDe: (mes) => `Despesas de ${mes}`,
  gastosDelPeriodo: "Despesas do período",
  seccion: "Personalização",
  nota: "É o que você escolheu no app. Isso se muda no iPhone, em Ajustes › Personalização.",
  decimales: "Casas decimais",
  sinDecimales: "Sem decimais",
  unDecimal: "1 casa decimal",
  dosDecimales: "2 decimais",
  formato: "Formato de moeda",
  simbolo: "Símbolo (S/ ou $)",
  codigo: "Código (PEN ou USD)",
  variaciones: "Comparar com o período anterior",
  periodo: "Período padrão",
  primerDia: "Primeiro dia da semana",
  domingo: "Domingo",
  lunes: "Segunda-feira",
  soloGastos: "Apenas despesas",
  iconos: "Ícones coloridos",
  divisasSecundarias: "Moedas secundárias",
  si: "Sim",
  no: "Não",
  ninguna: "Nenhum",
};

const PT_PT: Textos = {
  ...PT_BR,
  nota: "É o que escolheste na app. Muda-se no iPhone, em Definições › Personalização.",
  periodo: "Período predefinido",
};

const FR: Textos = {
  gastosDe: (mes) => `Dépenses de ${mes}`,
  gastosDelPeriodo: "Dépenses de la période",
  seccion: "Personnalisation",
  nota: "C’est ce que tu as choisi dans l’app. Ça se change sur l’iPhone, dans Réglages › Personnalisation.",
  decimales: "Décimales",
  sinDecimales: "Sans décimales",
  unDecimal: "1 décimale",
  dosDecimales: "2 décimales",
  formato: "Format de devise",
  simbolo: "Symbole (S/, $)",
  codigo: "Code (PEN, USD)",
  variaciones: "Comparer avec la période précédente",
  periodo: "Période par défaut",
  primerDia: "Premier jour de la semaine",
  domingo: "Dimanche",
  lunes: "Lundi",
  soloGastos: "Dépenses uniquement",
  iconos: "Icônes colorées",
  divisasSecundarias: "Devises secondaires",
  si: "Oui",
  no: "Non",
  ninguna: "Aucun",
};

const DE: Textos = {
  gastosDe: (mes) => `Ausgaben ${mes}`,
  gastosDelPeriodo: "Ausgaben im Zeitraum",
  seccion: "Personalisierung",
  nota: "So hast du es in der App eingestellt. Ändern kannst du es auf dem iPhone unter Einstellungen › Personalisierung.",
  decimales: "Dezimalstellen",
  sinDecimales: "Keine Dezimalstellen",
  unDecimal: "1 Dezimalstelle",
  dosDecimales: "2 Dezimalstellen",
  formato: "Währungsformat",
  simbolo: "Symbol (S/, $)",
  codigo: "Code (PEN, USD)",
  variaciones: "Mit dem Vorzeitraum vergleichen",
  periodo: "Standardzeitraum",
  primerDia: "Erster Wochentag",
  domingo: "Sonntag",
  lunes: "Montag",
  soloGastos: "Nur Ausgaben",
  iconos: "Farbige Symbole",
  divisasSecundarias: "Sekundäre Währungen",
  si: "Ja",
  no: "Nein",
  ninguna: "Keine",
};

const IT: Textos = {
  gastosDe: (mes) => `Spese di ${mes}`,
  gastosDelPeriodo: "Spese del periodo",
  seccion: "Personalizzazione",
  nota: "È quello che hai scelto nell’app. Si cambia sull’iPhone, in Impostazioni › Personalizzazione.",
  decimales: "Decimali",
  sinDecimales: "Senza decimali",
  unDecimal: "1 decimale",
  dosDecimales: "2 decimali",
  formato: "Formato valuta",
  simbolo: "Simbolo (S/, $)",
  codigo: "Codice (PEN, USD)",
  variaciones: "Confronta con il periodo precedente",
  periodo: "Periodo predefinito",
  primerDia: "Primo giorno della settimana",
  domingo: "Domenica",
  lunes: "Lunedì",
  soloGastos: "Solo spese",
  iconos: "Icone colorate",
  divisasSecundarias: "Valute secondarie",
  si: "Sì",
  no: "No",
  ninguna: "Nessuno",
};

const NL: Textos = {
  gastosDe: (mes) => `Uitgaven ${mes}`,
  gastosDelPeriodo: "Uitgaven in de periode",
  seccion: "Personalisatie",
  nota: "Dit heb je in de app gekozen. Je wijzigt het op je iPhone, in Instellingen › Personalisatie.",
  decimales: "Aantal decimalen",
  sinDecimales: "Geen decimalen",
  unDecimal: "1 decimaal",
  dosDecimales: "2 decimalen",
  formato: "Valutaformaat",
  simbolo: "Symbool (S/, $)",
  codigo: "Code (PEN, USD)",
  variaciones: "Vergelijken met vorige periode",
  periodo: "Standaardperiode",
  primerDia: "Eerste dag van de week",
  domingo: "Zondag",
  lunes: "Maandag",
  soloGastos: "Alleen uitgaven",
  iconos: "Kleurrijke iconen",
  divisasSecundarias: "Secundaire valuta's",
  si: "Ja",
  no: "Nee",
  ninguna: "Geen",
};

const PL: Textos = {
  gastosDe: (mes) => `Wydatki: ${mes}`,
  gastosDelPeriodo: "Wydatki w okresie",
  seccion: "Personalizacja",
  nota: "Tak to ustawiłeś w aplikacji. Zmienisz to na iPhonie, w Ustawieniach › Personalizacja.",
  decimales: "Miejsca dziesiętne",
  sinDecimales: "Bez miejsc dziesiętnych",
  unDecimal: "1 miejsce",
  dosDecimales: "2 miejsca",
  formato: "Format waluty",
  simbolo: "Symbol (S/, $)",
  codigo: "Kod (PEN, USD)",
  variaciones: "Porównuj z poprzednim okresem",
  periodo: "Domyślny okres",
  primerDia: "Pierwszy dzień tygodnia",
  domingo: "Niedziela",
  lunes: "Poniedziałek",
  soloGastos: "Tylko wydatki",
  iconos: "Kolorowe ikony",
  divisasSecundarias: "Waluty dodatkowe",
  si: "Tak",
  no: "Nie",
  ninguna: "Brak",
};

const JA: Textos = {
  gastosDe: (mes) => `${mes}の支出`,
  gastosDelPeriodo: "期間の支出",
  seccion: "パーソナライズ",
  nota: "アプリで選んだ設定です。変更はiPhoneの「設定 › パーソナライズ」で行います。",
  decimales: "小数点以下の桁数",
  sinDecimales: "小数なし",
  unDecimal: "1桁",
  dosDecimales: "2桁",
  formato: "通貨の形式",
  simbolo: "シンボル(S/、$)",
  codigo: "コード(PEN、USD)",
  variaciones: "前の期間と比較",
  periodo: "既定の期間",
  primerDia: "週の開始日",
  domingo: "日曜日",
  lunes: "月曜日",
  soloGastos: "支出のみ",
  iconos: "カラフルアイコン",
  divisasSecundarias: "副通貨",
  si: "はい",
  no: "いいえ",
  ninguna: "なし",
};

const ZH: Textos = {
  gastosDe: (mes) => `${mes}支出`,
  gastosDelPeriodo: "期间支出",
  seccion: "个性化",
  nota: "这是你在 App 中的选择。请在 iPhone 的“设置 › 个性化”中更改。",
  decimales: "小数位数",
  sinDecimales: "无小数",
  unDecimal: "1 位小数",
  dosDecimales: "2 位小数",
  formato: "货币格式",
  simbolo: "符号 (S/、$)",
  codigo: "代码 (PEN、USD)",
  variaciones: "与上一时段对比",
  periodo: "默认时段",
  primerDia: "每周第一天",
  domingo: "星期日",
  lunes: "星期一",
  soloGastos: "仅支出",
  iconos: "彩色图标",
  divisasSecundarias: "次要货币",
  si: "是",
  no: "否",
  ninguna: "无",
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": ES,
  "es-AR": { ...ES, ninguna: "Ninguno" },
  "es-ES": { ...ES, ninguna: "Ninguno" },
  en: EN,
  "en-GB": EN_GB,
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": PT_PT,
  fr: FR,
  de: DE,
  it: IT,
  nl: NL,
  pl: PL,
  ja: JA,
  "zh-Hans": ZH,
};

export const tPreferencias = deArea(TEXTOS);
