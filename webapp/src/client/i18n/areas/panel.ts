/**
 * Textos del Panel con período y sus tarjetas (lote 16 de la auditoría del 16-dic-2026). Son los de la app
 * (`Localizable.strings` y `Cuentas24.strings`), con la clave al lado; los dos que solo existen en la web lo dicen. Los de
 * Tendencias (saldo, entradas y salidas, día de la semana) y los de la hoja de filtros se toman de sus áreas.
 */
import type { PorIdioma } from "./comun";
import { deArea } from "./comun";

const ES = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configurar Panel",
  configurarPie: "Oculta las secciones que no necesites ver. Puedes volver a activarlas cuando quieras.",
  restablecerOrden: "Restablecer el orden original",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Salud financiera",
  desc: {
    accounts: "Tus cuentas con su saldo.",
    health: "Una nota de 0 a 100 de cómo vas, y qué mejorar.",
    tendencias: "Gráficas de tu saldo, ingresos y gastos en el tiempo.",
    distribucion: "En qué se va tu dinero: por categoría, etiqueta y necesidad.",
    planificacion: "Tus presupuestos y los próximos pagos planificados.",
    latestRecords: "Lo último que registraste.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendencias",
  distribucion: "Distribución",
  planificacion: "Planificación",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top categorías",
  subcategorias: "Top subcategorías",
  necesidades: "Necesidades",
  etiquetas: "Etiquetas",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Pagos planificados",
  presupuestos: "Presupuestos",
  /** `accessibility.filters`. */
  filtros: "Filtros",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Aún no hay datos para este período",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Empieza con tu primer registro",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Cuando registres tus movimientos en la app, aquí verás cómo va tu saldo, en qué gastas y lo que viene.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "En Tendencias y Distribución, una moneda elige las cuentas que la llevan.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Tu gasto del mes",
    dondeGastas: "Dónde gastas",
    conQueCuenta: "Con qué cuenta",
    esteMes: "Este mes",
    compras: (n: number, parte: string) => (n === 1 ? `1 compra · ${parte} del gasto` : `${n} compras · ${parte} del gasto`),
    otros: (n: number, monto: string) => (n === 1 ? `Y otro comercio · ${monto}` : `Y otros ${n} comercios · ${monto}`),
    sinComercio: (monto: string) => `Sin descripción · ${monto}`,
    otrasCuentas: (n: number) => `Otras ${n}`,
    vacioTitulo: "Aún no hay gastos este mes",
    vacioComercios: "Cuando registres compras, aquí verás dónde gastas más.",
    vacioCuentas: "Aquí verás de qué cuenta o tarjeta sale tu gasto.",
  },
};

type Textos = typeof ES;

const ES_AR: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configurar Panel",
  configurarPie: "Ocultá las secciones que no necesites ver. Podés volver a activarlas cuando quieras.",
  restablecerOrden: "Restablecer el orden original",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Salud financiera",
  desc: {
    accounts: "Tus cuentas con su saldo.",
    health: "Una nota de 0 a 100 de cómo vas, y qué mejorar.",
    tendencias: "Gráficas de tu saldo, ingresos y gastos en el tiempo.",
    distribucion: "En qué se va tu dinero: por categoría, etiqueta y necesidad.",
    planificacion: "Tus presupuestos y los próximos pagos planificados.",
    latestRecords: "Lo último que registraste.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendencias",
  distribucion: "Distribución",
  planificacion: "Planificación",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top categorías",
  subcategorias: "Top subcategorías",
  necesidades: "Necesidades",
  etiquetas: "Etiquetas",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Pagos planificados",
  presupuestos: "Presupuestos",
  /** `accessibility.filters`. */
  filtros: "Filtros",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Aún no hay datos para este período",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Empezá con tu primer registro",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Cuando registres tus movimientos en la app, acá vas a ver cómo va tu saldo, en qué gastás y lo que viene.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "En Tendencias y Distribución, una moneda elige las cuentas que la llevan.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Tu gasto del mes",
    dondeGastas: "Dónde gastás",
    conQueCuenta: "Con qué cuenta",
    esteMes: "Este mes",
    compras: (n: number, parte: string) => (n === 1 ? `1 compra · ${parte} del gasto` : `${n} compras · ${parte} del gasto`),
    otros: (n: number, monto: string) => (n === 1 ? `Y otro comercio · ${monto}` : `Y otros ${n} comercios · ${monto}`),
    sinComercio: (monto: string) => `Sin descripción · ${monto}`,
    otrasCuentas: (n: number) => `Otras ${n}`,
    vacioTitulo: "Aún no hay gastos este mes",
    vacioComercios: "Cuando registres compras, acá vas a ver dónde gastás más.",
    vacioCuentas: "Acá vas a ver de qué cuenta o tarjeta sale tu gasto.",
  },
};

