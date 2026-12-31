/**
 * La cifra grande que elige la persona (PANEL-14): su nombre según el período, qué suma cada una y dónde se cambia. Todos son los textos
 * de la app en sus 16 idiomas; la clave va encima de cada uno.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  /** `panel.hero.haveToday`. */
  saldo: "Tu saldo hoy",
  /** `cifraGrande.balanceAtClose`. */
  saldoAlCierre: "Tu saldo al cierre",
  /** `panel.saldo.moneyToday`. */
  dinero: "Tu dinero hoy",
  /** `heroEstadisticas.moneyAtClose`. */
  dineroAlCierre: "Tu dinero al cierre",
  /** `cifraGrande.left`. */
  queda: "Te queda",
  /** `cifraGrande.leftPast`. */
  quedo: "Te quedó",
  /** `cifraGrande.leftThisWeek`. */
  quedaSemana: "Te queda esta semana",
  /** `cifraGrande.leftThisMonth`. */
  quedaMes: "Te queda este mes",
  /** `cifraGrande.leftThisYear`. */
  quedaAnio: "Te queda este año",
  /** `cifraGrande.leftLastMonth`. */
  quedoMes: "Te quedó el mes pasado",
  /** `cifraGrande.leftLastYear`. */
  quedoAnio: "Te quedó el año pasado",
  /** `cifraGrande.balanceHint`. */
  saldoSuma: "Todas tus cuentas, con lo que debes en tarjetas",
  /** `cifraGrande.moneyHint`. */
  dineroSuma: "Lo mismo, sin tus tarjetas de crédito",
  /** `cifraGrande.leftHint`. */
  quedaSuma: "Ingresos menos gastos del período",
  /** `cifraGrande.menuTitle`. */
  menu: "Qué ver en grande",
  /** `cifraGrande.config.title`. */
  fila: "Cifra principal",
  /** `cifraGrande.config.hint`. */
  filaNota: "Es la que ves en grande en el Panel, Estadísticas y Registros.",
  /** `saludDetalle.budgets.over`. */
  tePasaste: "Te pasaste por",
  /** `panel.hero.seeDetail`. */
  verDetalle: "Ver detalle",
};
type Textos = typeof ES;

const ES_AR: Textos = {
  saldo: "Tu saldo hoy",
  saldoAlCierre: "Tu saldo al cierre",
  dinero: "Tu dinero hoy",
  dineroAlCierre: "Tu dinero al cierre",
  queda: "Te queda",
  quedo: "Te quedó",
  quedaSemana: "Te queda esta semana",
  quedaMes: "Te queda este mes",
  quedaAnio: "Te queda este año",
  quedoMes: "Te quedó el mes pasado",
  quedoAnio: "Te quedó el año pasado",
  saldoSuma: "Todas tus cuentas, con lo que debés en tarjetas",
  dineroSuma: "Lo mismo, sin tus tarjetas de crédito",
  quedaSuma: "Ingresos menos gastos del período",
  menu: "Qué ver en grande",
  fila: "Cifra principal",
  filaNota: "Es la que ves en grande en el Panel, Estadísticas y Registros.",
  tePasaste: "Te pasaste por",
  verDetalle: "Ver detalle",
};

const ES_ES: Textos = {
  saldo: "Tu saldo hoy",
  saldoAlCierre: "Tu saldo al cierre",
  dinero: "Tu dinero hoy",
  dineroAlCierre: "Tu dinero al cierre",
  queda: "Te queda",
  quedo: "Te quedó",
  quedaSemana: "Te queda esta semana",
  quedaMes: "Te queda este mes",
  quedaAnio: "Te queda este año",
  quedoMes: "Te quedó el mes pasado",
  quedoAnio: "Te quedó el año pasado",
  saldoSuma: "Todas tus cuentas, con lo que debes en tarjetas",
  dineroSuma: "Lo mismo, sin tus tarjetas de crédito",
  quedaSuma: "Ingresos menos gastos del período",
  menu: "Qué ver en grande",
  fila: "Cifra principal",
  filaNota: "Es la que ves en grande en el Panel, Estadísticas y Registros.",
  tePasaste: "Te has pasado por",
  verDetalle: "Ver detalle",
};

const EN: Textos = {
  saldo: "Your balance today",
  saldoAlCierre: "Your balance at close",
  dinero: "Your money today",
  dineroAlCierre: "Your money at close",
  queda: "Left over",
  quedo: "Was left over",
  quedaSemana: "Left over this week",
  quedaMes: "Left over this month",
  quedaAnio: "Left over this year",
  quedoMes: "Left over last month",
  quedoAnio: "Left over last year",
  saldoSuma: "All your accounts, minus what you owe on cards",
  dineroSuma: "The same, without your credit cards",
  quedaSuma: "Income minus expenses for the period",
  menu: "What to show big",
  fila: "Main figure",
  filaNota: "It's the one you see big in Panel, Statistics and Records.",
  tePasaste: "You went over by",
  verDetalle: "See details",
};

