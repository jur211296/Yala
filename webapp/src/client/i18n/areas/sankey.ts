/**
 * Textos del «Flujo de dinero» de Distribución (lote 22 de la auditoría del 16-dic-2026). Todos son los de la app
 * (`Localizable.strings`, `HeroEstadisticas.strings` y `SankeySubcategorias.strings`); la clave va al lado. «Sin categoría»
 * ya estaba en `t.app.sinCategoria`.
 */
import type { PorIdioma } from "./comun";
import { deArea } from "./comun";

const ES = {
  /** `statistics.sankey.planned`: lo que todavía falta pagar. */
  planificados: "Planificados",
  /** `statistics.sankey.title`. */
  titulo: "Flujo de dinero",
  /** `stats.sankey.subtitle`. */
  subtitulo: "Distribución del flujo",
  /** `statistics.sankey.expenses`. */
  gastos: "Gastos",
  /** `statistics.sankey.others`. */
  otros: "Otros",
  /** `statistics.sankey.plannedRecurring`. */
  recurrentes: "Recurrentes",
  /** `statistics.sankey.plannedSubscription`. */
  suscripciones: "Suscripciones",
  /** `statistics.sankey.otherFunds`. */
  otrosFondos: "Otros fondos",
  /** `heroEstadisticas.flow.difference`. */
  diferencia: "Diferencia",
  /** `statistics.sankey.plannedHint`. */
  aviso: "Solo se incluyen pagos recurrentes y suscripciones del mes en curso.",
  /** `sankeySubcategorias.show` / `.hide` y sus ayudas `.showHint` / `.hideHint`. */
  ver: "Ver subcategorías",
  verMenos: "Ver menos",
  /** `transaction.origin`, `transaction.destination` y `common.amount`: las columnas de la tabla para lectores de pantalla. */
  origen: "Origen",
  destino: "Destino",
  monto: "Monto",
};
type Textos = typeof ES;

const EN: Textos = {
  planificados: "Planned",
  titulo: "Money flow",
  subtitulo: "Flow distribution",
  gastos: "Expenses",
  otros: "Others",
  recurrentes: "Recurring",
  suscripciones: "Subscriptions",
  otrosFondos: "Other funds",
  diferencia: "Difference",
  aviso: "Only recurring payments and subscriptions through the end of the current month are included.",
  ver: "See subcategories",
  verMenos: "See less",
  origen: "Origin",
  destino: "Destination",
  monto: "Amount",
};

const DE: Textos = {
  planificados: "Geplant",
  titulo: "Geldfluss",
  subtitulo: "Aufschlüsselung des Geldflusses",
  gastos: "Ausgaben",
  otros: "Andere",
  recurrentes: "Wiederkehrend",
  suscripciones: "Abos",
  otrosFondos: "Andere Mittel",
  diferencia: "Differenz",
  aviso: "Es werden nur wiederkehrende Zahlungen und Abonnements bis zum Ende des aktuellen Monats berücksichtigt.",
  ver: "Unterkategorien anzeigen",
  verMenos: "Weniger anzeigen",
  origen: "Quelle",
  destino: "Ziel",
  monto: "Betrag",
};

const FR: Textos = {
  planificados: "Planifiés",
  titulo: "Flux d'argent",
  subtitulo: "Répartition du flux",
  gastos: "Dépenses",
  otros: "Autres",
  recurrentes: "Récurrents",
  suscripciones: "Abonnements",
  otrosFondos: "Autres fonds",
  diferencia: "Différence",
  aviso: "Seuls les paiements récurrents et les abonnements du mois en cours sont inclus.",
  ver: "Voir les sous-catégories",
  verMenos: "Voir moins",
  origen: "Origine",
  destino: "Destination",
  monto: "Montant",
};