const ES_ES: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configurar Panel",
  configurarPie: "Oculta las secciones que no necesites ver. Puedes volver a activarlas cuando quieras.",
  restablecerOrden: "Restablecer el orden original",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Salud financiera",
  desc: {
    accounts: "Tus cuentas con su saldo.",
    health: "Una nota de 0 a 100 de cómo vas, y qué mejorar.",
    tendencias: "Gráficas de tu saldo, ingresos y gastos en el tiempo.",
    distribucion: "En qué se va tu dinero: por categoría, etiqueta y necesidad.",
    planificacion: "Tus presupuestos y los próximos pagos planificados.",
    latestRecords: "Lo último que registraste.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendencias",
  distribucion: "Distribución",
  planificacion: "Planificación",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top categorías",
  subcategorias: "Top subcategorías",
  necesidades: "Necesidades",
  etiquetas: "Etiquetas",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Pagos planificados",
  presupuestos: "Presupuestos",
  /** `accessibility.filters`. */
  filtros: "Filtros",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Aún no hay datos para este período",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Empieza con tu primer registro",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Cuando registres tus movimientos en la app, aquí verás cómo va tu saldo, en qué gastas y lo que viene.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "En Tendencias y Distribución, una moneda elige las cuentas que la llevan.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Tu gasto del mes",
    dondeGastas: "Dónde gastas",
    conQueCuenta: "Con qué cuenta",
    esteMes: "Este mes",
    compras: (n: number, parte: string) => (n === 1 ? `1 compra · ${parte} del gasto` : `${n} compras · ${parte} del gasto`),
    otros: (n: number, monto: string) => (n === 1 ? `Y otro comercio · ${monto}` : `Y otros ${n} comercios · ${monto}`),
    sinComercio: (monto: string) => `Sin descripción · ${monto}`,
    otrasCuentas: (n: number) => `Otras ${n}`,
    vacioTitulo: "Aún no hay gastos este mes",
    vacioComercios: "Cuando registres compras, aquí verás dónde gastas más.",
    vacioCuentas: "Aquí verás de qué cuenta o tarjeta sale tu gasto.",
  },
};

const EN: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configure Panel",
  configurarPie: "Hide the sections you don't need. You can turn them back on anytime.",
  restablecerOrden: "Reset to original order",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Financial health",
  desc: {
    accounts: "Your accounts and their balances.",
    health: "A 0–100 score of how you’re doing, and what to improve.",
    tendencias: "Charts of your balance, income and expenses over time.",
    distribucion: "Where your money goes: by category, tag and need.",
    planificacion: "Your budgets and upcoming planned payments.",
    latestRecords: "The latest things you recorded.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trends",
  distribucion: "Distribution",
  planificacion: "Planning",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top Categories",
  subcategorias: "Top Subcategories",
  necesidades: "Needs",
  etiquetas: "Tags",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Scheduled Payments",
  presupuestos: "Budgets",
  /** `accessibility.filters`. */
  filtros: "Filters",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "No data yet for this period",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Start by logging your first move",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Once you log your money moves in the app, you'll see how your balance is doing, where you spend and what's coming up here.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "In Trends and Distribution, a currency picks the accounts held in it.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Your spending this month",
    dondeGastas: "Where you spend",
    conQueCuenta: "Which account",
    esteMes: "This month",
    compras: (n: number, parte: string) => (n === 1 ? `1 purchase · ${parte} of spending` : `${n} purchases · ${parte} of spending`),
    otros: (n: number, monto: string) => (n === 1 ? `And 1 more merchant · ${monto}` : `And ${n} more merchants · ${monto}`),
    sinComercio: (monto: string) => `No description · ${monto}`,
    otrasCuentas: (n: number) => `${n} others`,
    vacioTitulo: "No spending this month yet",
    vacioComercios: "When you log purchases, you'll see where you spend the most.",
    vacioCuentas: "You'll see which account or card your spending comes from.",
  },
};

