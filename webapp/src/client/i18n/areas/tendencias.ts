/**
 * Textos de Estadísticas › Tendencias (lote 12 de la auditoría del 16-dic-2026). Todos son los de la app
 * (`Localizable.strings`); la clave va al lado. «Entradas», «Salidas» y el aviso de «≈» ya estaban en `t.est`.
 */
import type { PorIdioma } from "./comun";
import { deArea } from "./comun";

/** Los siete días, de domingo a sábado: el índice es el día de `Calendar` menos uno. */
type Siete = readonly [string, string, string, string, string, string, string];

const ES = {
  /** `stats.l11d.trends.inAndOut`. */
  entradasYSalidas: "Entradas y salidas",
  /** `cashFlowViewType.total`, `.byAccount`, `.byCurrency`. */
  total: "Total",
  porCuenta: "Por cuenta",
  porMoneda: "Por moneda",
  /** `trendType.balance`. */
  saldo: "Saldo",
  /** `export.period`: la columna de la tabla para lectores de pantalla. */
  periodo: "Período",
  /** `widget.average`. */
  promedio: "Promedio",
  /** `stats.l11d.trends.showPrevious.*`: el botón que superpone el período anterior, según el período elegido. */
  verAnterior: {
    semana: "Ver la semana anterior",
    dias7: "Ver los 7 días anteriores",
    dias30: "Ver los 30 días anteriores",
    mes: "Ver el mes anterior",
    periodo: "Ver el período anterior",
  },
  /** `stats.l11.weekday.title`. */
  semanaTitulo: "Gasto por día de la semana",
  /** `stats.l11.weekday.weeklyCaption`. */
  semanaCifra: "En una semana gastas",
  /** `finde23.stats.weekday.shortCaption`. */
  semanaCorta: (dias: number) => `En estos ${dias} días gastaste`,
  /** `stats.l11.weekday.priciest.1` … `.7`. */
  masCaro: ["Los domingos son tu día más caro", "Los lunes son tu día más caro", "Los martes son tu día más caro", "Los miércoles son tu día más caro", "Los jueves son tu día más caro", "Los viernes son tu día más caro", "Los sábados son tu día más caro"] as Siete,
  /** `finde23.stats.weekday.priciestOnce`. */
  masCaroUna: (dia: string, importe: string) => `El ${dia} gastaste más: ${importe}. Fue un solo día.`,
  /** `finde23.stats.weekday.priciestFew`. */
  masCaroPocas: (dia: string, importe: string, dias: number) => `El ${dia} gastaste más: ${importe} en promedio, de ${dias} días.`,
  /** `finde23.stats.weekday.waitTitle`. */
  esperaTitulo: (fecha: string) => `Disponible el ${fecha}`,
  /** `finde23.stats.weekday.waitBody`. */
  esperaCuerpo: (semanas: number) => `Para saber qué día gastas más hacen falta 4 semanas de registros. Llevas ${semanas} de 4.`,
};
type Textos = typeof ES;

const ES_AR: Textos = {
  ...ES,
  semanaCifra: "En una semana gastás",
  esperaCuerpo: (semanas) => `Para saber qué día gastás más hacen falta 4 semanas de registros. Llevás ${semanas} de 4.`,
};

const ES_ES: Textos = {
  ...ES,
  semanaCorta: (dias) => `En estos ${dias} días has gastado`,
  masCaroUna: (dia, importe) => `El ${dia} has gastado más: ${importe}. Ha sido un solo día.`,
  masCaroPocas: (dia, importe, dias) => `El ${dia} has gastado más: ${importe} de media, de ${dias} días.`,
};

const EN: Textos = {
  entradasYSalidas: "Money in and out",
  total: "Total",
  porCuenta: "By Account",
  porMoneda: "By Currency",
  saldo: "Balance",
  periodo: "Period",
  promedio: "Average",
  verAnterior: {
    semana: "Show previous week",
    dias7: "Show previous 7 days",
    dias30: "Show previous 30 days",
    mes: "Show previous month",
    periodo: "Show previous period",
  },
  semanaTitulo: "Spending by day of the week",
  semanaCifra: "In a week you spend",
  semanaCorta: (dias) => `In these ${dias} days you spent`,
  masCaro: ["Sundays are your most expensive day", "Mondays are your most expensive day", "Tuesdays are your most expensive day", "Wednesdays are your most expensive day", "Thursdays are your most expensive day", "Fridays are your most expensive day", "Saturdays are your most expensive day"],
  masCaroUna: (dia, importe) => `You spent the most on ${dia}: ${importe}. It was a single day.`,
  masCaroPocas: (dia, importe, dias) => `You spent the most on ${dia}: ${importe} on average, over ${dias} days.`,
  esperaTitulo: (fecha) => `Available on ${fecha}`,
  esperaCuerpo: (semanas) => `To know which day you spend the most, Yala needs 4 weeks of records. You have ${semanas} of 4.`,
};

