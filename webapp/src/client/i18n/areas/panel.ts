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
    tools: "El tipo de cambio de tus monedas.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendencias",
  distribucion: "Distribución",
  planificacion: "Planificación",
  /** `panel.section.tools`. */
  herramientas: "Herramientas",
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
  /** Solo de la web, de la maqueta aprobada (28-dic-2026): el gasto del período contra el anterior. `c` es uno de los cuatro de abajo; entre `**`, en negrita. */
  contra: {
    menos: (m: string, c: string) => `**${m} menos** que ${c}`,
    mas: (m: string, c: string) => `**${m} más** que ${c}`,
    igual: (c: string) => `Igual que ${c}`,
    enMesHoy: (mes: string) => `en ${mes} a esta altura`,
    enMes: (mes: string) => `en ${mes}`,
    antesHoy: "en el período anterior a esta altura",
    antes: "en el período anterior",
  },
  /** `panel.monthStart.*`: los días 1 y 2 de «Este mes», debajo de la cifra. */
  inicioDeMes: { dia: (n: number, de: number) => `Día ${n} de ${de}`, ultimos30: "Ver últimos 30 días", ver: (mes: string) => `Ver ${mes}` },
  /** `panel.accounts.card.spentInPeriod` y `statistics.vsPreviousPeriod`: las cuentas y la cifra en «Solo gastos». */
  gastadoEn: (periodo: string) => `Gastado · ${periodo}`,
  contraAnterior: "vs período anterior",
  /** Solo de la web: en «Configurar Panel», en qué columna sale cada sección. */
  columna: { izquierda: "Columna izquierda", derecha: "Columna derecha" },
  /** Solo de la web, de la maqueta: lo que espera en la Bandeja y los próximos pagos. */
  porRevisar: "Por revisar",
  loQueViene: "Lo que viene",
  /** Solo de la web, de la maqueta: el Panel de una cuenta sin registros. */
  nuevo: {
    hola: "¡Hola! Soy Yala IA.",
    texto: "Con tu primer registro te empiezo a mostrar en qué se va tu dinero.",
    cuenta: { titulo: "Crea una cuenta", texto: "Con tus cuentas sé de dónde sale cada gasto.", boton: "Crear cuenta" },
    registro: { titulo: "Registra un gasto", texto: "Con cada registro te muestro en qué se va tu dinero.", boton: "Registrar" },
    importar: { titulo: "Trae lo que ya tienes", texto: "Sube un Excel o el estado de cuenta de tu banco.", boton: "Importar" },
  },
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
    tools: "El tipo de cambio de tus monedas.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendencias",
  distribucion: "Distribución",
  planificacion: "Planificación",
  /** `panel.section.tools`. */
  herramientas: "Herramientas",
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
  contra: {
    menos: (m: string, c: string) => `**${m} menos** que ${c}`,
    mas: (m: string, c: string) => `**${m} más** que ${c}`,
    igual: (c: string) => `Igual que ${c}`,
    enMesHoy: (mes: string) => `en ${mes} a esta altura`,
    enMes: (mes: string) => `en ${mes}`,
    antesHoy: "en el período anterior a esta altura",
    antes: "en el período anterior",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Día ${n} de ${de}`, ultimos30: "Ver últimos 30 días", ver: (mes: string) => `Ver ${mes}` },
  gastadoEn: (periodo: string) => `Gastado · ${periodo}`,
  contraAnterior: "vs período anterior",
  columna: { izquierda: "Columna izquierda", derecha: "Columna derecha" },
  porRevisar: "Por revisar",
  loQueViene: "Lo que viene",
  nuevo: {
    hola: "¡Hola! Soy Yala IA.",
    texto: "Con tu primer registro te empiezo a mostrar en qué se va tu plata.",
    cuenta: { titulo: "Creá una cuenta", texto: "Con tus cuentas sé de dónde sale cada gasto.", boton: "Crear cuenta" },
    registro: { titulo: "Registrá un gasto", texto: "Con cada registro te muestro en qué se va tu plata.", boton: "Registrar" },
    importar: { titulo: "Traé lo que ya tenés", texto: "Subí un Excel o el resumen de tu banco.", boton: "Importar" },
  },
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
    tools: "El tipo de cambio de tus monedas.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendencias",
  distribucion: "Distribución",
  planificacion: "Planificación",
  /** `panel.section.tools`. */
  herramientas: "Herramientas",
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
  contra: {
    menos: (m: string, c: string) => `**${m} menos** que ${c}`,
    mas: (m: string, c: string) => `**${m} más** que ${c}`,
    igual: (c: string) => `Igual que ${c}`,
    enMesHoy: (mes: string) => `en ${mes} a estas alturas`,
    enMes: (mes: string) => `en ${mes}`,
    antesHoy: "en el período anterior a estas alturas",
    antes: "en el período anterior",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Día ${n} de ${de}`, ultimos30: "Ver últimos 30 días", ver: (mes: string) => `Ver ${mes}` },
  gastadoEn: (periodo: string) => `Gastado · ${periodo}`,
  contraAnterior: "vs período anterior",
  columna: { izquierda: "Columna izquierda", derecha: "Columna derecha" },
  porRevisar: "Por revisar",
  loQueViene: "Lo que viene",
  nuevo: {
    hola: "¡Hola! Soy Yala IA.",
    texto: "Con tu primer registro te empiezo a mostrar en qué se va tu dinero.",
    cuenta: { titulo: "Crea una cuenta", texto: "Con tus cuentas sé de dónde sale cada gasto.", boton: "Crear cuenta" },
    registro: { titulo: "Registra un gasto", texto: "Con cada registro te muestro en qué se va tu dinero.", boton: "Registrar" },
    importar: { titulo: "Trae lo que ya tienes", texto: "Sube un Excel o el extracto de tu banco.", boton: "Importar" },
  },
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
    tools: "The exchange rate of your currencies.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trends",
  distribucion: "Distribution",
  planificacion: "Planning",
  /** `panel.section.tools`. */
  herramientas: "Tools",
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
  contra: {
    menos: (m: string, c: string) => `**${m} less** than ${c}`,
    mas: (m: string, c: string) => `**${m} more** than ${c}`,
    igual: (c: string) => `Same as ${c}`,
    enMesHoy: (mes: string) => `in ${mes} at this point`,
    enMes: (mes: string) => `in ${mes}`,
    antesHoy: "in the previous period at this point",
    antes: "in the previous period",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Day ${n} of ${de}`, ultimos30: "See last 30 days", ver: (mes: string) => `See ${mes}` },
  gastadoEn: (periodo: string) => `Spent · ${periodo}`,
  contraAnterior: "vs previous period",
  columna: { izquierda: "Left column", derecha: "Right column" },
  porRevisar: "To review",
  loQueViene: "Coming up",
  nuevo: {
    hola: "Hi! I'm Yala AI.",
    texto: "Once you log your first record, I'll start showing you where your money goes.",
    cuenta: { titulo: "Create an account", texto: "With your accounts I know where each expense comes from.", boton: "Create account" },
    registro: { titulo: "Log an expense", texto: "With each record I'll show you where your money goes.", boton: "Log" },
    importar: { titulo: "Bring what you already have", texto: "Upload an Excel file or your bank statement.", boton: "Import" },
  },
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
    tools: "Der Wechselkurs deiner Währungen.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trends",
  distribucion: "Verteilung",
  planificacion: "Planung",
  /** `panel.section.tools`. */
  herramientas: "Werkzeuge",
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
  contra: {
    menos: (m: string, c: string) => `**${m} weniger** als ${c}`,
    mas: (m: string, c: string) => `**${m} mehr** als ${c}`,
    igual: (c: string) => `Genauso viel wie ${c}`,
    enMesHoy: (mes: string) => `im ${mes} zum gleichen Zeitpunkt`,
    enMes: (mes: string) => `im ${mes}`,
    antesHoy: "im vorherigen Zeitraum bis zu diesem Punkt",
    antes: "im vorherigen Zeitraum",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Tag ${n} von ${de}`, ultimos30: "Letzte 30 Tage ansehen", ver: (mes: string) => `${mes} ansehen` },
  gastadoEn: (periodo: string) => `Ausgegeben · ${periodo}`,
  contraAnterior: "vs vorheriger Zeitraum",
  columna: { izquierda: "Linke Spalte", derecha: "Rechte Spalte" },
  porRevisar: "Zu prüfen",
  loQueViene: "Was ansteht",
  nuevo: {
    hola: "Hallo! Ich bin Yala KI.",
    texto: "Mit deinem ersten Eintrag zeige ich dir, wohin dein Geld geht.",
    cuenta: { titulo: "Konto anlegen", texto: "Mit deinen Konten weiß ich, woher jede Ausgabe kommt.", boton: "Konto erstellen" },
    registro: { titulo: "Ausgabe erfassen", texto: "Mit jedem Eintrag zeige ich dir, wohin dein Geld geht.", boton: "Erfassen" },
    importar: { titulo: "Bring mit, was du schon hast", texto: "Lade eine Excel-Datei oder deinen Kontoauszug hoch.", boton: "Importieren" },
  },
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
    tools: "Le taux de change de tes devises.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendances",
  distribucion: "Distribution",
  planificacion: "Planification",
  /** `panel.section.tools`. */
  herramientas: "Outils",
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
  contra: {
    menos: (m: string, c: string) => `**${m} de moins** qu’${c}`,
    mas: (m: string, c: string) => `**${m} de plus** qu’${c}`,
    igual: (c: string) => `Autant qu’${c}`,
    enMesHoy: (mes: string) => `en ${mes} au même stade`,
    enMes: (mes: string) => `en ${mes}`,
    antesHoy: "au même stade de la période précédente",
    antes: "à la période précédente",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Jour ${n} sur ${de}`, ultimos30: "Voir les 30 derniers jours", ver: (mes: string) => `Voir ${mes}` },
  gastadoEn: (periodo: string) => `Dépensé · ${periodo}`,
  contraAnterior: "vs période précédente",
  columna: { izquierda: "Colonne de gauche", derecha: "Colonne de droite" },
  porRevisar: "À vérifier",
  loQueViene: "À venir",
  nuevo: {
    hola: "Salut ! Je suis Yala IA.",
    texto: "Dès ton premier enregistrement, je te montre où part ton argent.",
    cuenta: { titulo: "Crée un compte", texto: "Avec tes comptes, je sais d’où vient chaque dépense.", boton: "Créer un compte" },
    registro: { titulo: "Note une dépense", texto: "À chaque enregistrement, je te montre où part ton argent.", boton: "Noter" },
    importar: { titulo: "Apporte ce que tu as déjà", texto: "Importe un fichier Excel ou ton relevé bancaire.", boton: "Importer" },
  },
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
    tools: "Il tasso di cambio delle tue valute.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendenze",
  distribucion: "Distribuzione",
  planificacion: "Pianificazione",
  /** `panel.section.tools`. */
  herramientas: "Strumenti",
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
  contra: {
    menos: (m: string, c: string) => `**${m} in meno** rispetto ${c}`,
    mas: (m: string, c: string) => `**${m} in più** rispetto ${c}`,
    igual: (c: string) => `Uguale ${c}`,
    enMesHoy: (mes: string) => `a ${mes} a questo punto`,
    enMes: (mes: string) => `a ${mes}`,
    antesHoy: "al periodo precedente a questo punto",
    antes: "al periodo precedente",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Giorno ${n} di ${de}`, ultimos30: "Vedi ultimi 30 giorni", ver: (mes: string) => `Vedi ${mes}` },
  gastadoEn: (periodo: string) => `Speso · ${periodo}`,
  contraAnterior: "vs periodo precedente",
  columna: { izquierda: "Colonna di sinistra", derecha: "Colonna di destra" },
  porRevisar: "Da controllare",
  loQueViene: "In arrivo",
  nuevo: {
    hola: "Ciao! Sono Yala IA.",
    texto: "Con la tua prima registrazione inizio a mostrarti dove vanno i tuoi soldi.",
    cuenta: { titulo: "Crea un conto", texto: "Con i tuoi conti so da dove esce ogni spesa.", boton: "Crea conto" },
    registro: { titulo: "Registra una spesa", texto: "Con ogni registrazione ti mostro dove vanno i tuoi soldi.", boton: "Registra" },
    importar: { titulo: "Porta quello che hai già", texto: "Carica un file Excel o l’estratto conto della tua banca.", boton: "Importa" },
  },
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
    tools: "通貨の為替レート。",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "推移",
  distribucion: "内訳",
  planificacion: "計画",
  /** `panel.section.tools`. */
  herramientas: "ツール",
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
  contra: {
    menos: (m: string, c: string) => `${c}より**${m}少ない**`,
    mas: (m: string, c: string) => `${c}より**${m}多い**`,
    igual: (c: string) => `${c}と同じ`,
    enMesHoy: (mes: string) => `${mes}の同じ時点`,
    enMes: (mes: string) => `${mes}`,
    antesHoy: "前の期間の同じ時点",
    antes: "前の期間",
  },
  inicioDeMes: { dia: (n: number, de: number) => `${de}日中${n}日目`, ultimos30: "過去30日間を見る", ver: (mes: string) => `${mes}を見る` },
  gastadoEn: (periodo: string) => `支出 · ${periodo}`,
  contraAnterior: "前期間と比較",
  columna: { izquierda: "左の列", derecha: "右の列" },
  porRevisar: "確認待ち",
  loQueViene: "これからの予定",
  nuevo: {
    hola: "こんにちは！Yala AIです。",
    texto: "最初の記録をつけると、お金の使い道をお見せします。",
    cuenta: { titulo: "口座を作成", texto: "口座があれば、どこから支払ったかがわかります。", boton: "口座を作成" },
    registro: { titulo: "支出を記録", texto: "記録するたびに、お金の使い道をお見せします。", boton: "記録する" },
    importar: { titulo: "すでにあるデータを取り込む", texto: "Excelファイルや銀行の明細をアップロードできます。", boton: "インポート" },
  },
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
    tools: "De wisselkoers van je valuta.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trends",
  distribucion: "Verdeling",
  planificacion: "Planning",
  /** `panel.section.tools`. */
  herramientas: "Hulpmiddelen",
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
  contra: {
    menos: (m: string, c: string) => `**${m} minder** dan ${c}`,
    mas: (m: string, c: string) => `**${m} meer** dan ${c}`,
    igual: (c: string) => `Evenveel als ${c}`,
    enMesHoy: (mes: string) => `in ${mes} op dit punt`,
    enMes: (mes: string) => `in ${mes}`,
    antesHoy: "in de vorige periode op dit punt",
    antes: "in de vorige periode",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Dag ${n} van ${de}`, ultimos30: "Bekijk laatste 30 dagen", ver: (mes: string) => `Bekijk ${mes}` },
  gastadoEn: (periodo: string) => `Uitgegeven · ${periodo}`,
  contraAnterior: "vs vorige periode",
  columna: { izquierda: "Linkerkolom", derecha: "Rechterkolom" },
  porRevisar: "Te controleren",
  loQueViene: "Wat eraan komt",
  nuevo: {
    hola: "Hoi! Ik ben Yala AI.",
    texto: "Vanaf je eerste boeking laat ik je zien waar je geld naartoe gaat.",
    cuenta: { titulo: "Maak een rekening aan", texto: "Met je rekeningen weet ik waar elke uitgave vandaan komt.", boton: "Rekening aanmaken" },
    registro: { titulo: "Boek een uitgave", texto: "Met elke boeking laat ik je zien waar je geld naartoe gaat.", boton: "Boeken" },
    importar: { titulo: "Neem mee wat je al hebt", texto: "Upload een Excel-bestand of je bankafschrift.", boton: "Importeren" },
  },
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
    tools: "Kurs wymiany twoich walut.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Trendy",
  distribucion: "Rozkład",
  planificacion: "Planowanie",
  /** `panel.section.tools`. */
  herramientas: "Narzędzia",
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
  contra: {
    menos: (m: string, c: string) => `**${m} mniej** niż ${c}`,
    mas: (m: string, c: string) => `**${m} więcej** niż ${c}`,
    igual: (c: string) => `Tyle samo co ${c}`,
    enMesHoy: () => "miesiąc wcześniej w tym samym momencie",
    enMes: () => "miesiąc wcześniej",
    antesHoy: "w poprzednim okresie w tym samym momencie",
    antes: "w poprzednim okresie",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Dzień ${n} z ${de}`, ultimos30: "Zobacz ostatnie 30 dni", ver: (mes: string) => `Zobacz: ${mes}` },
  gastadoEn: (periodo: string) => `Wydano · ${periodo}`,
  contraAnterior: "vs poprzedni okres",
  columna: { izquierda: "Lewa kolumna", derecha: "Prawa kolumna" },
  porRevisar: "Do sprawdzenia",
  loQueViene: "Co cię czeka",
  nuevo: {
    hola: "Cześć! Jestem Yala AI.",
    texto: "Od pierwszego wpisu pokażę ci, na co idą twoje pieniądze.",
    cuenta: { titulo: "Utwórz konto", texto: "Dzięki kontom wiem, skąd pochodzi każdy wydatek.", boton: "Utwórz konto" },
    registro: { titulo: "Dodaj wydatek", texto: "Z każdym wpisem pokazuję ci, na co idą twoje pieniądze.", boton: "Dodaj wpis" },
    importar: { titulo: "Przenieś to, co już masz", texto: "Prześlij plik Excel lub wyciąg z banku.", boton: "Importuj" },
  },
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
    tools: "A cotação das suas moedas.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendências",
  distribucion: "Distribuição",
  planificacion: "Planejamento",
  /** `panel.section.tools`. */
  herramientas: "Ferramentas",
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
  contra: {
    menos: (m: string, c: string) => `**${m} a menos** que ${c}`,
    mas: (m: string, c: string) => `**${m} a mais** que ${c}`,
    igual: (c: string) => `Igual a ${c}`,
    enMesHoy: (mes: string) => `em ${mes} até este ponto`,
    enMes: (mes: string) => `em ${mes}`,
    antesHoy: "no período anterior até este ponto",
    antes: "no período anterior",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Dia ${n} de ${de}`, ultimos30: "Ver últimos 30 dias", ver: (mes: string) => `Ver ${mes}` },
  gastadoEn: (periodo: string) => `Gasto · ${periodo}`,
  contraAnterior: "em relação ao período anterior",
  columna: { izquierda: "Coluna da esquerda", derecha: "Coluna da direita" },
  porRevisar: "Para revisar",
  loQueViene: "O que vem por aí",
  nuevo: {
    hola: "Oi! Eu sou a Yala IA.",
    texto: "Com seu primeiro registro, começo a mostrar para onde vai seu dinheiro.",
    cuenta: { titulo: "Crie uma conta", texto: "Com suas contas, sei de onde sai cada gasto.", boton: "Criar conta" },
    registro: { titulo: "Registre um gasto", texto: "A cada registro, mostro para onde vai seu dinheiro.", boton: "Registrar" },
    importar: { titulo: "Traga o que você já tem", texto: "Envie um Excel ou o extrato do seu banco.", boton: "Importar" },
  },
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
    tools: "A taxa de câmbio das tuas moedas.",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "Tendências",
  distribucion: "Distribuição",
  planificacion: "Planeamento",
  /** `panel.section.tools`. */
  herramientas: "Ferramentas",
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
  contra: {
    menos: (m: string, c: string) => `**${m} a menos** do que ${c}`,
    mas: (m: string, c: string) => `**${m} a mais** do que ${c}`,
    igual: (c: string) => `Igual a ${c}`,
    enMesHoy: (mes: string) => `em ${mes} por esta altura`,
    enMes: (mes: string) => `em ${mes}`,
    antesHoy: "no período anterior por esta altura",
    antes: "no período anterior",
  },
  inicioDeMes: { dia: (n: number, de: number) => `Dia ${n} de ${de}`, ultimos30: "Ver últimos 30 dias", ver: (mes: string) => `Ver ${mes}` },
  gastadoEn: (periodo: string) => `Gasto · ${periodo}`,
  contraAnterior: "em relação ao período anterior",
  columna: { izquierda: "Coluna da esquerda", derecha: "Coluna da direita" },
  porRevisar: "Por rever",
  loQueViene: "O que aí vem",
  nuevo: {
    hola: "Olá! Sou a Yala IA.",
    texto: "Com o teu primeiro registo, começo a mostrar-te para onde vai o teu dinheiro.",
    cuenta: { titulo: "Cria uma conta", texto: "Com as tuas contas, sei de onde sai cada despesa.", boton: "Criar conta" },
    registro: { titulo: "Regista uma despesa", texto: "A cada registo, mostro-te para onde vai o teu dinheiro.", boton: "Registar" },
    importar: { titulo: "Traz o que já tens", texto: "Envia um Excel ou o extrato do teu banco.", boton: "Importar" },
  },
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
    tools: "你的货币汇率。",
  },
  /** `panel.section.tendencias`, `.distribucion`, `.planificacion`. */
  tendencias: "趋势",
  distribucion: "分布",
  planificacion: "计划",
  /** `panel.section.tools`. */
  herramientas: "工具",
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
  contra: {
    menos: (m: string, c: string) => `比${c}**少 ${m}**`,
    mas: (m: string, c: string) => `比${c}**多 ${m}**`,
    igual: (c: string) => `和${c}一样`,
    enMesHoy: (mes: string) => `${mes}同期`,
    enMes: (mes: string) => `${mes}`,
    antesHoy: "上一期间同期",
    antes: "上一期间",
  },
  inicioDeMes: { dia: (n: number, de: number) => `第 ${n} 天，共 ${de} 天`, ultimos30: "查看最近 30 天", ver: (mes: string) => `查看${mes}` },
  gastadoEn: (periodo: string) => `支出 · ${periodo}`,
  contraAnterior: "对比上一时段",
  columna: { izquierda: "左栏", derecha: "右栏" },
  porRevisar: "待检查",
  loQueViene: "即将到来",
  nuevo: {
    hola: "你好！我是 Yala AI。",
    texto: "记下第一笔，我就开始告诉你钱花在哪里。",
    cuenta: { titulo: "创建账户", texto: "有了账户，我就知道每笔支出从哪里来。", boton: "创建账户" },
    registro: { titulo: "记一笔支出", texto: "每记一笔，我都会告诉你钱花在哪里。", boton: "记账" },
    importar: { titulo: "导入已有的数据", texto: "上传 Excel 文件或银行对账单。", boton: "导入" },
  },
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