const DE: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Panel einrichten",
  configurarPie: "Blende Bereiche aus, die du nicht brauchst. Du kannst sie jederzeit wieder aktivieren.",
  restablecerOrden: "Ursprüngliche Reihenfolge wiederherstellen",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Finanzielle Gesundheit",
  desc: {
    accounts: "Deine Konten mit ihrem Saldo.",
    health: "Eine Note von 0 bis 100, wie es läuft, und was du verbessern kannst.",
    tendencias: "Diagramme zu Saldo, Einnahmen und Ausgaben im Zeitverlauf.",
    distribucion: "Wohin dein Geld geht: nach Kategorie, Tag und Bedarf.",
    planificacion: "Deine Budgets und die nächsten geplanten Zahlungen.",
    latestRecords: "Was du zuletzt erfasst hast.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trends",
  distribucion: "Verteilung",
  planificacion: "Planung",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top Kategorien",
  subcategorias: "Top Unterkategorien",
  necesidades: "Bedürfnisse",
  etiquetas: "Etiketten",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Geplante Zahlungen",
  presupuestos: "Budgets",
  /** `accessibility.filters`. */
  filtros: "Filter",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Keine Daten für diesen Zeitraum",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Starte mit deinem ersten Eintrag",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Sobald du deine Bewegungen in der App erfasst, siehst du hier, wie sich dein Saldo entwickelt, wofür du ausgibst und was ansteht.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "In Trends und Verteilung wählt eine Währung die Konten in dieser Währung.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Deine Ausgaben im Monat",
    dondeGastas: "Wo du ausgibst",
    conQueCuenta: "Mit welchem Konto",
    esteMes: "Dieser Monat",
    compras: (n: number, parte: string) => (n === 1 ? `1 Kauf · ${parte} der Ausgaben` : `${n} Käufe · ${parte} der Ausgaben`),
    otros: (n: number, monto: string) => (n === 1 ? `Und 1 weiterer Händler · ${monto}` : `Und ${n} weitere Händler · ${monto}`),
    sinComercio: (monto: string) => `Ohne Beschreibung · ${monto}`,
    otrasCuentas: (n: number) => `${n} weitere`,
    vacioTitulo: "Noch keine Ausgaben in diesem Monat",
    vacioComercios: "Wenn du Käufe erfasst, siehst du hier, wo du am meisten ausgibst.",
    vacioCuentas: "Hier siehst du, von welchem Konto oder welcher Karte deine Ausgaben kommen.",
  },
};

const FR: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configurer le Panel",
  configurarPie: "Masque les sections dont tu n'as pas besoin. Tu peux les réactiver à tout moment.",
  restablecerOrden: "Rétablir l’ordre d’origine",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Santé financière",
  desc: {
    accounts: "Tes comptes et leur solde.",
    health: "Une note de 0 à 100 sur où tu en es, et quoi améliorer.",
    tendencias: "Graphiques de ton solde, revenus et dépenses dans le temps.",
    distribucion: "Où va ton argent : par catégorie, étiquette et besoin.",
    planificacion: "Tes budgets et les prochains paiements planifiés.",
    latestRecords: "Tes derniers enregistrements.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendances",
  distribucion: "Distribution",
  planificacion: "Planification",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top catégories",
  subcategorias: "Top sous-catégories",
  necesidades: "Besoins",
  etiquetas: "Étiquettes",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Paiements planifiés",
  presupuestos: "Budgets",
  /** `accessibility.filters`. */
  filtros: "Filtres",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Aucune donnée pour cette période",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Commence par noter ton premier enregistrement",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Quand tu enregistreras tes mouvements dans l'app, tu verras ici l'évolution de ton solde, où tu dépenses et ce qui arrive.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "Dans Tendances et Répartition, une devise choisit les comptes tenus dans cette devise.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Tes dépenses du mois",
    dondeGastas: "Où tu dépenses",
    conQueCuenta: "Avec quel compte",
    esteMes: "Ce mois-ci",
    compras: (n: number, parte: string) => (n === 1 ? `1 achat · ${parte} des dépenses` : `${n} achats · ${parte} des dépenses`),
    otros: (n: number, monto: string) => (n === 1 ? `Et 1 autre commerçant · ${monto}` : `Et ${n} autres commerçants · ${monto}`),
    sinComercio: (monto: string) => `Sans description · ${monto}`,
    otrasCuentas: (n: number) => `${n} autres`,
    vacioTitulo: "Pas encore de dépenses ce mois-ci",
    vacioComercios: "Quand tu saisiras des achats, tu verras ici où tu dépenses le plus.",
    vacioCuentas: "Tu verras ici de quel compte ou de quelle carte viennent tes dépenses.",
  },
};