const DE: Textos = {
  entradasYSalidas: "Einnahmen und Ausgaben",
  total: "Gesamt",
  porCuenta: "Nach Konto",
  porMoneda: "Nach Währung",
  saldo: "Saldo",
  periodo: "Zeitraum",
  promedio: "Durchschnitt",
  verAnterior: {
    semana: "Vorwoche zeigen",
    dias7: "Vorherige 7 Tage zeigen",
    dias30: "Vorherige 30 Tage zeigen",
    mes: "Vormonat zeigen",
    periodo: "Vorherigen Zeitraum zeigen",
  },
  semanaTitulo: "Ausgaben nach Wochentag",
  semanaCifra: "In einer Woche gibst du aus",
  semanaCorta: (dias) => `In diesen ${dias} Tagen hast du ausgegeben`,
  masCaro: ["Sonntags gibst du am meisten aus", "Montags gibst du am meisten aus", "Dienstags gibst du am meisten aus", "Mittwochs gibst du am meisten aus", "Donnerstags gibst du am meisten aus", "Freitags gibst du am meisten aus", "Samstags gibst du am meisten aus"],
  masCaroUna: (dia, importe) => `Am meisten hast du am ${dia} ausgegeben: ${importe}. Es war ein einziger Tag.`,
  masCaroPocas: (dia, importe, dias) => `Am meisten hast du am ${dia} ausgegeben: ${importe} im Schnitt, über ${dias} Tage.`,
  esperaTitulo: (fecha) => `Verfügbar am ${fecha}`,
  esperaCuerpo: (semanas) => `Um zu wissen, an welchem Tag du am meisten ausgibst, braucht Yala 4 Wochen Einträge. Du hast ${semanas} von 4.`,
};

const FR: Textos = {
  entradasYSalidas: "Entrées et sorties",
  total: "Total",
  porCuenta: "Par compte",
  porMoneda: "Par devise",
  saldo: "Solde",
  periodo: "Période",
  promedio: "Moyenne",
  verAnterior: {
    semana: "Voir la semaine précédente",
    dias7: "Voir les 7 jours précédents",
    dias30: "Voir les 30 jours précédents",
    mes: "Voir le mois précédent",
    periodo: "Voir la période précédente",
  },
  semanaTitulo: "Dépenses par jour de la semaine",
  semanaCifra: "En une semaine, tu dépenses",
  semanaCorta: (dias) => `Ces ${dias} jours, tu as dépensé`,
  masCaro: ["Le dimanche est ton jour le plus cher", "Le lundi est ton jour le plus cher", "Le mardi est ton jour le plus cher", "Le mercredi est ton jour le plus cher", "Le jeudi est ton jour le plus cher", "Le vendredi est ton jour le plus cher", "Le samedi est ton jour le plus cher"],
  masCaroUna: (dia, importe) => `Tu as le plus dépensé le ${dia} : ${importe}. C'était un seul jour.`,
  masCaroPocas: (dia, importe, dias) => `Tu as le plus dépensé le ${dia} : ${importe} en moyenne, sur ${dias} jours.`,
  esperaTitulo: (fecha) => `Disponible le ${fecha}`,
  esperaCuerpo: (semanas) => `Pour savoir quel jour tu dépenses le plus, il faut 4 semaines de saisies. Tu en as ${semanas} sur 4.`,
};

const IT: Textos = {
  entradasYSalidas: "Entrate e uscite",
  total: "Totale",
  porCuenta: "Per conto",
  porMoneda: "Per valuta",
  saldo: "Saldo",
  periodo: "Periodo",
  promedio: "Media",
  verAnterior: {
    semana: "Mostra la settimana precedente",
    dias7: "Mostra i 7 giorni precedenti",
    dias30: "Mostra i 30 giorni precedenti",
    mes: "Mostra il mese precedente",
    periodo: "Mostra il periodo precedente",
  },
  semanaTitulo: "Spese per giorno della settimana",
  semanaCifra: "In una settimana spendi",
  semanaCorta: (dias) => `In questi ${dias} giorni hai speso`,
  masCaro: ["La domenica è il tuo giorno più caro", "Il lunedì è il tuo giorno più caro", "Il martedì è il tuo giorno più caro", "Il mercoledì è il tuo giorno più caro", "Il giovedì è il tuo giorno più caro", "Il venerdì è il tuo giorno più caro", "Il sabato è il tuo giorno più caro"],
  masCaroUna: (dia, importe) => `Hai speso di più il ${dia}: ${importe}. È stato un solo giorno.`,
  masCaroPocas: (dia, importe, dias) => `Hai speso di più il ${dia}: ${importe} in media, su ${dias} giorni.`,
  esperaTitulo: (fecha) => `Disponibile il ${fecha}`,
  esperaCuerpo: (semanas) => `Per sapere in che giorno spendi di più servono 4 settimane di registrazioni. Ne hai ${semanas} su 4.`,
};

