/**
 * Las ayudas «?» de las tarjetas del Panel (PANEL-37) que no están ya en `estadisticas-ayudas.ts`. Son los textos de la app en sus 16
 * idiomas, sin las frases que hablan de burbujas o de tocar la gráfica, que aquí no serían ciertas. Los dos últimos son de la web: «Lo que
 * viene» no se pinta como en el iPhone y «Tu gasto del mes» no tiene ayuda en la app.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  /** `panel.widgetInfo.categoriesPie.smallWhatA`, su primera frase. */
  categorias: "Cómo se reparte tu gasto entre categorías en el período activo.",
  /** `panel.widgetInfo.subcategoriesPie.smallWhatA`, su primera frase. */
  subcategorias: "Cómo se reparte tu gasto entre subcategorías en el período activo.",
  /** `panel.widgetInfo.recentRecords.whatA`, hasta los dos puntos: las transferencias no salen en esa tarjeta. */
  registros: "Los cinco registros más recientes del período activo.",
  /** `panel.widgetInfo.budgets.regularWhatA`, su primera frase. */
  presupuestos: "Tus presupuestos favoritos con el progreso del período: cuánto llevas gastado, cuánto queda del límite y el estado (al día, ajustado o excedido).",
  /** `panel.widgetInfo.exchangeRate.whatA`. */
  tasas: "La evolución del tipo de cambio entre tu moneda preferida y hasta dos monedas secundarias que hayas elegido para comparar. Cada línea es una moneda, y bajo el título ves la última tasa de cada una junto al momento de la actualización.",
  /** `panel.widgetInfo.exchangeRate.balanceImpactQ`. */
  tasasP: "¿Cómo afecta el tipo de cambio a mi saldo?",
  /** `panel.widgetInfo.exchangeRate.balanceImpactA`. */
  tasasR: "Yala calcula tu saldo en tu moneda principal usando el tipo de cambio actual sobre el saldo de cada cuenta. Por eso, si el tipo de cambio cambia y no apuntas nada, tu saldo puede subir o bajar.",
  /** De la web. */
  pagos: "Lo que te falta por pagar este mes y tus próximos pagos, cada uno con su fecha y su monto.",
  /** De la web. */
  gasto: "Lo que gastaste este mes, hasta hoy: en qué comercios y con qué cuenta. No cambia con el período que elijas arriba.",
};
type Textos = typeof ES;

const ES_AR: Textos = {
  categorias: "Cómo se reparte tu gasto entre categorías en el período activo.",
  subcategorias: "Cómo se reparte tu gasto entre subcategorías en el período activo.",
  registros: "Los cinco registros más recientes del período activo.",
  presupuestos: "Tus presupuestos favoritos con el progreso del período: cuánto llevás gastado, cuánto queda del límite y el estado (al día, ajustado o excedido).",
  tasas: "La evolución del tipo de cambio entre tu moneda preferida y hasta dos monedas secundarias que hayas elegido para comparar. Cada línea es una moneda, y bajo el título ves la última tasa de cada una junto al momento de la actualización.",
  tasasP: "¿Cómo afecta el tipo de cambio a mi saldo?",
  tasasR: "Yala calcula tu saldo en tu moneda principal usando el tipo de cambio actual sobre el saldo de cada cuenta. Por eso, si el tipo de cambio cambia y no apuntás nada, tu saldo puede subir o bajar.",
  pagos: "Lo que te falta pagar este mes y tus próximos pagos, cada uno con su fecha y su monto.",
  gasto: "Lo que gastaste este mes, hasta hoy: en qué comercios y con qué cuenta. No cambia con el período que elijas arriba.",
};

const ES_ES: Textos = {
  categorias: "Cómo se reparte tu gasto entre categorías en el período activo.",
  subcategorias: "Cómo se reparte tu gasto entre subcategorías en el período activo.",
  registros: "Los cinco registros más recientes del período activo.",
  presupuestos: "Tus presupuestos favoritos con el progreso del período: cuánto llevas gastado, cuánto queda del límite y el estado (al día, ajustado o excedido).",
  tasas: "La evolución del tipo de cambio entre tu moneda preferida y hasta dos monedas secundarias que hayas elegido para comparar. Cada línea es una moneda, y bajo el título ves la última tasa de cada una junto al momento de la actualización.",
  tasasP: "¿Cómo afecta el tipo de cambio a mi saldo?",
  tasasR: "Yala calcula tu saldo en tu moneda principal usando el tipo de cambio actual sobre el saldo de cada cuenta. Por eso, si el tipo de cambio cambia y no apuntas nada, tu saldo puede subir o bajar.",
  pagos: "Lo que te falta por pagar este mes y tus próximos pagos, cada uno con su fecha y su importe.",
  gasto: "Lo que has gastado este mes, hasta hoy: en qué comercios y con qué cuenta. No cambia con el período que elijas arriba.",
};