const IT: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configura il Panel",
  configurarPie: "Nascondi le sezioni che non ti servono. Puoi riattivarle in qualsiasi momento.",
  restablecerOrden: "Ripristina l’ordine originale",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Salute finanziaria",
  desc: {
    accounts: "I tuoi conti con il loro saldo.",
    health: "Un voto da 0 a 100 su come stai andando, e cosa migliorare.",
    tendencias: "Grafici di saldo, entrate e spese nel tempo.",
    distribucion: "Dove vanno i tuoi soldi: per categoria, etichetta e necessità.",
    planificacion: "I tuoi budget e i prossimi pagamenti pianificati.",
    latestRecords: "Le ultime cose che hai registrato.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendenze",
  distribucion: "Distribuzione",
  planificacion: "Pianificazione",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top categorie",
  subcategorias: "Top sottocategorie",
  necesidades: "Necessità",
  etiquetas: "Etichette",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Pagamenti pianificati",
  presupuestos: "Budget",
  /** `accessibility.filters`. */
  filtros: "Filtri",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Nessun dato per questo periodo",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Inizia registrando la tua prima voce",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Quando registrerai i tuoi movimenti nell'app, qui vedrai come va il tuo saldo, dove spendi e cosa ti aspetta.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "In Tendenze e Distribuzione, una valuta sceglie i conti in quella valuta.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "La tua spesa del mese",
    dondeGastas: "Dove spendi",
    conQueCuenta: "Con quale conto",
    esteMes: "Questo mese",
    compras: (n: number, parte: string) => (n === 1 ? `1 acquisto · ${parte} della spesa` : `${n} acquisti · ${parte} della spesa`),
    otros: (n: number, monto: string) => (n === 1 ? `E 1 altro esercente · ${monto}` : `E altri ${n} esercenti · ${monto}`),
    sinComercio: (monto: string) => `Senza descrizione · ${monto}`,
    otrasCuentas: (n: number) => `Altri ${n}`,
    vacioTitulo: "Ancora nessuna spesa questo mese",
    vacioComercios: "Quando registri acquisti, qui vedrai dove spendi di più.",
    vacioCuentas: "Qui vedrai da quale conto o carta arriva la tua spesa.",
  },
};

const JA: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "パネル設定",
  configurarPie: "必要のないセクションを非表示にできます。いつでも元に戻せます。",
  restablecerOrden: "元の順番に戻す",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "金融の健全性",
  desc: {
    accounts: "口座とその残高。",
    health: "0〜100の家計スコアと改善のヒント。",
    tendencias: "残高・収入・支出の推移グラフ。",
    distribucion: "お金の行き先：カテゴリ・タグ・必要度別。",
    planificacion: "予算と今後の予定支払い。",
    latestRecords: "最近の記録。",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "推移",
  distribucion: "内訳",
  planificacion: "計画",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "トップカテゴリー",
  subcategorias: "トップサブカテゴリー",
  necesidades: "必要度",
  etiquetas: "タグ",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "予定支払い",
  presupuestos: "予算",
  /** `accessibility.filters`. */
  filtros: "フィルター",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "この期間のデータはまだありません",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "最初の記録から始めてみましょう",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "アプリで記録すると、ここに残高の推移、支出先、これからの予定が表示されます。",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "推移と内訳では、通貨を選ぶとその通貨の口座が選ばれます。",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "今月の支出",
    dondeGastas: "どこで使っているか",
    conQueCuenta: "どの口座で",
    esteMes: "今月",
    compras: (n: number, parte: string) => (n === 1 ? `1回の購入 · 支出の${parte}` : `${n}回の購入 · 支出の${parte}`),
    otros: (n: number, monto: string) => (n === 1 ? `ほか1店舗 · ${monto}` : `ほか${n}店舗 · ${monto}`),
    sinComercio: (monto: string) => `説明なし · ${monto}`,
    otrasCuentas: (n: number) => `ほか${n}件`,
    vacioTitulo: "今月の支出はまだありません",
    vacioComercios: "購入を記録すると、どこで一番使っているかがここに表示されます。",
    vacioCuentas: "どの口座やカードから支出しているかがここに表示されます。",
  },
};