const EN_GB: Textos = {
  saldo: "Your balance today",
  saldoAlCierre: "Your balance at close",
  dinero: "Your money today",
  dineroAlCierre: "Your money at close",
  queda: "Left over",
  quedo: "Was left over",
  quedaSemana: "Left over this week",
  quedaMes: "Left over this month",
  quedaAnio: "Left over this year",
  quedoMes: "Left over last month",
  quedoAnio: "Left over last year",
  saldoSuma: "All your accounts, minus what you owe on cards",
  dineroSuma: "The same, without your credit cards",
  quedaSuma: "Income minus expenses for the period",
  menu: "What to show big",
  fila: "Main figure",
  filaNota: "It's the one you see big in Panel, Statistics and Records.",
  tePasaste: "You went over by",
  verDetalle: "See details",
};

const DE: Textos = {
  saldo: "Dein Saldo heute",
  saldoAlCierre: "Dein Saldo zum Abschluss",
  dinero: "Dein Geld heute",
  dineroAlCierre: "Dein Geld zum Abschluss",
  queda: "Übrig",
  quedo: "Übrig geblieben",
  quedaSemana: "Diese Woche übrig",
  quedaMes: "Diesen Monat übrig",
  quedaAnio: "Dieses Jahr übrig",
  quedoMes: "Letzten Monat übrig geblieben",
  quedoAnio: "Letztes Jahr übrig geblieben",
  saldoSuma: "Alle deine Konten, abzüglich deiner Kartenschulden",
  dineroSuma: "Dasselbe, ohne deine Kreditkarten",
  quedaSuma: "Einnahmen minus Ausgaben im Zeitraum",
  menu: "Was groß angezeigt wird",
  fila: "Hauptzahl",
  filaNota: "Diese Zahl siehst du groß im Panel, in Statistiken und Einträge.",
  tePasaste: "Überschritten um",
  verDetalle: "Details",
};

const FR: Textos = {
  saldo: "Ton solde aujourd'hui",
  saldoAlCierre: "Ton solde à la clôture",
  dinero: "Ton argent aujourd'hui",
  dineroAlCierre: "Ton argent à la clôture",
  queda: "Il te reste",
  quedo: "Il t'est resté",
  quedaSemana: "Il te reste cette semaine",
  quedaMes: "Il te reste ce mois-ci",
  quedaAnio: "Il te reste cette année",
  quedoMes: "Il t'est resté le mois dernier",
  quedoAnio: "Il t'est resté l'année dernière",
  saldoSuma: "Tous tes comptes, moins ce que tu dois sur tes cartes",
  dineroSuma: "Pareil, sans tes cartes de crédit",
  quedaSuma: "Revenus moins dépenses de la période",
  menu: "Quoi afficher en grand",
  fila: "Chiffre principal",
  filaNota: "C'est celui que tu vois en grand dans Panel, Statistiques et Enregistrements.",
  tePasaste: "Tu as dépassé de",
  verDetalle: "Détails",
};

const IT: Textos = {
  saldo: "Il tuo saldo oggi",
  saldoAlCierre: "Il tuo saldo alla chiusura",
  dinero: "I tuoi soldi oggi",
  dineroAlCierre: "I tuoi soldi alla chiusura",
  queda: "Ti resta",
  quedo: "Ti è rimasto",
  quedaSemana: "Ti resta questa settimana",
  quedaMes: "Ti resta questo mese",
  quedaAnio: "Ti resta quest'anno",
  quedoMes: "Ti è rimasto il mese scorso",
  quedoAnio: "Ti è rimasto l'anno scorso",
  saldoSuma: "Tutti i tuoi conti, meno quello che devi sulle carte",
  dineroSuma: "Lo stesso, senza le tue carte di credito",
  quedaSuma: "Entrate meno spese del periodo",
  menu: "Cosa vedere in grande",
  fila: "Cifra principale",
  filaNota: "È quella che vedi in grande in Panel, Statistiche e Registri.",
  tePasaste: "Hai superato di",
  verDetalle: "Dettagli",
};

const JA: Textos = {
  saldo: "今日の残高",
  saldoAlCierre: "期末の残高",
  dinero: "今日使えるお金",
  dineroAlCierre: "期末に使えたお金",
  queda: "残り",
  quedo: "残った額",
  quedaSemana: "今週の残り",
  quedaMes: "今月の残り",
  quedaAnio: "今年の残り",
  quedoMes: "先月残った額",
  quedoAnio: "去年残った額",
  saldoSuma: "すべての口座から、カードの未払い分を引いた額",
  dineroSuma: "同じ計算で、クレジットカードを除いた額",
  quedaSuma: "期間の収入から支出を引いた額",
  menu: "大きく表示する数字",
  fila: "メインの数字",
  filaNota: "パネル、統計、記録で大きく表示される数字です。",
  tePasaste: "超過",
  verDetalle: "詳細",
};

