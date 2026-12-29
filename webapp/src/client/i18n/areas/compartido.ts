/**
 * Lo compartido fuera de la pantalla de Grupos: los tres interruptores de Ajustes, la nota del que lleva un presupuesto y, en la
 * Bandeja, «Quitar de aquí» y el aviso de gastos repetidos (YAL-832). Son los textos de la app; su clave va al lado.
 */
import type { PorIdioma } from "./comun";
import { deArea } from "./comun";

const ES = {
  /** `settings.includeGroupsInPanelTotal`, `settings.includeGroupTransactionsInStats` y, de `groups.globalSettings`, `includeGroupTransactionsInFeedLabel` y `visibilityCaption`. */
  saldo: "Incluir grupos en saldo total",
  estadisticas: "Incluir registros de grupos en estadísticas",
  registros: "Incluir registros de grupos en Registros",
  nota: "Elige si los registros de grupos aparecen en tu Panel, Estadísticas y Registros.",
  /** `budgets.includeSharedExpensesHint`; el nombre del interruptor es `cuentaGrupos` de `presupuestos.ts`. */
  presupuestoNota: "Si lo apagas, solo cuentan tus gastos personales.",
  /** `inbox.hideHere` y `inbox.hideHereHint`, que en la web dice «navegador». `quitado` es de la web. */
  quitar: "Quitar de aquí",
  quitarNota: "Lo quita solo en este navegador. Si su grupo llega, vuelve a aparecer.",
  quitado: "Quitado de esta Bandeja",
  /** `inbox.groupLeftovers.*`; `repetidosDonde` es de la web, que avisa y no borra. */
  repetidos: "Gastos de grupo repetidos",
  repetidosTexto: "Ya están en tus registros con su cuenta, pero quedó un borrador o un «Préstamo a grupos» de más.",
  repetidosDonde: "Para quitar lo que sobra, abre la Bandeja en tu iPhone.",
  borradores: (n: number) => `Borradores de más: ${n}`,
  prestamos: (n: number) => `«Préstamo a grupos» repetidos: ${n}`,
};
type Textos = typeof ES;

const EN: Textos = {
  saldo: "Include groups in total balance",
  estadisticas: "Include group records in stats",
  registros: "Include group records in Records",
  nota: "Choose whether group records appear in your Panel, Statistics and Records.",
  presupuestoNota: "When off, only your personal expenses count.",
  quitar: "Remove here",
  quitarNota: "Removes it in this browser only. If its group arrives, it comes back.",
  quitado: "Removed from this Inbox",
  repetidos: "Repeated group expenses",
  repetidosTexto: "They're already in your records with their account, but an extra draft or «Loan to groups» was left behind.",
  repetidosDonde: "To remove the extras, open the Inbox on your iPhone.",
  borradores: (n) => `Extra drafts: ${n}`,
  prestamos: (n) => `Repeated «Loan to groups»: ${n}`,
};

const PT_BR: Textos = {
  saldo: "Incluir grupos no saldo total",
  estadisticas: "Incluir registros de grupos nas estatísticas",
  registros: "Incluir registros de grupos em Registros",
  nota: "Escolha se os registros de grupos aparecem no seu Painel, estatísticas e Registros.",
  presupuestoNota: "Se desligar, só contam seus gastos pessoais.",
  quitar: "Remover daqui",
  quitarNota: "Remove só neste navegador. Se o grupo dele chegar, ele volta a aparecer.",
  quitado: "Removido desta Caixa de entrada",
  repetidos: "Despesas de grupo repetidas",
  repetidosTexto: "Já estão nos seus registros com a conta, mas sobrou um rascunho ou um «Empréstimo a grupos» a mais.",
  repetidosDonde: "Para tirar o que sobra, abra a Caixa de entrada no seu iPhone.",
  borradores: (n) => `Rascunhos a mais: ${n}`,
  prestamos: (n) => `«Empréstimo a grupos» repetidos: ${n}`,
};