const NL: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Panel instellen",
  configurarPie: "Verberg de secties die je niet nodig hebt. Je kunt ze altijd weer aanzetten.",
  restablecerOrden: "Terug naar oorspronkelijke volgorde",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Financiële gezondheid",
  desc: {
    accounts: "Je rekeningen met hun saldo.",
    health: "Een score van 0 tot 100 voor hoe het gaat, en wat beter kan.",
    tendencias: "Grafieken van je saldo, inkomsten en uitgaven door de tijd.",
    distribucion: "Waar je geld heen gaat: per categorie, label en behoefte.",
    planificacion: "Je budgetten en de komende geplande betalingen.",
    latestRecords: "Wat je het laatst hebt vastgelegd.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trends",
  distribucion: "Verdeling",
  planificacion: "Planning",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Topcategorieën",
  subcategorias: "Topsubcategorieën",
  necesidades: "Behoeften",
  etiquetas: "Labels",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Geplande betalingen",
  presupuestos: "Budgetten",
  /** `accessibility.filters`. */
  filtros: "Filters",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Nog geen gegevens voor deze periode",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Begin met je eerste boeking",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Zodra je je bewegingen in de app vastlegt, zie je hier hoe je saldo ervoor staat, waar je geld aan uitgeeft en wat eraan komt.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "In Trends en Verdeling kiest een valuta de rekeningen in die valuta.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Je uitgaven deze maand",
    dondeGastas: "Waar je uitgeeft",
    conQueCuenta: "Met welke rekening",
    esteMes: "Deze maand",
    compras: (n: number, parte: string) => (n === 1 ? `1 aankoop · ${parte} van de uitgaven` : `${n} aankopen · ${parte} van de uitgaven`),
    otros: (n: number, monto: string) => (n === 1 ? `En nog 1 winkel · ${monto}` : `En nog ${n} winkels · ${monto}`),
    sinComercio: (monto: string) => `Zonder omschrijving · ${monto}`,
    otrasCuentas: (n: number) => `Nog ${n}`,
    vacioTitulo: "Nog geen uitgaven deze maand",
    vacioComercios: "Als je aankopen invoert, zie je hier waar je het meest uitgeeft.",
    vacioCuentas: "Hier zie je van welke rekening of kaart je uitgaven komen.",
  },
};

const PL: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Konfiguracja Panelu",
  configurarPie: "Ukryj sekcje, których nie potrzebujesz. Możesz je włączyć ponownie w każdej chwili.",
  restablecerOrden: "Przywróć pierwotną kolejność",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Kondycja finansowa",
  desc: {
    accounts: "Twoje konta i ich salda.",
    health: "Ocena od 0 do 100, jak ci idzie, i co poprawić.",
    tendencias: "Wykresy salda, wpływów i wydatków w czasie.",
    distribucion: "Na co idą pieniądze: według kategorii, tagu i potrzeby.",
    planificacion: "Twoje budżety i najbliższe zaplanowane płatności.",
    latestRecords: "Ostatnio zapisane pozycje.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trendy",
  distribucion: "Rozkład",
  planificacion: "Planowanie",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top kategorie",
  subcategorias: "Top podkategorie",
  necesidades: "Potrzeby",
  etiquetas: "Etykiety",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Zaplanowane płatności",
  presupuestos: "Budżety",
  /** `accessibility.filters`. */
  filtros: "Filtry",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Brak danych za ten okres",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Zacznij od pierwszego wpisu",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Gdy zapiszesz swoje ruchy w aplikacji, zobaczysz tu, jak zmienia się saldo, na co wydajesz i co cię czeka.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "W Trendach i Podziale waluta wybiera konta prowadzone w tej walucie.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Twoje wydatki w tym miesiącu",
    dondeGastas: "Gdzie wydajesz",
    conQueCuenta: "Którym kontem",
    esteMes: "Ten miesiąc",
    compras: (n: number, parte: string) => (n === 1 ? `1 zakup · ${parte} wydatków` : `Zakupy: ${n} · ${parte} wydatków`),
    otros: (n: number, monto: string) => (n === 1 ? `I 1 inny sklep · ${monto}` : `I inne sklepy (${n}) · ${monto}`),
    sinComercio: (monto: string) => `Bez opisu · ${monto}`,
    otrasCuentas: (n: number) => `Inne: ${n}`,
    vacioTitulo: "W tym miesiącu nie ma jeszcze wydatków",
    vacioComercios: "Gdy dodasz zakupy, zobaczysz tu, gdzie wydajesz najwięcej.",
    vacioCuentas: "Tu zobaczysz, z którego konta lub karty pochodzą Twoje wydatki.",
  },
};