const JA: Textos = {
  entradasYSalidas: "入金と出金",
  total: "合計",
  porCuenta: "口座別",
  porMoneda: "通貨別",
  saldo: "残高",
  periodo: "期間",
  promedio: "平均",
  verAnterior: {
    semana: "前週を表示",
    dias7: "その前の7日間を表示",
    dias30: "その前の30日間を表示",
    mes: "前月を表示",
    periodo: "前の期間を表示",
  },
  semanaTitulo: "曜日別の支出",
  semanaCifra: "1週間の支出",
  semanaCorta: (dias) => `この${dias}日間の支出`,
  masCaro: ["日曜日がいちばん支出の多い日です", "月曜日がいちばん支出の多い日です", "火曜日がいちばん支出の多い日です", "水曜日がいちばん支出の多い日です", "木曜日がいちばん支出の多い日です", "金曜日がいちばん支出の多い日です", "土曜日がいちばん支出の多い日です"],
  masCaroUna: (dia, importe) => `一番使ったのは${dia}：${importe}。1日だけのデータです。`,
  masCaroPocas: (dia, importe, dias) => `一番使ったのは${dia}：平均${importe}（${dias}日分）。`,
  esperaTitulo: (fecha) => `${fecha}に表示されます`,
  esperaCuerpo: (semanas) => `一番お金を使う曜日を知るには、4週間分の記録が必要です。現在${semanas}/4週です。`,
};

const NL: Textos = {
  entradasYSalidas: "In en uit",
  total: "Totaal",
  porCuenta: "Per rekening",
  porMoneda: "Per valuta",
  saldo: "Saldo",
  periodo: "Periode",
  promedio: "Gemiddelde",
  verAnterior: {
    semana: "Vorige week tonen",
    dias7: "Vorige 7 dagen tonen",
    dias30: "Vorige 30 dagen tonen",
    mes: "Vorige maand tonen",
    periodo: "Vorige periode tonen",
  },
  semanaTitulo: "Uitgaven per dag van de week",
  semanaCifra: "In een week geef je uit",
  semanaCorta: (dias) => `In deze ${dias} dagen gaf je uit`,
  masCaro: ["Op zondag geef je het meest uit", "Op maandag geef je het meest uit", "Op dinsdag geef je het meest uit", "Op woensdag geef je het meest uit", "Op donderdag geef je het meest uit", "Op vrijdag geef je het meest uit", "Op zaterdag geef je het meest uit"],
  masCaroUna: (dia, importe) => `Je gaf het meest uit op ${dia}: ${importe}. Het was één dag.`,
  masCaroPocas: (dia, importe, dias) => `Je gaf het meest uit op ${dia}: gemiddeld ${importe}, over ${dias} dagen.`,
  esperaTitulo: (fecha) => `Beschikbaar op ${fecha}`,
  esperaCuerpo: (semanas) => `Om te weten op welke dag je het meest uitgeeft, zijn 4 weken aan invoer nodig. Je hebt er ${semanas} van 4.`,
};

const PL: Textos = {
  entradasYSalidas: "Wpływy i wydatki",
  total: "Razem",
  porCuenta: "Według konta",
  porMoneda: "Według waluty",
  saldo: "Saldo",
  periodo: "Okres",
  promedio: "Średnia",
  verAnterior: {
    semana: "Pokaż poprzedni tydzień",
    dias7: "Pokaż poprzednie 7 dni",
    dias30: "Pokaż poprzednie 30 dni",
    mes: "Pokaż poprzedni miesiąc",
    periodo: "Pokaż poprzedni okres",
  },
  semanaTitulo: "Wydatki według dnia tygodnia",
  semanaCifra: "W tygodniu wydajesz",
  semanaCorta: (dias) => `W tych ${dias} dniach wydałeś`,
  masCaro: ["Niedziela to twój najdroższy dzień", "Poniedziałek to twój najdroższy dzień", "Wtorek to twój najdroższy dzień", "Środa to twój najdroższy dzień", "Czwartek to twój najdroższy dzień", "Piątek to twój najdroższy dzień", "Sobota to twój najdroższy dzień"],
  masCaroUna: (dia, importe) => `Najwięcej wydałeś w ${dia}: ${importe}. To był jeden dzień.`,
  masCaroPocas: (dia, importe, dias) => `Najwięcej wydałeś w ${dia}: średnio ${importe}, z ${dias} dni.`,
  esperaTitulo: (fecha) => `Dostępne ${fecha}`,
  esperaCuerpo: (semanas) => `Aby wiedzieć, w który dzień wydajesz najwięcej, potrzeba 4 tygodni wpisów. Masz ${semanas} z 4.`,
};