const PT_PT: Textos = {
  saldo: "Incluir grupos no saldo total",
  estadisticas: "Incluir registos de grupos nas estatísticas",
  registros: "Incluir registos de grupos em Registos",
  nota: "Escolhe se os registos de grupos aparecem no teu Painel, estatísticas e Registos.",
  presupuestoNota: "Se o desligares, só contam os teus gastos pessoais.",
  quitar: "Remover daqui",
  quitarNota: "Remove só neste navegador. Se o grupo chegar, volta a aparecer.",
  quitado: "Removido desta Caixa de entrada",
  repetidos: "Despesas de grupo repetidas",
  repetidosTexto: "Já estão nos teus registos com a conta, mas sobrou um rascunho ou um «Empréstimo a grupos» a mais.",
  repetidosDonde: "Para retirares o que sobra, abre a Caixa de entrada no teu iPhone.",
  borradores: (n) => `Rascunhos a mais: ${n}`,
  prestamos: (n) => `«Empréstimo a grupos» repetidos: ${n}`,
};

const FR: Textos = {
  saldo: "Inclure les groupes dans le solde total",
  estadisticas: "Inclure les enregistrements de groupes dans les statistiques",
  registros: "Inclure les enregistrements des groupes dans Enregistrements",
  nota: "Choisis si les enregistrements des groupes apparaissent dans ton Panel, tes statistiques et Enregistrements.",
  presupuestoNota: "Désactivé, seules tes dépenses personnelles comptent.",
  quitar: "Retirer ici",
  quitarNota: "Le retire uniquement dans ce navigateur. Si son groupe arrive, il réapparaît.",
  quitado: "Retiré de cette Boîte de réception",
  repetidos: "Dépenses de groupe en double",
  repetidosTexto: "Elles sont déjà dans tes opérations avec leur compte, mais il reste un brouillon ou un «Prêt aux groupes» en trop.",
  repetidosDonde: "Pour retirer ce qui est en trop, ouvre la Boîte de réception sur ton iPhone.",
  borradores: (n) => `Brouillons en trop : ${n}`,
  prestamos: (n) => `«Prêt aux groupes» en double : ${n}`,
};

const DE: Textos = {
  saldo: "Gruppen im Gesamtsaldo einbeziehen",
  estadisticas: "Gruppeneinträge in Statistiken einbeziehen",
  registros: "Gruppeneinträge in Einträgen anzeigen",
  nota: "Lege fest, ob Gruppeneinträge in deinem Panel, in Statistiken und in Einträgen angezeigt werden.",
  presupuestoNota: "Wenn aus, zählen nur deine persönlichen Ausgaben.",
  quitar: "Hier entfernen",
  quitarNota: "Entfernt ihn nur in diesem Browser. Kommt seine Gruppe an, erscheint er wieder.",
  quitado: "Aus diesem Posteingang entfernt",
  repetidos: "Doppelte Gruppenausgaben",
  repetidosTexto: "Sie sind schon mit ihrem Konto in deinen Einträgen, aber ein Entwurf oder ein «Darlehen an Gruppen» ist zu viel.",
  repetidosDonde: "Um das Überzählige zu entfernen, öffne den Posteingang auf deinem iPhone.",
  borradores: (n) => `Überzählige Entwürfe: ${n}`,
  prestamos: (n) => `Doppelte «Darlehen an Gruppen»: ${n}`,
};

const IT: Textos = {
  saldo: "Includi gruppi nel saldo totale",
  estadisticas: "Includi registrazioni di gruppi nelle statistiche",
  registros: "Includi le registrazioni di gruppo nei Registri",
  nota: "Scegli se le registrazioni di gruppo compaiono nel tuo Panel, nelle statistiche e nei Registri.",
  presupuestoNota: "Se disattivato, contano solo le tue spese personali.",
  quitar: "Rimuovi qui",
  quitarNota: "Lo rimuove solo in questo browser. Se arriva il suo gruppo, ricompare.",
  quitado: "Rimosso da questa Posta in arrivo",
  repetidos: "Spese di gruppo ripetute",
  repetidosTexto: "Sono già nei tuoi movimenti con il loro conto, ma è rimasta una bozza o un «Prestito ai gruppi» in più.",
  repetidosDonde: "Per togliere ciò che è di troppo, apri la Posta in arrivo sul tuo iPhone.",
  borradores: (n) => `Bozze in più: ${n}`,
  prestamos: (n) => `«Prestito ai gruppi» ripetuti: ${n}`,
};