const PT_BR: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configurar Painel",
  configurarPie: "Oculte as seções que você não precisa ver. Você pode reativá-las quando quiser.",
  restablecerOrden: "Restaurar a ordem original",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Saúde financeira",
  desc: {
    accounts: "Suas contas com o saldo de cada uma.",
    health: "Uma nota de 0 a 100 de como você está, e o que melhorar.",
    tendencias: "Gráficos do seu saldo, receitas e despesas ao longo do tempo.",
    distribucion: "Para onde vai seu dinheiro: por categoria, etiqueta e necessidade.",
    planificacion: "Seus orçamentos e os próximos pagamentos planejados.",
    latestRecords: "O que você registrou por último.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendências",
  distribucion: "Distribuição",
  planificacion: "Planejamento",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top categorias",
  subcategorias: "Top subcategorias",
  necesidades: "Necessidades",
  etiquetas: "Etiquetas",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Pagamentos agendados",
  presupuestos: "Orçamentos",
  /** `accessibility.filters`. */
  filtros: "Filtros",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Sem dados para este período",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Comece com seu primeiro registro",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Quando você registrar seus movimentos no app, verá aqui como vai seu saldo, onde você gasta e o que vem por aí.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "Em Tendências e Distribuição, uma moeda escolhe as contas nessa moeda.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "Seu gasto do mês",
    dondeGastas: "Onde você gasta",
    conQueCuenta: "Com qual conta",
    esteMes: "Este mês",
    compras: (n: number, parte: string) => (n === 1 ? `1 compra · ${parte} do gasto` : `${n} compras · ${parte} do gasto`),
    otros: (n: number, monto: string) => (n === 1 ? `E outro estabelecimento · ${monto}` : `E outros ${n} estabelecimentos · ${monto}`),
    sinComercio: (monto: string) => `Sem descrição · ${monto}`,
    otrasCuentas: (n: number) => `Outras ${n}`,
    vacioTitulo: "Ainda não há gastos este mês",
    vacioComercios: "Quando registrar compras, verá aqui onde gasta mais.",
    vacioCuentas: "Aqui verá de qual conta ou cartão sai o seu gasto.",
  },
};