const PT_BR: Textos = {
  entradasYSalidas: "Entradas e saídas",
  total: "Total",
  porCuenta: "Por conta",
  porMoneda: "Por moeda",
  saldo: "Saldo",
  periodo: "Período",
  promedio: "Média",
  verAnterior: {
    semana: "Ver a semana anterior",
    dias7: "Ver os 7 dias anteriores",
    dias30: "Ver os 30 dias anteriores",
    mes: "Ver o mês anterior",
    periodo: "Ver o período anterior",
  },
  semanaTitulo: "Gastos por dia da semana",
  semanaCifra: "Em uma semana você gasta",
  semanaCorta: (dias) => `Nestes ${dias} dias você gastou`,
  masCaro: ["Domingo é o seu dia mais caro", "Segunda-feira é o seu dia mais caro", "Terça-feira é o seu dia mais caro", "Quarta-feira é o seu dia mais caro", "Quinta-feira é o seu dia mais caro", "Sexta-feira é o seu dia mais caro", "Sábado é o seu dia mais caro"],
  masCaroUna: (dia, importe) => `Você gastou mais na ${dia}: ${importe}. Foi um único dia.`,
  masCaroPocas: (dia, importe, dias) => `Você gastou mais na ${dia}: ${importe} em média, em ${dias} dias.`,
  esperaTitulo: (fecha) => `Disponível em ${fecha}`,
  esperaCuerpo: (semanas) => `Para saber em que dia você gasta mais, são necessárias 4 semanas de registros. Você tem ${semanas} de 4.`,
};

const PT_PT: Textos = {
  ...PT_BR,
  semanaCifra: "Numa semana gastas",
  semanaCorta: (dias) => `Nestes ${dias} dias gastaste`,
  masCaro: ["Os domingos são o teu dia mais caro", "As segundas-feiras são o teu dia mais caro", "As terças-feiras são o teu dia mais caro", "As quartas-feiras são o teu dia mais caro", "As quintas-feiras são o teu dia mais caro", "As sextas-feiras são o teu dia mais caro", "Os sábados são o teu dia mais caro"],
  masCaroUna: (dia, importe) => `Gastaste mais na ${dia}: ${importe}. Foi um único dia.`,
  masCaroPocas: (dia, importe, dias) => `Gastaste mais na ${dia}: ${importe} em média, em ${dias} dias.`,
  esperaTitulo: (fecha) => `Disponível a ${fecha}`,
  esperaCuerpo: (semanas) => `Para saber em que dia gastas mais, são precisas 4 semanas de registos. Tens ${semanas} de 4.`,
};

const ZH: Textos = {
  entradasYSalidas: "收入与支出",
  total: "总计",
  porCuenta: "按账户",
  porMoneda: "按货币",
  saldo: "余额",
  periodo: "时间段",
  promedio: "平均",
  verAnterior: {
    semana: "查看上一周",
    dias7: "查看之前 7 天",
    dias30: "查看之前 30 天",
    mes: "查看上个月",
    periodo: "查看上一期间",
  },
  semanaTitulo: "按星期几的支出",
  semanaCifra: "你一周的支出",
  semanaCorta: (dias) => `这 ${dias} 天你花了`,
  masCaro: ["周日是你花钱最多的一天", "周一是你花钱最多的一天", "周二是你花钱最多的一天", "周三是你花钱最多的一天", "周四是你花钱最多的一天", "周五是你花钱最多的一天", "周六是你花钱最多的一天"],
  masCaroUna: (dia, importe) => `你在${dia}花得最多：${importe}。只有一天的数据。`,
  masCaroPocas: (dia, importe, dias) => `你在${dia}花得最多：平均 ${importe}，共 ${dias} 天。`,
  esperaTitulo: (fecha) => `${fecha} 可用`,
  esperaCuerpo: (semanas) => `要知道你哪一天花得最多，需要 4 周的记录。目前已有 ${semanas}/4 周。`,
};

export const TEXTOS: PorIdioma<Textos> = {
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
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": PT_PT,
  "zh-Hans": ZH,
};

export const tTendencias = deArea(TEXTOS);