const EN: Textos = {
  categorias: "How your spending is split across categories in the active period.",
  subcategorias: "How your spending is split across subcategories in the active period.",
  registros: "The five most recent records in the active period.",
  presupuestos: "Your favorite budgets with the period's progress: how much you've spent, how much is left of the limit and the status (on track, tight or exceeded).",
  tasas: "How the exchange rate has evolved between your preferred currency and up to two secondary currencies you picked for comparison. Each line is a currency, and below the title you can see the latest rate of each one along with the update timestamp.",
  tasasP: "How does the exchange rate affect my balance?",
  tasasR: "Yala calculates your balance in your main currency using the current exchange rate on each account's balance. So if the rate changes and you add no records, your balance can still go up or down.",
  pagos: "What you still have to pay this month and your next payments, each with its date and amount.",
  gasto: "What you've spent this month, up to today: at which merchants and from which account. It doesn't change with the period you pick above.",
};

const EN_GB: Textos = {
  categorias: "How your spending is split across categories in the active period.",
  subcategorias: "How your spending is split across subcategories in the active period.",
  registros: "The five most recent records in the active period.",
  presupuestos: "Your favourite budgets with the period's progress: how much you've spent, how much is left of the limit and the status (on track, tight or exceeded).",
  tasas: "How the exchange rate has evolved between your preferred currency and up to two secondary currencies you picked for comparison. Each line is a currency, and below the title you can see the latest rate of each one along with the update timestamp.",
  tasasP: "How does the exchange rate affect my balance?",
  tasasR: "Yala calculates your balance in your main currency using the current exchange rate on each account's balance. So if the rate changes and you add no records, your balance can still go up or down.",
  pagos: "What you still have to pay this month and your next payments, each with its date and amount.",
  gasto: "What you've spent this month, up to today: at which merchants and from which account. It doesn't change with the period you pick above.",
};

const DE: Textos = {
  categorias: "Wie sich deine Ausgaben im aktuellen Zeitraum auf die Kategorien verteilen.",
  subcategorias: "Wie sich deine Ausgaben im aktuellen Zeitraum auf die Unterkategorien verteilen.",
  registros: "Die fünf neuesten Einträge des aktuellen Zeitraums.",
  presupuestos: "Deine bevorzugten Budgets mit dem Fortschritt des Zeitraums: wie viel du bereits ausgegeben hast, wie viel vom Limit übrig ist und der Status (im Plan, knapp oder überschritten).",
  tasas: "Die Entwicklung des Wechselkurses zwischen deiner bevorzugten Währung und bis zu zwei Sekundärwährungen, die du zum Vergleich ausgewählt hast. Jede Linie steht für eine Währung, und unter dem Titel siehst du den jeweils letzten Kurs samt Aktualisierungszeitpunkt.",
  tasasP: "Wie wirkt sich der Wechselkurs auf meinen Kontostand aus?",
  tasasR: "Yala berechnet deinen Kontostand in deiner Hauptwährung mit dem aktuellen Wechselkurs auf den Saldo jedes Kontos. Wenn sich der Kurs ändert und du keine Einträge machst, kann dein Kontostand trotzdem steigen oder fallen.",
  pagos: "Was du diesen Monat noch zahlen musst und deine nächsten Zahlungen, jeweils mit Datum und Betrag.",
  gasto: "Was du diesen Monat bis heute ausgegeben hast: bei welchen Händlern und mit welchem Konto. Der oben gewählte Zeitraum ändert daran nichts.",
};

const FR: Textos = {
  categorias: "Comment tes dépenses se répartissent entre les catégories sur la période active.",
  subcategorias: "Comment tes dépenses se répartissent entre les sous-catégories sur la période active.",
  registros: "Les cinq enregistrements les plus récents de la période active.",
  presupuestos: "Tes budgets favoris avec la progression de la période : combien tu as dépensé, combien il reste de la limite et le statut (dans les temps, juste ou dépassé).",
  tasas: "L'évolution du taux de change entre ta devise préférée et jusqu'à deux devises secondaires que tu as choisies pour comparer. Chaque ligne représente une devise et, sous le titre, tu vois le dernier taux de chacune accompagné de l'horodatage de la mise à jour.",
  tasasP: "Comment le taux de change affecte-t-il mon solde ?",
  tasasR: "Yala calcule ton solde dans ta devise principale en utilisant le taux de change actuel sur le solde de chaque compte. Ainsi, si le taux change et que tu n'ajoutes aucun enregistrement, ton solde peut quand même monter ou descendre.",
  pagos: "Ce qu'il te reste à payer ce mois-ci et tes prochains paiements, chacun avec sa date et son montant.",
  gasto: "Ce que tu as dépensé ce mois-ci, jusqu'à aujourd'hui : chez quels commerçants et avec quel compte. La période choisie en haut n'y change rien.",
};