const PT_PT: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "Configurar Painel",
  configurarPie: "Oculta as secções que não precisas de ver. Podes reativá-las quando quiseres.",
  restablecerOrden: "Repor a ordem original",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "Saúde financeira",
  desc: {
    accounts: "As tuas contas com o saldo de cada uma.",
    health: "Uma nota de 0 a 100 de como estás, e o que melhorar.",
    tendencias: "Gráficos do teu saldo, receitas e despesas ao longo do tempo.",
    distribucion: "Para onde vai o teu dinheiro: por categoria, etiqueta e necessidade.",
    planificacion: "Os teus orçamentos e os próximos pagamentos planeados.",
    latestRecords: "O que registaste por último.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendências",
  distribucion: "Distribuição",
  planificacion: "Planeamento",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "Top categorias",
  subcategorias: "Top subcategorias",
  necesidades: "Necessidades",
  etiquetas: "Etiquetas",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "Pagamentos agendados",
  presupuestos: "Orçamentos",
  /** `accessibility.filters`. */
  filtros: "Filtros",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "Sem dados para este período",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "Começa pelo teu primeiro registo",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "Quando registares os teus movimentos na app, vais ver aqui como está o teu saldo, onde gastas e o que vem a seguir.",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "Em Tendências e Distribuição, uma moeda escolhe as contas nessa moeda.",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "O teu gasto do mês",
    dondeGastas: "Onde gastas",
    conQueCuenta: "Com que conta",
    esteMes: "Este mês",
    compras: (n: number, parte: string) => (n === 1 ? `1 compra · ${parte} do gasto` : `${n} compras · ${parte} do gasto`),
    otros: (n: number, monto: string) => (n === 1 ? `E outro comerciante · ${monto}` : `E outros ${n} comerciantes · ${monto}`),
    sinComercio: (monto: string) => `Sem descrição · ${monto}`,
    otrasCuentas: (n: number) => `Outras ${n}`,
    vacioTitulo: "Ainda não há gastos este mês",
    vacioComercios: "Quando registares compras, vais ver aqui onde gastas mais.",
    vacioCuentas: "Aqui vais ver de que conta ou cartão sai o teu gasto.",
  },
};

const ZH: Textos = {
  /** `panel.sectionsConfig.title`, `.footer`, `.resetOrder` (paridad 7/9: «Configurar Panel» desde la web). */
  configurar: "配置面板",
  configurarPie: "隐藏你不需要的版块。你随时可以重新打开它们。",
  restablecerOrden: "恢复原始顺序",
  /** `panel.section.health` y `panel.sectionsConfig.desc.*`. */
  salud: "财务健康",
  desc: {
    accounts: "你的账户及其余额。",
    health: "0–100 分的财务评分，以及可以改进的地方。",
    tendencias: "余额、收入和支出随时间变化的图表。",
    distribucion: "钱花在哪：按类别、标签和需求。",
    planificacion: "你的预算和即将到来的计划付款。",
    latestRecords: "你最近记的账。",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "趋势",
  distribucion: "分布",
  planificacion: "计划",
  /** `widgetType.topSpending`, `.topSubcategories`, `.expensesByNeed`, `.expensesByTag`. */
  categorias: "热门类别",
  subcategorias: "热门子类别",
  necesidades: "需求",
  etiquetas: "标签",
  /** `widgetType.scheduledPayments`, `.budgets`. */
  pagos: "计划付款",
  presupuestos: "预算",
  /** `accessibility.filters`. */
  filtros: "筛选",
  /** `widget.noDataForPeriod`: una tarjeta sin nada en el período. */
  sinDatos: "本时间段还没有数据",
  /** `panel.health.total.headline.empty`: el Panel de una cuenta sin registros. */
  vacioTitulo: "从记录第一笔开始吧",
  /** Solo de la web: la app enseña sus tarjetas en blanco; aquí se explica por qué no salen. */
  vacioCuerpo: "在 App 中记录收支后，这里会显示余额走势、钱花在哪里以及即将到来的款项。",
  /** Solo de la web: Estadísticas no filtra por moneda, así que el Panel la traduce a cuentas. */
  divisaNota: "在趋势和分布中，选择币种即选择该币种的账户。",
  /** `cuentas24.gasto.*` (Cuentas24.strings): «Tu gasto del mes». */
  gasto: {
    titulo: "本月支出",
    dondeGastas: "钱花在哪",
    conQueCuenta: "用哪个账户",
    esteMes: "本月",
    compras: (n: number, parte: string) => (n === 1 ? `1 次购买 · 占支出 ${parte}` : `${n} 次购买 · 占支出 ${parte}`),
    otros: (n: number, monto: string) => (n === 1 ? `另有 1 个商家 · ${monto}` : `另有 ${n} 个商家 · ${monto}`),
    sinComercio: (monto: string) => `无描述 · ${monto}`,
    otrasCuentas: (n: number) => `其他 ${n} 个`,
    vacioTitulo: "本月还没有支出",
    vacioComercios: "记录购买后，这里会显示你在哪里花得最多。",
    vacioCuentas: "这里会显示你的支出来自哪个账户或卡。",
  },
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

export const tPanel = deArea(TEXTOS);
