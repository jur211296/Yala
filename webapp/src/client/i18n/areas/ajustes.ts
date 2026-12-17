/**
 * Textos de Ajustes del lote 17 de la auditoría del 16-dic-2026: Yala Pro, Categorías y Etiquetas en lectura, Exportar,
 * la ayuda y «Más herramientas» de Más. Casi todos son los de la app (`Localizable.strings`); la clave va al lado. Son
 * nuevos `hasta`, `proNota` y `catalogoNota`. «Yala Pro» (`subscription.title`) es la marca y no se traduce: va en la
 * vista tal cual.
 *
 * Al final, dos cosas que dependen del idioma y no son textos: los enlaces de ayuda y la línea del plan. Viven aquí y no
 * en `ajustes/Listas.tsx` para poder probarlas sin pintar nada.
 */
import { locale, type Lang } from "../../i18n";
import type { PorIdioma } from "./comun";
import { deArea } from "./comun";

const ES = {
  /** `settings.organization`. */
  organizacion: "Organización",
  /** `uxpro.settings.free`. */
  gratis: "Gratis",
  /** `budgets.period.monthly` y `budgets.period.yearly`. */
  mensual: "Mensual",
  anual: "Anual",
  hasta: (fecha: string) => `hasta el ${fecha}`,
  proNota: "Tu plan se compra y se gestiona en el iPhone, en Ajustes › Yala Pro.",
  /** `settings.categories`, `settings.tags`. */
  categorias: "Categorías",
  etiquetas: "Etiquetas",
  /** `common.active`, `common.hidden`, `common.inactive`. */
  activas: "Activas",
  ocultas: "Ocultas",
  inactivas: "Inactivas",
  /** `settings.categoryHidden`. */
  oculta: "(oculta)",
  /** `empty.noCategories`, `empty.noTags`. */
  sinCategorias: "Aún no tienes categorías",
  sinEtiquetas: "Aún no tienes etiquetas",
  catalogoNota: "Se crean y se editan en el iPhone. Toca una para ver sus registros.",
  /** `inbox.viewInRecords`. */
  verEnRegistros: "Ver en registros",
  /** `settings.exportData`. */
  exportar: "Exportar datos",
  /** `settings.help`, `settings.faq`, `settings.whatsNew`, `settings.contact`. */
  ayuda: "¿Necesitas ayuda?",
  faq: "Preguntas frecuentes",
  novedades: "Novedades",
  contacto: "Contacta con nosotros",
  /** `settings.legal`, `settings.privacy`, `settings.terms`. */
  legal: "Legal",
  privacidad: "Política de privacidad",
  terminos: "Términos de uso",
  /** `more.toolsSection`. */
  masHerramientas: "Más herramientas",
};

type Textos = typeof ES;

const ES_AR: Textos = {
  ...ES,
  sinCategorias: "Aún no tenés categorías",
  sinEtiquetas: "Aún no tenés etiquetas",
  catalogoNota: "Se crean y se editan en el iPhone. Tocá una para ver sus registros.",
  ayuda: "¿Necesitás ayuda?",
};

const EN: Textos = {
  organizacion: "Organization",
  gratis: "Free",
  mensual: "Monthly",
  anual: "Yearly",
  hasta: (fecha) => `until ${fecha}`,
  proNota: "You buy and manage your plan on your iPhone, in Settings › Yala Pro.",
  categorias: "Categories",
  etiquetas: "Tags",
  activas: "Active",
  ocultas: "Hidden",
  inactivas: "Inactive",
  oculta: "(hidden)",
  sinCategorias: "You don't have any categories yet",
  sinEtiquetas: "You don't have any tags yet",
  catalogoNota: "You create and edit them on your iPhone. Tap one to see its records.",
  verEnRegistros: "View in records",
  exportar: "Export Data",
  ayuda: "Need Help?",
  faq: "FAQ",
  novedades: "What's new",
  contacto: "Contact Us",
  legal: "Legal",
  privacidad: "Privacy Policy",
  terminos: "Terms of Use",
  masHerramientas: "More tools",
};