const IT: Textos = {
  planificados: "Pianificati",
  titulo: "Flusso di denaro",
  subtitulo: "Distribuzione del flusso",
  gastos: "Spese",
  otros: "Altri",
  recurrentes: "Ricorrenti",
  suscripciones: "Abbonamenti",
  otrosFondos: "Altri fondi",
  diferencia: "Differenza",
  aviso: "Sono inclusi solo i pagamenti ricorrenti e gli abbonamenti del mese in corso.",
  ver: "Vedi sottocategorie",
  verMenos: "Vedi meno",
  origen: "Origine",
  destino: "Destinazione",
  monto: "Importo",
};

const JA: Textos = {
  planificados: "計画済み",
  titulo: "お金の流れ",
  subtitulo: "資金フローの内訳",
  gastos: "支出",
  otros: "その他",
  recurrentes: "定期",
  suscripciones: "サブスクリプション",
  otrosFondos: "その他の資金",
  diferencia: "差額",
  aviso: "今月分の定期支払いとサブスクリプションのみが含まれます。",
  ver: "サブカテゴリを表示",
  verMenos: "表示を減らす",
  origen: "出金元",
  destino: "入金先",
  monto: "金額",
};

const NL: Textos = {
  planificados: "Gepland",
  titulo: "Geldstroom",
  subtitulo: "Verdeling van de geldstroom",
  gastos: "Uitgaven",
  otros: "Overige",
  recurrentes: "Terugkerend",
  suscripciones: "Abonnementen",
  otrosFondos: "Andere middelen",
  diferencia: "Verschil",
  aviso: "Alleen terugkerende betalingen en abonnementen van de huidige maand worden opgenomen.",
  ver: "Subcategorieën bekijken",
  verMenos: "Minder bekijken",
  origen: "Vanaf",
  destino: "Naar",
  monto: "Bedrag",
};

const PL: Textos = {
  planificados: "Planowane",
  titulo: "Przepływ pieniędzy",
  subtitulo: "Rozkład przepływu pieniędzy",
  gastos: "Wydatki",
  otros: "Inne",
  recurrentes: "Cykliczne",
  suscripciones: "Subskrypcje",
  otrosFondos: "Inne środki",
  diferencia: "Różnica",
  aviso: "Uwzględniane są tylko płatności cykliczne i subskrypcje z bieżącego miesiąca.",
  ver: "Pokaż podkategorie",
  verMenos: "Pokaż mniej",
  origen: "Źródło",
  destino: "Cel",
  monto: "Kwota",
};

const PT_BR: Textos = {
  planificados: "Agendados",
  titulo: "Fluxo de dinheiro",
  subtitulo: "Distribuição do fluxo",
  gastos: "Despesas",
  otros: "Outros",
  recurrentes: "Recorrentes",
  suscripciones: "Assinaturas",
  otrosFondos: "Outros fundos",
  diferencia: "Diferença",
  aviso: "Somente pagamentos recorrentes e assinaturas do mês atual são incluídos.",
  ver: "Ver subcategorias",
  /** La app dice «Ver menos», igual que en español, y `idiomas.test.ts` no deja una frase sin traducir: la forma común. */
  verMenos: "Mostrar menos",
  origen: "Origem",
  destino: "Destino",
  monto: "Valor",
};

const PT_PT: Textos = {
  ...PT_BR,
  planificados: "Planeados",
  suscripciones: "Subscrições",
  aviso: "Apenas pagamentos recorrentes e subscrições do mês em curso são incluídos.",
};

const ZH: Textos = {
  planificados: "已计划",
  titulo: "资金流",
  subtitulo: "资金流分布",
  gastos: "支出",
  otros: "其他",
  recurrentes: "周期",
  suscripciones: "订阅",
  otrosFondos: "其他资金",
  diferencia: "差额",
  aviso: "仅包含本月的定期付款和订阅。",
  ver: "查看子类别",
  verMenos: "收起",
  origen: "来源",
  destino: "目标",
  monto: "金额",
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES,
  "es-ES": ES,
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

export const tSankey = deArea(TEXTOS);