const IT: Textos = {
  categorias: "Come le tue spese si distribuiscono tra le categorie nel periodo attivo.",
  subcategorias: "Come le tue spese si distribuiscono tra le sottocategorie nel periodo attivo.",
  registros: "Le cinque registrazioni più recenti del periodo attivo.",
  presupuestos: "I tuoi budget preferiti con l'avanzamento del periodo: quanto hai speso, quanto resta del limite e lo stato (in linea, al limite o superato).",
  tasas: "L'evoluzione del tasso di cambio tra la tua valuta preferita e fino a due valute secondarie che hai scelto per il confronto. Ogni linea rappresenta una valuta e, sotto il titolo, vedi l'ultimo tasso di ciascuna insieme al momento dell'aggiornamento.",
  tasasP: "Come influisce il tasso di cambio sul mio saldo?",
  tasasR: "Yala calcola il tuo saldo nella tua valuta principale usando il tasso di cambio attuale sul saldo di ogni conto. Quindi, se il tasso cambia e non aggiungi registrazioni, il tuo saldo può comunque salire o scendere.",
  pagos: "Quanto ti resta da pagare questo mese e i tuoi prossimi pagamenti, ognuno con data e importo.",
  gasto: "Quanto hai speso questo mese, fino a oggi: in quali negozi e con quale conto. Non cambia con il periodo che scegli in alto.",
};

const JA: Textos = {
  categorias: "現在の期間における支出のカテゴリー別の内訳です。",
  subcategorias: "現在の期間における支出のサブカテゴリー別の内訳です。",
  registros: "現在の期間における最新5件の記録です。",
  presupuestos: "お気に入りの予算と現在の期間の進捗を表示します: 使用した金額、上限の残額、ステータス (順調、ギリギリ、超過)。",
  tasas: "優先通貨と、比較のために選択した最大2つの副通貨との為替レートの推移です。各ラインが1つの通貨を表し、タイトルの下には各通貨の最新レートと更新時刻が表示されます。",
  tasasP: "為替レートは残高にどのように影響しますか？",
  tasasR: "Yalaは、各口座の残高に現在の為替レートを適用して、メイン通貨での残高を計算します。そのため、レートが変動して記録を追加しなくても、残高は上下することがあります。",
  pagos: "今月まだ支払っていない金額と、これからの支払いを日付と金額つきで表示します。",
  gasto: "今月、今日までに使った金額を、お店別と口座別に表示します。上で選んだ期間によって変わることはありません。",
};

const NL: Textos = {
  categorias: "Hoe je uitgaven over categorieën zijn verdeeld in de actieve periode.",
  subcategorias: "Hoe je uitgaven over subcategorieën zijn verdeeld in de actieve periode.",
  registros: "De vijf meest recente boekingen in de actieve periode.",
  presupuestos: "Je favoriete budgetten met de voortgang van de periode: hoeveel je hebt uitgegeven, hoeveel er over is van de limiet en de status (op schema, krap of overschreden).",
  tasas: "De ontwikkeling van de wisselkoers tussen je voorkeurvaluta en maximaal twee secundaire valuta's die je hebt gekozen om te vergelijken. Elke lijn is een valuta, en onder de titel zie je de laatste koers van elke valuta samen met het moment van de update.",
  tasasP: "Hoe beïnvloedt de wisselkoers mijn saldo?",
  tasasR: "Yala berekent je saldo in je voorkeursvaluta met de huidige wisselkoers op het saldo van elke rekening. Dus als de koers verandert en je doet geen bewegingen, kan je saldo toch stijgen of dalen.",
  pagos: "Wat je deze maand nog moet betalen en je volgende betalingen, elk met datum en bedrag.",
  gasto: "Wat je deze maand tot en met vandaag hebt uitgegeven: bij welke winkels en met welke rekening. De periode die je bovenaan kiest, verandert dit niet.",
};