const EN_GB: Textos = { ...EN, organizacion: "Organisation" };

const PT_BR: Textos = {
  organizacion: "Organização",
  gratis: "Grátis",
  mensual: "Mensal",
  anual: "Anual",
  hasta: (fecha) => `até ${fecha}`,
  proNota: "Seu plano é comprado e gerenciado no iPhone, em Ajustes › Yala Pro.",
  categorias: "Categorias",
  etiquetas: "Etiquetas",
  activas: "Ativas",
  ocultas: "Ocultas",
  inactivas: "Inativas",
  oculta: "(oculta)",
  sinCategorias: "Ainda não há categorias",
  sinEtiquetas: "Ainda não há etiquetas",
  catalogoNota: "Elas são criadas e editadas no iPhone. Toque em uma para ver os registros.",
  verEnRegistros: "Ver nos registros",
  exportar: "Exportar dados",
  ayuda: "Precisa de ajuda?",
  faq: "Perguntas frequentes",
  novedades: "Novidades",
  contacto: "Entre em contato",
  legal: "Legal",
  privacidad: "Política de privacidade",
  terminos: "Termos de uso",
  masHerramientas: "Mais ferramentas",
};

const PT_PT: Textos = {
  ...PT_BR,
  proNota: "O teu plano compra-se e gere-se no iPhone, em Definições › Yala Pro.",
  catalogoNota: "Criam-se e editam-se no iPhone. Toca numa para ver os registos.",
  verEnRegistros: "Ver nos registos",
  ayuda: "Precisas de ajuda?",
  contacto: "Contacta-nos",
};

const FR: Textos = {
  organizacion: "Organisation",
  gratis: "Gratuit",
  mensual: "Mensuel",
  anual: "Annuel",
  hasta: (fecha) => `jusqu’au ${fecha}`,
  proNota: "Ton forfait s’achète et se gère sur l’iPhone, dans Réglages › Yala Pro.",
  categorias: "Catégories",
  etiquetas: "Étiquettes",
  activas: "Actives",
  ocultas: "Masquées",
  inactivas: "Inactives",
  oculta: "(masquée)",
  sinCategorias: "Pas encore de catégories",
  sinEtiquetas: "Pas encore d'étiquettes",
  catalogoNota: "Elles se créent et se modifient sur l’iPhone. Touche-en une pour voir ses registres.",
  verEnRegistros: "Voir dans les registres",
  exportar: "Exporter les données",
  ayuda: "Besoin d'aide?",
  faq: "FAQ",
  novedades: "Nouveautés",
  contacto: "Nous contacter",
  legal: "Légal",
  privacidad: "Politique de confidentialité",
  terminos: "Conditions d'utilisation",
  masHerramientas: "Plus d'outils",
};

const DE: Textos = {
  organizacion: "Organisation",
  gratis: "Kostenlos",
  mensual: "Monatlich",
  anual: "Jährlich",
  hasta: (fecha) => `bis ${fecha}`,
  proNota: "Dein Abo kaufst und verwaltest du auf dem iPhone unter Einstellungen › Yala Pro.",
  categorias: "Kategorien",
  etiquetas: "Tags",
  activas: "Aktiv",
  ocultas: "Ausgeblendet",
  inactivas: "Inaktiv",
  oculta: "(ausgeblendet)",
  sinCategorias: "Noch keine Kategorien",
  sinEtiquetas: "Noch keine Tags",
  catalogoNota: "Du legst sie auf dem iPhone an und bearbeitest sie dort. Tippe auf eine, um ihre Aufzeichnungen zu sehen.",
  verEnRegistros: "In Aufzeichnungen anzeigen",
  exportar: "Daten exportieren",
  ayuda: "Benötigst du Hilfe?",
  faq: "Häufig gestellte Fragen",
  novedades: "Neuigkeiten",
  contacto: "Kontaktiere uns",
  legal: "Rechtliches",
  privacidad: "Datenschutzrichtlinie",
  terminos: "Nutzungsbedingungen",
  masHerramientas: "Weitere Funktionen",
};

