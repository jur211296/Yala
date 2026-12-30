/**
 * Textos de «Mi mes» (YAL-858): el período que va de cobro a cobro, la hoja «¿Qué día te pagan?» y «Mensual | Mi mes» en
 * Presupuestos. Son los de la app: la tabla `CicloDeCobro.strings` y `budgets.period.monthly` de `Localizable`. «Mi mes» no se
 * enseña nunca sin decir qué es o qué fechas cubre.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  nombre: "Mi mes",
  pasado: "Mi mes pasado",
  queEs: "Empieza el día que te pagan",
  queEsConFechas: (fechas: string) => `Desde el día que te pagan · ${fechas}`,
  fila: (dia: number) => `Día en que te pagan: ${dia}`,
  titulo: "¿Qué día te pagan?",
  explicacion: "Empieza el día que te pagan y termina el día antes del siguiente pago.",
  mesesCortos: "En los meses más cortos empieza el último día.",
  tarjetas: "Es el día en que cobras. No cambia el día de corte ni el día de pago de tus tarjetas de crédito.",
  dia: (dia: number) => `Día ${dia}`,
  mensual: "Mensual",
};
export type MiMes = typeof ES;

const ES_AR: MiMes = {
  nombre: "Mi mes",
  pasado: "Mi mes pasado",
  queEs: "Empieza el día que cobrás",
  queEsConFechas: (fechas: string) => `Desde el día que cobrás · ${fechas}`,
  fila: (dia: number) => `Día en que cobrás: ${dia}`,
  titulo: "¿Qué día cobrás?",
  explicacion: "Empieza el día que cobrás y termina el día antes del siguiente cobro.",
  mesesCortos: "En los meses más cortos empieza el último día.",
  tarjetas: "Es el día en que te pagan. No cambia el día de cierre ni el día de pago de tus tarjetas de crédito.",
  dia: (dia: number) => `Día ${dia}`,
  mensual: "Mensual",
};

const ES_ES: MiMes = {
  nombre: "Mi mes",
  pasado: "Mi mes pasado",
  queEs: "Empieza el día que cobras",
  queEsConFechas: (fechas: string) => `Desde el día que cobras · ${fechas}`,
  fila: (dia: number) => `Día en que cobras: ${dia}`,
  titulo: "¿Qué día cobras?",
  explicacion: "Empieza el día que cobras y termina el día antes del siguiente cobro.",
  mesesCortos: "En los meses más cortos empieza el último día.",
  tarjetas: "Es el día en que te pagan. No cambia el día de corte ni el día de pago de tus tarjetas de crédito.",
  dia: (dia: number) => `Día ${dia}`,
  mensual: "Mensual",
};

const EN: MiMes = {
  nombre: "My month",
  pasado: "My last month",
  queEs: "Starts the day you get paid",
  queEsConFechas: (fechas: string) => `From your payday · ${fechas}`,
  fila: (dia: number) => `Your payday: ${dia}`,
  titulo: "What day do you get paid?",
  explicacion: "It starts the day you get paid and ends the day before your next payday.",
  mesesCortos: "In shorter months, it starts on the last day.",
  tarjetas: "This is the day your income arrives. It doesn’t change your credit cards’ statement or payment day.",
  dia: (dia: number) => `Day ${dia}`,
  mensual: "Monthly",
};

const DE: MiMes = {
  nombre: "Mein Monat",
  pasado: "Mein letzter Monat",
  queEs: "Beginnt an deinem Gehaltstag",
  queEsConFechas: (fechas: string) => `Ab deinem Gehaltstag · ${fechas}`,
  fila: (dia: number) => `Dein Gehaltstag: ${dia}`,
  titulo: "Wann kommt dein Gehalt?",
  explicacion: "Er beginnt an deinem Gehaltstag und endet am Tag vor dem nächsten.",
  mesesCortos: "In kürzeren Monaten beginnt er am letzten Tag.",
  tarjetas: "Das ist der Tag, an dem dein Geld eingeht. Abrechnungs- und Zahlungstag deiner Kreditkarten bleiben gleich.",
  dia: (dia: number) => `Tag ${dia}`,
  mensual: "Monatlich",
};

const FR: MiMes = {
  nombre: "Mon mois",
  pasado: "Mon mois dernier",
  queEs: "Commence le jour de ta paie",
  queEsConFechas: (fechas: string) => `Depuis ton jour de paie · ${fechas}`,
  fila: (dia: number) => `Ton jour de paie : ${dia}`,
  titulo: "Quel jour es-tu payé(e) ?",
  explicacion: "Il commence le jour de ta paie et se termine la veille de la suivante.",
  mesesCortos: "Les mois plus courts, il commence le dernier jour.",
  tarjetas: "C’est le jour où tu reçois ton argent. Le jour d’arrêté et le jour de paiement de tes cartes de crédit ne changent pas.",
  dia: (dia: number) => `Jour ${dia}`,
  mensual: "Mensuel",
};

const IT: MiMes = {
  nombre: "Il mio mese",
  pasado: "Il mio mese scorso",
  queEs: "Inizia quando ti pagano",
  queEsConFechas: (fechas: string) => `Dal giorno in cui ti pagano · ${fechas}`,
  fila: (dia: number) => `Giorno di paga: ${dia}`,
  titulo: "Che giorno ti pagano?",
  explicacion: "Inizia il giorno in cui ti pagano e finisce il giorno prima del pagamento successivo.",
  mesesCortos: "Nei mesi più corti inizia l’ultimo giorno.",
  tarjetas: "È il giorno in cui ricevi i soldi. Non cambia il giorno di chiusura né quello di pagamento delle tue carte di credito.",
  dia: (dia: number) => `Giorno ${dia}`,
  mensual: "Mensile",
};

const JA: MiMes = {
  nombre: "マイ月間",
  pasado: "先月のマイ月間",
  queEs: "給料日から始まります",
  queEsConFechas: (fechas: string) => `給料日から · ${fechas}`,
  fila: (dia: number) => `給料日：${dia}日`,
  titulo: "給料日は何日ですか？",
  explicacion: "給料日に始まり、次の給料日の前日に終わります。",
  mesesCortos: "短い月は、月の最終日に始まります。",
  tarjetas: "お金が入る日です。クレジットカードの締め日や支払日は変わりません。",
  dia: (dia: number) => `${dia}日`,
  mensual: "毎月",
};

const NL: MiMes = {
  nombre: "Mijn maand",
  pasado: "Mijn vorige maand",
  queEs: "Begint op je salarisdag",
  queEsConFechas: (fechas: string) => `Vanaf je salarisdag · ${fechas}`,
  fila: (dia: number) => `Je salarisdag: ${dia}`,
  titulo: "Wanneer komt je salaris?",
  explicacion: "Hij begint op je salarisdag en eindigt de dag voor de volgende.",
  mesesCortos: "In kortere maanden begint hij op de laatste dag.",
  tarjetas: "Dit is de dag waarop je geld binnenkomt. De afsluitdag en betaaldag van je creditcards veranderen niet.",
  dia: (dia: number) => `Dag ${dia}`,
  mensual: "Maandelijks",
};

const PL: MiMes = {
  nombre: "Mój miesiąc",
  pasado: "Mój poprzedni miesiąc",
  queEs: "Zaczyna się w dniu wypłaty",
  queEsConFechas: (fechas: string) => `Od dnia wypłaty · ${fechas}`,
  fila: (dia: number) => `Dzień wypłaty: ${dia}`,
  titulo: "Którego dnia dostajesz wypłatę?",
  explicacion: "Zaczyna się w dniu wypłaty i kończy dzień przed następną.",
  mesesCortos: "W krótszych miesiącach zaczyna się ostatniego dnia.",
  tarjetas: "To dzień, w którym dostajesz pieniądze. Nie zmienia dnia zamknięcia ani terminu płatności Twoich kart kredytowych.",
  dia: (dia: number) => `Dzień ${dia}`,
  mensual: "Miesięczny",
};

const PT: MiMes = {
  nombre: "Meu mês",
  pasado: "Meu mês passado",
  queEs: "Começa no dia em que você recebe",
  queEsConFechas: (fechas: string) => `Desde o dia em que você recebe · ${fechas}`,
  fila: (dia: number) => `Dia em que recebe: ${dia}`,
  titulo: "Em que dia você recebe?",
  explicacion: "Começa no dia em que você recebe e termina na véspera do próximo pagamento.",
  mesesCortos: "Nos meses mais curtos, começa no último dia.",
  tarjetas: "É o dia em que o seu dinheiro entra. Não muda o dia de fechamento nem o de pagamento dos seus cartões de crédito.",
  dia: (dia: number) => `Dia ${dia}`,
  mensual: "Mensal",
};

const PT_PT: MiMes = {
  nombre: "O meu mês",
  pasado: "O meu mês passado",
  queEs: "Começa no dia em que recebes",
  queEsConFechas: (fechas: string) => `Desde o dia em que recebes · ${fechas}`,
  fila: (dia: number) => `Dia em que recebes: ${dia}`,
  titulo: "Em que dia recebes?",
  explicacion: "Começa no dia em que recebes e termina na véspera do pagamento seguinte.",
  mesesCortos: "Nos meses mais curtos, começa no último dia.",
  tarjetas: "É o dia em que o teu dinheiro entra. Não muda o dia de fecho nem o de pagamento dos teus cartões de crédito.",
  dia: (dia: number) => `Dia ${dia}`,
  mensual: "Mensal",
};

const ZH_HANS: MiMes = {
  nombre: "我的月度",
  pasado: "我的上个月度",
  queEs: "从发薪日开始",
  queEsConFechas: (fechas: string) => `从发薪日起 · ${fechas}`,
  fila: (dia: number) => `发薪日：${dia}日`,
  titulo: "你哪天发工资？",
  explicacion: "从发薪日开始，到下次发薪的前一天结束。",
  mesesCortos: "在较短的月份，从最后一天开始。",
  tarjetas: "这是你收到工资的日子，不会改变信用卡的账单日或还款日。",
  dia: (dia: number) => `${dia}日`,
  mensual: "每月",
};

export const TEXTOS: PorIdioma<MiMes> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES_AR,
  "es-ES": ES_ES,
  en: EN,
  "en-GB": EN,
  de: DE,
  fr: FR,
  it: IT,
  ja: JA,
  nl: NL,
  pl: PL,
  pt: PT,
  "pt-BR": PT,
  "pt-PT": PT_PT,
  "zh-Hans": ZH_HANS,
};
export const tMiMes = deArea(TEXTOS);