const PL: Textos = {
  categorias: "Jak Twoje wydatki rozkładają się na kategorie w bieżącym okresie.",
  subcategorias: "Jak Twoje wydatki rozkładają się na podkategorie w bieżącym okresie.",
  registros: "Pięć najnowszych operacji z bieżącego okresu.",
  presupuestos: "Twoje ulubione budżety z postępem w okresie: ile już wydałeś/aś, ile zostało z limitu oraz status (w normie, napięty lub przekroczony).",
  tasas: "Ewolucja kursu walutowego między Twoją preferowaną walutą a maksymalnie dwiema dodatkowymi walutami wybranymi do porównania. Każda linia to jedna waluta, a pod tytułem widzisz najnowszy kurs każdej wraz z momentem aktualizacji.",
  tasasP: "Jak kurs wymiany wpływa na moje saldo?",
  tasasR: "Yala oblicza saldo w preferowanej walucie używając bieżącego kursu wymiany na saldzie każdego konta. Dlatego, jeśli kurs się zmienia i nie wykonujesz operacji, saldo i tak może wzrosnąć lub spaść.",
  pagos: "Ile zostało Ci do zapłacenia w tym miesiącu i Twoje najbliższe płatności, każda z datą i kwotą.",
  gasto: "Ile wydano w tym miesiącu do dziś: u jakich sprzedawców i z którego konta. Okres wybrany u góry tego nie zmienia.",
};

const PT_BR: Textos = {
  categorias: "Como seus gastos se distribuem entre categorias no período ativo.",
  subcategorias: "Como seus gastos se distribuem entre subcategorias no período ativo.",
  registros: "Os cinco registros mais recentes do período ativo.",
  presupuestos: "Seus orçamentos favoritos com o progresso do período: quanto você já gastou, quanto falta do limite e o status (em dia, no limite ou excedido).",
  tasas: "A evolução da taxa de câmbio entre sua moeda preferida e até duas moedas secundárias escolhidas para comparar. Cada linha é uma moeda e, abaixo do título, você vê a última taxa de cada uma junto ao horário da atualização.",
  tasasP: "Como a taxa de câmbio afeta meu saldo?",
  tasasR: "O Yala calcula seu saldo na sua moeda principal usando a taxa de câmbio atual sobre o saldo de cada conta. Por isso, se a taxa muda e você não faz registros, seu saldo pode subir ou cair.",
  pagos: "O que falta pagar neste mês e seus próximos pagamentos, cada um com a data e o valor.",
  gasto: "O que você gastou neste mês, até hoje: em quais estabelecimentos e com qual conta. Não muda com o período que você escolher acima.",
};

const PT_PT: Textos = {
  categorias: "Como os teus gastos se distribuem entre categorias no período ativo.",
  subcategorias: "Como os teus gastos se distribuem entre subcategorias no período ativo.",
  registros: "Os cinco registos mais recentes do período ativo.",
  presupuestos: "Os teus orçamentos favoritos com o progresso do período: quanto já gastaste, quanto falta do limite e o estado (em dia, no limite ou excedido).",
  tasas: "A evolução da taxa de câmbio entre a tua moeda preferida e até duas moedas secundárias que escolhas para comparar. Cada linha é uma moeda e, abaixo do título, vês a última taxa de cada uma junto à hora da atualização.",
  tasasP: "Como é que a taxa de câmbio afeta o meu saldo?",
  tasasR: "O Yala calcula o teu saldo na tua moeda principal usando a taxa de câmbio atual sobre o saldo de cada conta. Por isso, se a taxa muda e não fazes registos, o teu saldo pode subir ou cair.",
  pagos: "O que te falta pagar este mês e os teus próximos pagamentos, cada um com a data e o valor.",
  gasto: "O que gastaste este mês, até hoje: em que comerciantes e com que conta. Não muda com o período que escolheres acima.",
};

const ZH: Textos = {
  categorias: "你在当前周期的支出按类别的分布情况。",
  subcategorias: "你在当前周期的支出按子类别的分布情况。",
  registros: "当前周期内最近的五条记录。",
  presupuestos: "你的收藏预算和当前周期的进度:已花费多少、距上限还剩多少,以及状态(正常、紧张或超支)。",
  tasas: "你偏好货币与最多两种次要货币之间的汇率走势。每条线代表一种货币,标题下方显示每种货币的最新汇率以及更新时间。",
  tasasP: "汇率如何影响我的余额?",
  tasasR: "Yala 使用当前汇率对每个账户的余额计算你的主要货币总余额。所以,即使你不添加任何记录,只要汇率变动,你的余额也可能上升或下降。",
  pagos: "你本月还需支付的金额,以及接下来的付款,每笔都带日期和金额。",
  gasto: "你本月截至今天的支出:在哪些商家、用哪个账户。不会随上方所选周期而改变。",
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
export const tAyudasPanel = deArea(TEXTOS);