const NL: Textos = {
  saldo: "Je saldo vandaag",
  saldoAlCierre: "Je saldo bij afsluiting",
  dinero: "Je geld vandaag",
  dineroAlCierre: "Je geld bij afsluiting",
  queda: "Je houdt over",
  quedo: "Je hield over",
  quedaSemana: "Je houdt deze week over",
  quedaMes: "Je houdt deze maand over",
  quedaAnio: "Je houdt dit jaar over",
  quedoMes: "Je hield vorige maand over",
  quedoAnio: "Je hield vorig jaar over",
  saldoSuma: "Al je rekeningen, min wat je op kaarten schuldig bent",
  dineroSuma: "Hetzelfde, zonder je creditcards",
  quedaSuma: "Inkomsten min uitgaven van de periode",
  menu: "Wat je groot wilt zien",
  fila: "Hoofdbedrag",
  filaNota: "Dit bedrag zie je groot in Panel, Statistieken en Boekingen.",
  tePasaste: "Je zit erover met",
  verDetalle: "Details",
};

const PL: Textos = {
  saldo: "Twoje saldo dziś",
  saldoAlCierre: "Twoje saldo na koniec",
  dinero: "Twoje pieniądze dziś",
  dineroAlCierre: "Twoje pieniądze na koniec",
  queda: "Zostaje ci",
  quedo: "Zostało ci",
  quedaSemana: "Zostaje ci w tym tygodniu",
  quedaMes: "Zostaje ci w tym miesiącu",
  quedaAnio: "Zostaje ci w tym roku",
  quedoMes: "Zostało ci w zeszłym miesiącu",
  quedoAnio: "Zostało ci w zeszłym roku",
  saldoSuma: "Wszystkie twoje konta minus dług na kartach",
  dineroSuma: "To samo, bez twoich kart kredytowych",
  quedaSuma: "Dochody minus wydatki w okresie",
  menu: "Co pokazać na dużo",
  fila: "Główna kwota",
  filaNota: "To ją widzisz dużą czcionką w sekcjach Panel, Statystyki i Wpisy.",
  tePasaste: "Przekroczono o",
  verDetalle: "Szczegóły",
};

const PT_BR: Textos = {
  saldo: "Seu saldo hoje",
  saldoAlCierre: "Seu saldo no fechamento",
  dinero: "Seu dinheiro hoje",
  dineroAlCierre: "Seu dinheiro no fechamento",
  queda: "Resta",
  quedo: "Restou",
  quedaSemana: "Resta esta semana",
  quedaMes: "Resta este mês",
  quedaAnio: "Resta este ano",
  quedoMes: "Restou no mês passado",
  quedoAnio: "Restou no ano passado",
  saldoSuma: "Todas as suas contas, menos o que você deve nos cartões",
  dineroSuma: "O mesmo, sem seus cartões de crédito",
  quedaSuma: "Receitas menos despesas do período",
  menu: "O que ver em destaque",
  fila: "Valor principal",
  filaNota: "É o que você vê em destaque no Painel, em Estatísticas e em Registros.",
  tePasaste: "Você estourou em",
  verDetalle: "Ver detalhes",
};

const PT_PT: Textos = {
  saldo: "O teu saldo hoje",
  saldoAlCierre: "O teu saldo no fecho",
  dinero: "O teu dinheiro hoje",
  dineroAlCierre: "O teu dinheiro no fecho",
  queda: "Resta",
  quedo: "Restou",
  quedaSemana: "Resta esta semana",
  quedaMes: "Resta este mês",
  quedaAnio: "Resta este ano",
  quedoMes: "Restou no mês passado",
  quedoAnio: "Restou no ano passado",
  saldoSuma: "Todas as tuas contas, menos o que deves nos cartões",
  dineroSuma: "O mesmo, sem os teus cartões de crédito",
  quedaSuma: "Receitas menos despesas do período",
  menu: "O que ver em destaque",
  fila: "Valor principal",
  filaNota: "É o que vês em destaque no Painel, em Estatísticas e em Registos.",
  tePasaste: "Ultrapassou em",
  verDetalle: "Ver detalhes",
};

const ZH: Textos = {
  saldo: "今日余额",
  saldoAlCierre: "期末余额",
  dinero: "今日可用的钱",
  dineroAlCierre: "期末可用的钱",
  queda: "剩余",
  quedo: "结余",
  quedaSemana: "本周剩余",
  quedaMes: "本月剩余",
  quedaAnio: "今年剩余",
  quedoMes: "上月结余",
  quedoAnio: "去年结余",
  saldoSuma: "你的所有账户，减去信用卡欠款",
  dineroSuma: "算法一样，不算信用卡",
  quedaSuma: "本期收入减去支出",
  menu: "大字显示什么",
  fila: "主要数字",
  filaNota: "这是在面板、统计和记录里用大字显示的数字。",
  tePasaste: "超出",
  verDetalle: "详情",
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES_AR,
  "es-ES": ES_ES,
  en: EN,
  "en-GB": EN_GB,
  de: DE,
  fr: FR,
  it: IT,
  ja: JA,
  nl: NL,
  pl: PL,
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": PT_PT,
  "zh-Hans": ZH,
};
export const tCifra = deArea(TEXTOS);