const IT: Textos = {
  organizacion: "Organizzazione",
  gratis: "Gratis",
  mensual: "Mensile",
  anual: "Annuale",
  hasta: (fecha) => `fino al ${fecha}`,
  proNota: "Il tuo piano si acquista e si gestisce sull’iPhone, in Impostazioni › Yala Pro.",
  categorias: "Categorie",
  etiquetas: "Etichette",
  activas: "Attive",
  ocultas: "Nascoste",
  inactivas: "Inattive",
  oculta: "(nascosta)",
  sinCategorias: "Ancora nessuna categoria",
  sinEtiquetas: "Ancora nessuna etichetta",
  catalogoNota: "Si creano e si modificano sull’iPhone. Toccane una per vedere i suoi registri.",
  verEnRegistros: "Visualizza nei registri",
  exportar: "Esporta dati",
  ayuda: "Hai bisogno di aiuto?",
  faq: "FAQ",
  novedades: "Novità",
  contacto: "Contattaci",
  legal: "Legale",
  privacidad: "Informativa sulla privacy",
  terminos: "Termini di utilizzo",
  masHerramientas: "Altri strumenti",
};

const NL: Textos = {
  organizacion: "Organisatie",
  gratis: "Gratis",
  mensual: "Maandelijks",
  anual: "Jaarlijks",
  hasta: (fecha) => `tot ${fecha}`,
  proNota: "Je abonnement koop en beheer je op je iPhone, in Instellingen › Yala Pro.",
  categorias: "Categorieën",
  etiquetas: "Labels",
  activas: "Actief",
  ocultas: "Verborgen",
  inactivas: "Inactief",
  oculta: "(verborgen)",
  sinCategorias: "Je hebt nog geen categorieën",
  sinEtiquetas: "Je hebt nog geen labels",
  catalogoNota: "Je maakt en bewerkt ze op je iPhone. Tik op een om de boekingen te zien.",
  verEnRegistros: "Bekijken in boekingen",
  exportar: "Gegevens exporteren",
  ayuda: "Hulp nodig?",
  faq: "Veelgestelde vragen",
  novedades: "Wat is er nieuw",
  contacto: "Neem contact op",
  legal: "Juridisch",
  privacidad: "Privacybeleid",
  terminos: "Gebruiksvoorwaarden",
  masHerramientas: "Meer functies",
};

const PL: Textos = {
  organizacion: "Organizacja",
  gratis: "Darmowy",
  mensual: "Miesięczny",
  anual: "Roczny",
  hasta: (fecha) => `do ${fecha}`,
  proNota: "Plan kupujesz i zarządzasz nim na iPhonie, w Ustawieniach › Yala Pro.",
  categorias: "Kategorie",
  etiquetas: "Etykiety",
  activas: "Aktywne",
  ocultas: "Ukryte",
  inactivas: "Nieaktywne",
  oculta: "(ukryta)",
  sinCategorias: "Nie masz jeszcze kategorii",
  sinEtiquetas: "Nie masz jeszcze etykiet",
  catalogoNota: "Tworzysz je i edytujesz na iPhonie. Dotknij jednej, aby zobaczyć jej wpisy.",
  verEnRegistros: "Zobacz we wpisach",
  exportar: "Eksportuj dane",
  ayuda: "Potrzebujesz pomocy?",
  faq: "FAQ",
  novedades: "Nowości",
  contacto: "Skontaktuj się z nami",
  legal: "Informacje prawne",
  privacidad: "Polityka prywatności",
  terminos: "Regulamin",
  masHerramientas: "Więcej narzędzi",
};