const NL: Textos = {
  saldo: "Groepen opnemen in totaal saldo",
  estadisticas: "Groepsboekingen opnemen in statistieken",
  registros: "Groepsboekingen opnemen in Boekingen",
  nota: "Bepaal of groepsboekingen verschijnen in je Panel, statistieken en Boekingen.",
  presupuestoNota: "Als dit uit staat, tellen alleen je persoonlijke uitgaven mee.",
  quitar: "Hier verwijderen",
  quitarNota: "Verwijdert het alleen in deze browser. Als de groep binnenkomt, verschijnt het weer.",
  quitado: "Verwijderd uit deze Inbox",
  repetidos: "Dubbele groepsuitgaven",
  repetidosTexto: "Ze staan al met hun rekening in je transacties, maar er bleef een concept of een «Lening aan groepen» te veel over.",
  repetidosDonde: "Open de Inbox op je iPhone om te verwijderen wat te veel is.",
  borradores: (n) => `Concepten te veel: ${n}`,
  prestamos: (n) => `Dubbele «Lening aan groepen»: ${n}`,
};

const PL: Textos = {
  saldo: "Uwzględnij grupy w saldzie całkowitym",
  estadisticas: "Uwzględnij wpisy grupowe w statystykach",
  registros: "Uwzględnij wpisy grupowe we Wpisach",
  nota: "Decyduj, czy wpisy grupowe pojawiają się w Twoim Panelu, statystykach i Wpisach.",
  presupuestoNota: "Po wyłączeniu liczą się tylko twoje osobiste wydatki.",
  quitar: "Usuń tutaj",
  quitarNota: "Usuwa tylko w tej przeglądarce. Jeśli jego grupa się pojawi, wróci.",
  quitado: "Usunięto z tej Skrzynki",
  repetidos: "Powtórzone wydatki grupowe",
  repetidosTexto: "Są już w Twoich zapisach z kontem, ale został dodatkowy szkic lub «Pożyczka dla grup».",
  repetidosDonde: "Aby usunąć nadmiar, otwórz Skrzynkę na iPhonie.",
  borradores: (n) => `Zbędne szkice: ${n}`,
  prestamos: (n) => `Powtórzone «Pożyczka dla grup»: ${n}`,
};

const JA: Textos = {
  saldo: "総残高にグループを含める",
  estadisticas: "統計にグループの記録を含める",
  registros: "グループの記録を記録一覧に含める",
  nota: "グループの記録をパネル、統計、記録一覧に表示するかどうかを管理します。",
  presupuestoNota: "オフにすると、個人の支出のみが対象になります。",
  quitar: "ここで非表示",
  quitarNota: "このブラウザでのみ非表示にします。グループが届くと再び表示されます。",
  quitado: "この受信トレイで非表示にしました",
  repetidos: "重複したグループの支出",
  repetidosTexto: "口座付きですでに記録に入っていますが、下書きか「グループへの貸付」が余分に残っています。",
  repetidosDonde: "余分なものを削除するには、iPhoneで受信トレイを開いてください。",
  borradores: (n) => `余分な下書き：${n}`,
  prestamos: (n) => `重複した「グループへの貸付」：${n}`,
};

const ZH: Textos = {
  saldo: "在总余额中包含群组",
  estadisticas: "在统计中包含群组记录",
  registros: "在记录中包含群组记录",
  nota: "控制群组记录是否出现在你的面板、统计和记录中。",
  presupuestoNota: "关闭后，只统计你的个人支出。",
  quitar: "在此移除",
  quitarNota: "仅在这个浏览器中移除。如果它的群组到达，会重新显示。",
  quitado: "已从此收件箱移除",
  repetidos: "重复的群组支出",
  repetidosTexto: "它们已经带着账户记入你的记录，但多出了一条草稿或「向群组借出」。",
  repetidosDonde: "要删除多余的内容，请在 iPhone 上打开收件箱。",
  borradores: (n) => `多余的草稿：${n}`,
  prestamos: (n) => `重复的「向群组借出」：${n}`,
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": ES,
  "es-AR": { ...ES, nota: "Elegí si los registros de grupos aparecen en tu Panel, Estadísticas y Registros.", presupuestoNota: "Si lo apagás, solo cuentan tus gastos personales.", repetidosDonde: "Para quitar lo que sobra, abrí la Bandeja en tu iPhone." },
  "es-ES": ES,
  en: EN,
  "en-GB": EN,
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

export const tCompartido = deArea(TEXTOS);