const JA: Textos = {
  organizacion: "整理",
  gratis: "無料",
  mensual: "毎月",
  anual: "毎年",
  hasta: (fecha) => `${fecha}まで`,
  proNota: "プランの購入と管理はiPhoneの「設定 › Yala Pro」で行います。",
  categorias: "カテゴリー",
  etiquetas: "タグ",
  activas: "アクティブ",
  ocultas: "非表示",
  inactivas: "非アクティブ",
  oculta: "(非表示)",
  sinCategorias: "カテゴリーはまだありません",
  sinEtiquetas: "タグはまだありません",
  catalogoNota: "作成と編集はiPhoneで行います。タップすると記録を表示します。",
  verEnRegistros: "記録で表示",
  exportar: "データをエクスポート",
  ayuda: "ヘルプが必要ですか？",
  faq: "よくある質問",
  novedades: "新機能",
  contacto: "お問い合わせ",
  legal: "法的情報",
  privacidad: "プライバシーポリシー",
  terminos: "利用規約",
  masHerramientas: "その他の機能",
};

const ZH: Textos = {
  organizacion: "组织",
  gratis: "免费",
  mensual: "每月",
  anual: "每年",
  hasta: (fecha) => `至 ${fecha}`,
  proNota: "请在 iPhone 的“设置 › Yala Pro”中购买和管理你的方案。",
  categorias: "类别",
  etiquetas: "标签",
  activas: "活跃",
  ocultas: "已隐藏",
  inactivas: "未活跃",
  oculta: "（已隐藏）",
  sinCategorias: "你还没有任何类别",
  sinEtiquetas: "你还没有任何标签",
  catalogoNota: "请在 iPhone 上创建和编辑。轻点一项即可查看其记录。",
  verEnRegistros: "在记录中查看",
  exportar: "导出数据",
  ayuda: "需要帮助?",
  faq: "常见问题",
  novedades: "新功能",
  contacto: "联系我们",
  legal: "法律",
  privacidad: "隐私政策",
  terminos: "使用条款",
  masHerramientas: "更多功能",
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES_AR,
  "es-ES": ES,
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

export const tAjustes = deArea(TEXTOS);

/** El id de Yala en la App Store (`AppStoreLinks.appID`): su ficha trae las notas de cada versión. */
const APP_STORE = "https://apps.apple.com/app/id6758253109";
const WEB = "https://yala-app.pe";
const CON_PAGINA_LEGAL: readonly Lang[] = ["de", "fr", "it", "nl", "pl", "ja", "zh-Hans"];

/**
 * Los enlaces de ayuda en un idioma. Privacidad y términos con el prefijo de `AppConstants.webLocalePath` de la app
 * (español en la raíz; un idioma sin página, inglés). La ayuda de la web existe en español e inglés: el resto va a la
 * inglesa directamente, sin la redirección 301 que darían `/de/support/` o `/pt/support/`. Novedades: `yala-app.pe` no
 * tiene página (medido: 404), y la ficha de la App Store trae las de cada versión. Contacto: `AppConstants.supportEmail`.
 */
export function enlacesDeAyuda(l: Lang): { faq: string; novedades: string; contacto: string; privacidad: string; terminos: string } {
  const es = l === "es" || l.startsWith("es-");
  const prefijo = es ? "" : l === "pt-PT" ? "pt-pt/" : l === "pt" || l === "pt-BR" ? "pt/" : CON_PAGINA_LEGAL.includes(l) ? `${l}/` : "en/";
  return {
    faq: `${WEB}/${es ? "" : "en/"}support/#dudas`,
    novedades: APP_STORE,
    contacto: "mailto:admin@yala-app.pe",
    privacidad: `${WEB}/${prefijo}privacy`,
    terminos: `${WEB}/${prefijo}terms`,
  };
}

/** «Anual · hasta el 3 ene 2027», o «Gratis» (`uxpro.settings.free`). */
export function lineaDelPlan(p: { pro: boolean; tipo: "mensual" | "anual" | null; hasta: number | null }): string {
  if (!p.pro || p.hasta === null) return tAjustes.gratis;
  const fecha = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric" }).format(new Date(p.hasta));
  const hasta = tAjustes.hasta(fecha);
  return p.tipo === "anual" ? `${tAjustes.anual} · ${hasta}` : p.tipo === "mensual" ? `${tAjustes.mensual} · ${hasta}` : hasta;
}
