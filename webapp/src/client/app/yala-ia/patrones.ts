// GENERADO por webapp/scripts/patrones_yala_ia.py desde las reglas del iPhone. No se edita a mano.

const re = (...p: string[]): RegExp[] => p.map((x) => new RegExp(x, "i"));

export const creationVerbPatterns = re(
  "\\b(crea|crear|creame|hace|hacer|haz|hazme|arma|armar|armame|pon|poner|ponme|configura|configurar|quiero|quisiera|necesito|ayuda|ayudame|ayudarme|nuevo|nueva|agrega|agregar|anade|anadir|registra|registrar|establece|establecer|define|definir|fijar|fija)\\b",
  "\\b(create|make|set\\s+up|setup|start|add|new|want|need|help\\s+me|i'?d\\s+like|build|plan)\\b",
  "\\b(criar|cria|crie|fazer|faca|quero|preciso|novo|nova|adicionar|adiciona|montar|monta|definir)\\b",
  "\\b(creer|cree|creez|faire|fais|je\\s+veux|nouveau|nouvelle|ajoute|ajouter|aide-moi)\\b",
  "\\b(erstell\\w*|anleg\\w*|neue[nsr]?|mach\\w*|ich\\s+(?:mochte|will|brauche)|hilf\\s+mir)\\b",
  "\\b(crea|creare|fai|fare|voglio|vorrei|nuovo|nuova|aggiungi|aiutami)\\b",
  "\\b(maak|maken|nieuwe?|wil|help\\s+me|voeg\\s+toe)\\b",
  "\\b(utworz|stworz|zrob|chce|nowy|nowa|dodaj|pomoz)\\b",
);

export const budgetNounPatterns = re(
  "\\b(presupuestos?|presupuestar|budgets?|budgeting|orcamentos?|haushalt|budzet\\w*|begroting|bilancio)\\b",
  "(予算|预算)",
);

export const budgetSavingPatterns = re(
  "\\b(ahorrar|gastar\\s+menos|controlar\\s+(?:mis\\s+|lo\\s+que\\s+gasto\\s+en\\s+)?gastos?)\\s+(en|con|de)\\b",
  "\\b(save\\s+(?:money\\s+)?on|spend\\s+less\\s+on|cut\\s+(?:back|down)\\s+on)\\b",
  "\\b(economizar|gastar\\s+menos)\\s+(em|com|no|na)\\b",
  "\\b(economiser|depenser\\s+moins)\\s+(sur|en|pour)\\b",
  "\\b(sparen\\s+bei|weniger\\s+\\w+\\s+ausgeben)\\b",
  "\\b(risparmiare|spendere\\s+meno)\\s+(su|in|per)\\b",
  "\\b(besparen\\s+op|minder\\s+uitgeven\\s+aan)\\b",
  "\\b(oszczedzac\\s+na|wydawac\\s+mniej\\s+na)\\b",
);

export const allExpensesPatterns = re(
  "\\b(todos?\\s+mis\\s+gastos|todo\\s+lo\\s+que\\s+gasto|en\\s+general|general|total)\\b",
  "\\b(all\\s+(?:my\\s+)?(?:expenses|spending)|overall|everything)\\b",
  "\\b(todos\\s+os\\s+(?:meus\\s+)?gastos|tous\\s+mes\\s+depenses|alle\\s+(?:meine\\s+)?ausgaben|tutte\\s+le\\s+(?:mie\\s+)?spese)\\b",
);

export const scheduledPaymentPatterns = re(
  "\\bpagos?\\s+(fijos?|recurrentes?|mensual(?:es)?|semanal(?:es)?|anual(?:es)?|planificados?|programados?|automaticos?|periodicos?)\\b",
  "\\bpagos?\\s+que\\s+se\\s+repite",
  "\\b(suscripcion(?:es)?|subscripcion|cobros?\\s+(?:fijos?|recurrentes?|mensual(?:es)?))\\b",
  "\\b(recurring|scheduled|monthly|weekly|yearly|annual|fixed)\\s+(payments?|bills?|charges?|expenses?)\\b",
  "\\b(subscriptions?)\\b",
  "\\b(pagamentos?\\s+(?:recorrentes?|fixos?|mensais|mensal|programados?)|assinaturas?)\\b",
  "\\b(paiements?\\s+(?:recurrents?|mensuels?|programmes?)|abonnements?)\\b",
  "\\b(dauerauftrag|wiederkehrende\\s+zahlung\\w*|abonnements?|abos?)\\b",
  "\\b(pagamenti?\\s+(?:ricorrent[ei]|mensil[ei]|programmat[oi])|abbonament[oi])\\b",
  "\\b(terugkerende\\s+betaling\\w*|vaste\\s+lasten|abonnementen?)\\b",
  "\\b(platnosc\\w*\\s+cykliczn\\w*|subskrypcj\\w*|abonament\\w*)\\b",
  "(定期|サブスク|订阅|定期付款)",
);

export const paymentRequestPatterns = re(
  "\\b(recuerdame|recordarme|avisame|avisarme)\\s+(?:que\\s+)?(?:tengo\\s+que\\s+)?pagar\\b",
  "\\b(pago|pagamos|pagan|me\\s+cobran|cobran)\\b.*\\b(cada|todos\\s+los)\\s+(?:\\d{1,3}\\s+)?(mes|meses|semana|semanas|dia|dias|ano|anos|lunes|martes|miercoles|jueves|viernes|sabado|domingo)\\b",
  "\\b(bill\\s+reminder|remind\\s+me\\s+to\\s+pay)\\b",
  "\\b(i\\s+pay|we\\s+pay|they\\s+charge\\s+me)\\b.*\\b(every|each)\\s+(?:\\d{1,3}\\s+)?(months?|weeks?|years?|days?)\\b",
  "\\b(lembre-me\\s+de\\s+pagar|rappelle-moi\\s+de\\s+payer|erinnere\\s+mich\\s+(?:daran\\s+)?zu\\s+zahlen|ricordami\\s+di\\s+pagare|przypomnij\\s+mi\\s+zaplacic)\\b",
);

export const viewingPatterns = re(
  "\\b(ver|mirar|revisar|muestrame|mostrar|muestra|ensename|lista|listar|listame|cuales|show|see|list|view|check|review|mostra|mostre|montre|zeig\\w*|mostrami|toon|pokaz)\\b",
);

export const subscriptionWordPatterns = re(
  "\\b(suscripcion|subscription|assinatura|abonnement|abo|abbonamento|subskrypcja)\\b",
);

export const statusQuestionPatterns = re(
  "^(cuant[oa]s?|cual(es)?|cuando|donde|por\\s*que|como\\s+(voy|va|van|vamos|estoy|ando))\\b",
  "^(how\\s+(much|many|am|is|are|does|did)|what|which|when|where|why|am\\s+i|is\\s+my|are\\s+my|do\\s+i|did\\s+i)\\b",
  "^(quant[oa]s?|qual|quais|quando|onde|combien|quel(le)?s?|pourquoi|wie\\s+viel|welche[rsn]?|warum|quant[ie]|quale|hoeveel|welke|ile|jaki)\\b",
  "\\b(como\\s+(?:voy|va)\\s+(?:con|mi)|how'?s\\s+my|how\\s+am\\s+i\\s+doing)\\b",
);

export const monthlyPatterns = re(
  "\\b(mensual(?:es|mente)?|al\\s+mes|por\\s+mes|cada\\s+mes|todos\\s+los\\s+meses|del\\s+mes|este\\s+mes|de\\s+cada\\s+mes|el\\s+mes)\\b",
  "\\b(monthly|a\\s+month|per\\s+month|each\\s+month|every\\s+month|this\\s+month|month)\\b",
  "\\b(mensal(?:mente)?|por\\s+mes|todo\\s+mes|mensuel(?:le)?|par\\s+mois|chaque\\s+mois|monatlich|pro\\s+monat|mensile|al\\s+mese|ogni\\s+mese|maandelijks|per\\s+maand|miesieczn\\w*|co\\s+miesiac)\\b",
);

export const weeklyPatterns = re(
  "\\b(semanal(?:es|mente)?|a\\s+la\\s+semana|por\\s+semana|cada\\s+semana|todas\\s+las\\s+semanas)\\b",
  "\\b(weekly|a\\s+week|per\\s+week|each\\s+week|every\\s+week)\\b",
  "\\b(hebdomadaire|par\\s+semaine|chaque\\s+semaine|wochentlich|pro\\s+woche|settimanale|a\\s+settimana|wekelijks|per\\s+week|tygodniow\\w*|co\\s+tydzien)\\b",
  "\\b(cada|todos\\s+los)\\s+(lunes|martes|miercoles|jueves|viernes|sabados?|domingos?)\\b",
);

export const yearlyPatterns = re(
  "\\b(anual(?:es|mente)?|al\\s+ano|por\\s+ano|cada\\s+ano|todos\\s+los\\s+anos)\\b",
  "\\b(yearly|annual(?:ly)?|a\\s+year|per\\s+year|each\\s+year|every\\s+year)\\b",
  "\\b(anuel(?:le)?|par\\s+an|chaque\\s+annee|jahrlich|pro\\s+jahr|annuale|all'anno|jaarlijks|per\\s+jaar|roczn\\w*|co\\s+rok)\\b",
);

export const dailyPatterns = re(
  "\\b(todos\\s+los\\s+dias|cada\\s+dia|diari[oa]s?|diariamente|every\\s+day|each\\s+day|daily|todos\\s+os\\s+dias|todo\\s+dia|tous\\s+les\\s+jours|jeden\\s+tag|taglich|ogni\\s+giorno|elke\\s+dag|codziennie)\\b",
);

export const oncePatterns = re(
  "\\b(una\\s+(?:sola\\s+)?vez|solo\\s+una\\s+vez|por\\s+unica\\s+vez|pago\\s+unico|one\\s+time|one-time|just\\s+once|only\\s+once|uma\\s+(?:so\\s+)?vez|une\\s+fois|einmalig|una\\s+tantum|eenmalig|jednorazow\\w*)\\b(?!\\s+(?:al|por|cada|a\\s+la|a|per|par|pro|en|em|ao|a\\s+cada)\\b)",
);

export const accountRequestPatterns = re(
  "\\b(?:crea|crear|creame|creemos|haz|hazme|arma|armame|abre|abrir|abreme|agrega|agregar|agregame|anade|anadir|anademe|nueva|nuevo|nuevas|nuevos|quiero|quisiera|necesito|registra|registrar|guarda|guardar|configura|configurar)\\s+(?:(?:un|una|unas|unos|la|las|los|el|otra|otro|otras|otros|mi|mis|nueva|nuevo|nuevas|nuevos)\\s+){0,2}(?:cuentas?|tarjetas?)\\b",
  "\\b(?:create|add|new|open|make|set\\s+up|i\\s+want|i\\s+need)\\s+(?:(?:a|an|another|new|my)\\s+){0,2}(?:accounts?|cards?|credit\\s+cards?)\\b",
  "\\b(?:criar|cria|crie|nova|novo|quero|adicionar|adiciona|abrir|abre)\\s+(?:(?:uma|um|outra|minha|nova|novo)\\s+){0,2}(?:contas?|cartao|cartoes)\\b",
  "\\b(?:creer|cree|creez|ajoute|ajouter|nouveau|nouvelle|ouvrir|ouvre)\\s+(?:(?:un|une|mon|ma|nouveau|nouvelle|autre)\\s+){0,2}(?:comptes?|cartes?)\\b",
  "\\b(?:erstell\\w*|anleg\\w*|neue[nsr]?|eroffne\\w*)\\s+(?:(?:ein(?:e[nm]?)?|mein\\w*|neue[nsr]?|weitere[nsr]?)\\s+){0,2}(?:konto|konten|karte|kreditkarte)\\b",
  "\\b(konto|kreditkarte)\\s+(erstellen|anlegen|eroffnen)\\b",
  "\\b(?:crea|creare|nuovo|nuova|aggiungi|apri|aprire)\\s+(?:(?:un|una|il|la|mio|mia|nuovo|nuova|altro|altra)\\s+){0,2}(?:conto|conti|carta)\\b",
  "\\b(?:maak|nieuwe?|voeg|open)\\s+(?:(?:een|mijn|nieuwe?)\\s+){0,2}(?:rekening|kaart|creditcard)\\b",
  "\\b(?:utworz|stworz|dodaj|nowe|nowa|nowy|zaloz)\\s+(?:(?:nowe|nowa|nowy|moje)\\s+){0,2}(?:konto|karte|karta)\\b",
  "(新しい口座|口座を(作|追加)|新しいカード|新建账户|创建账户|添加账户)",
);

export const notAnAccountPatterns = re(
  "\\b(cuenta|account|conta|compte|konto|conto)\\s+(?:de|en|del|in|on|da|na|bei|di|op)\\s+(?:yala|luz|agua|gas|internet|telefono|la\\s+luz|el\\s+agua)\\b",
  "\\byala\\s+account\\b",
);

export const categoryRequestPatterns = re(
  "\\b(?:crea|crear|creame|creemos|haz|hazme|arma|armame|abre|abrir|abreme|agrega|agregar|agregame|anade|anadir|anademe|nueva|nuevo|nuevas|nuevos|quiero|quisiera|necesito|registra|registrar|guarda|guardar|configura|configurar)\\s+(?:(?:un|una|unas|unos|la|las|los|el|otra|otro|otras|otros|mi|mis|nueva|nuevo|nuevas|nuevos)\\s+){0,2}(?:(?:sub)?categorias?)\\b",
  "\\b(?:create|add|new|make|set\\s+up|i\\s+want|i\\s+need)\\s+(?:(?:a|an|another|new|some|my)\\s+){0,2}(?:(?:sub-?)?categor(?:y|ies))\\b",
  "\\b(?:criar|cria|crie|nova|novo|quero|adicionar|adiciona)\\s+(?:(?:uma|um|outra|minha|nova|novas|umas)\\s+){0,2}(?:(?:sub)?categorias?)\\b",
  "\\b(?:creer|cree|creez|ajoute|ajouter|nouveau|nouvelle|nouvelles)\\s+(?:(?:un|une|des|mon|ma|nouvelle|nouvelles|autre)\\s+){0,2}(?:(?:sous-)?categories?)\\b",
  "\\b(?:erstell\\w*|anleg\\w*|neue[nsr]?)\\s+(?:(?:ein(?:e[nm]?)?|mein\\w*|neue[nsr]?|weitere[nsr]?)\\s+){0,2}(?:(?:unter)?kategorien?)\\b",
  "\\b(?:crea|creare|nuova|nuove|aggiungi)\\s+(?:(?:una|un|la|mia|nuova|nuove|altra)\\s+){0,2}(?:(?:sotto)?categori[ae])\\b",
  "\\b(?:maak|nieuwe?|voeg)\\s+(?:(?:een|mijn|nieuwe?)\\s+){0,2}(?:(?:sub)?categorie(?:en)?)\\b",
  "\\b(?:utworz|stworz|dodaj|nowa|nowe)\\s+(?:(?:nowa|nowe|moja)\\s+){0,2}(?:(?:pod)?kategori\\w*)\\b",
  "(新しいカテゴリ|カテゴリを(作|追加)|新建分类|创建分类|添加分类)",
);

export const favoriteRequestPatterns = re(
  "\\b(?:crea|crear|creame|creemos|haz|hazme|arma|armame|abre|abrir|abreme|agrega|agregar|agregame|anade|anadir|anademe|nueva|nuevo|nuevas|nuevos|quiero|quisiera|necesito|registra|registrar|guarda|guardar|configura|configurar)\\s+(?:(?:un|una|unas|unos|la|las|los|el|otra|otro|otras|otros|mi|mis|nueva|nuevo|nuevas|nuevos)\\s+){0,2}(?:favoritos?|atajos?)\\b",
  "\\b(?:create|add|new|make|set\\s+up|save|i\\s+want|i\\s+need)\\s+(?:(?:a|an|another|new|my)\\s+){0,2}(?:favou?rites?)\\b",
  "\\b(?:criar|cria|crie|novo|quero|adicionar|adiciona|salvar|guardar)\\s+(?:(?:um|uma|outro|meu|novo)\\s+){0,2}(?:favoritos?)\\b",
  "\\b(?:creer|cree|creez|ajoute|ajouter|nouveau)\\s+(?:(?:un|mon|nouveau|autre)\\s+){0,2}(?:favoris?)\\b",
  "\\b(?:erstell\\w*|anleg\\w*|neue[nsr]?|speicher\\w*)\\s+(?:(?:ein(?:e[nm]?)?|mein\\w*|neue[nsr]?)\\s+){0,2}(?:favorit\\w*)\\b",
  "\\b(?:crea|creare|nuovo|aggiungi|salva)\\s+(?:(?:un|il|mio|nuovo|altro)\\s+){0,2}(?:preferit[oi])\\b",
  "\\b(?:maak|nieuwe?|voeg)\\s+(?:(?:een|mijn|nieuwe?)\\s+){0,2}(?:favoriet(?:en)?)\\b",
  "\\b(?:utworz|stworz|dodaj|nowy|nowa)\\s+(?:(?:nowy|nowa|moj)\\s+){0,2}(?:ulubion\\w*)\\b",
  "(お気に入りを(作|追加)|新しいお気に入り|添加收藏|新建收藏|创建常用)",
);

export const groupCreatePatterns = re(
  "\\b(?:crea|crear|creame|creemos|haz|hazme|hagamos|arma|armar|armame|armemos|abre|abrir|abreme|nuevo|nueva|quiero|quisiera|necesito|configura|configurar)\\s+(?:(?:un|el|otro|mi|nuevo)\\s+){0,2}grupo\\b",
  "\\b(?:create|make|start|set\\s+up|new|i\\s+want|i\\s+need)\\s+(?:(?:a|an|another|new|my)\\s+){0,2}group\\b",
  "\\b(?:criar|cria|crie|novo|quero|montar|monta)\\s+(?:(?:um|outro|meu|novo)\\s+){0,2}grupo\\b",
  "\\b(?:creer|cree|creez|nouveau|nouvel)\\s+(?:(?:un|mon|nouveau|autre)\\s+){0,2}groupe\\b",
  "\\b(?:erstell\\w*|anleg\\w*|neue)\\s+(?:(?:eine|meine|neue)\\s+){0,2}gruppe\\b",
  "\\b(?:crea|creare|nuovo)\\s+(?:(?:un|il|mio|nuovo|altro)\\s+){0,2}gruppo\\b",
  "\\b(?:maak|nieuwe)\\s+(?:(?:een|mijn|nieuwe)\\s+){0,2}groep\\b",
  "\\b(?:utworz|stworz|nowa)\\s+(?:(?:nowa|moja)\\s+){0,2}grup\\w*\\b",
  "(新しいグループ|グループを作|新建群组|创建群组|创建小组)",
);

export const openingBalancePatterns = re(
  "\\bdeudas?\\s+(?:de\\s+antes|anterior(?:es)?|previas?|viejas?|pasadas?|desde\\s+antes)\\b",
  "\\b(?:deb[eoi]\\w*)\\b.*\\b(?:de\\s+antes|desde\\s+antes|antes\\s+de\\s+yala|antes\\s+de\\s+usar\\s+yala)\\b",
  "\\bsaldos?\\s+inicial(?:es)?\\b.*\\b(?:grupo|miembro|debe|debia)\\b",
  "\\b(?:grupo|miembro)\\b.*\\bsaldos?\\s+inicial(?:es)?\\b",
  "\\b(?:old|previous|prior|existing|past)\\s+debts?\\b|\\bdebts?\\s+from\\s+before\\b|\\bowe[sd]?\\b.*\\bfrom\\s+before\\b",
  "\\bopening\\s+balance\\b.*\\b(?:group|member)\\b",
  "\\bdividas?\\s+(?:de\\s+antes|anterior(?:es)?|antigas?)\\b|\\bdette[s]?\\s+(?:d'avant|anterieures?|anciennes?)\\b",
  "\\balte\\s+schulden?\\b|\\bdebit[oi]\\s+(?:di\\s+prima|precedenti|vecchi)\\b|\\boude\\s+schulden?\\b|\\bstare\\s+dlugi\\b",
);

export const groupExpensePatterns = re(
  "\\bgastos?\\s+(?:de\\s+grupo|del\\s+grupo|grupal(?:es)?|compartidos?)\\b",
  "\\b(?:en|al|para)\\s+(?:el\\s+|mi\\s+)?grupo\\b",
  "\\b(?:divid\\w*|repart\\w*|partir|partamos)\\b.*\\bentre\\b",
  "\\b(?:group\\s+expenses?|shared\\s+expenses?|in\\s+the\\s+group|to\\s+the\\s+group|split\\b.*\\b(?:with|between))\\b",
  "\\b(?:despesas?\\s+(?:do\\s+grupo|compartilhadas?)|no\\s+grupo|dividir\\b.*\\bentre)\\b",
  "\\b(?:depenses?\\s+(?:de\\s+groupe|partagees?)|dans\\s+le\\s+groupe|partager\\b.*\\bentre)\\b",
  "\\b(?:gruppenausgaben?|in\\s+der\\s+gruppe|teil\\w*\\b.*\\bzwischen)\\b",
  "\\b(?:spes[ae]\\s+(?:di\\s+gruppo|condivis[ae])|nel\\s+gruppo|divid\\w*\\b.*\\btra)\\b",
);

export const groupIPaidPatterns = re(
  "\\b(?:pague|yo\\s+pague|lo\\s+pague|i\\s+paid|i\\s+covered|paguei|j'ai\\s+paye|ich\\s+habe\\s+(?:\\w+\\s+)?bezahlt|ho\\s+pagato|ik\\s+heb\\s+betaald|zaplacilem|zaplacilam)\\b",
);

export const registerVerbPatterns = re(
  "\\b(anot|apunt|registr|agreg|anad|guard|regist|adicion|ajout|enregistr|notier|aggiung|segn|noteer|zapisz)",
  "\\b(log|add|record|track|note)\\b",
  "\\btrag\\b.*\\bein\\b",
);

export const affordabilityOpenings = re(
  "^((cuanto )?puedo gastar|me alcanza|alcanza para|me da para|can i (afford|spend)|how much can i spend|posso gastar|da para)\\b",
);

export const unambiguousQuestionOpenings = re(
  "^(cuant[oa]s?|cual(es)?|cuando|donde|por que)\\b",
  "^(quant[oa]s?|qual|quais|quando|onde)\\b",
  "^(how (much|many|does|do|did|is|are)|what|which|when|where|why|am i|is my|are my|do i|did i|can i)\\b",
  "^(combien|quel(le)?s?|pourquoi|est-ce que)\\b",
  "^(wie viel|wieviel|welche[rsn]?|warum|wann)\\b",
  "^(quant[ie]|quale|quali|perche)\\b",
  "^(hoeveel|welke|wanneer|waarom)\\b",
  "^(ile|jaki|jaka|jakie|kiedy|dlaczego)\\b",
  "^como (voy|va|van|vamos|estoy|ando|ta|esta|estou|vai|vao)\\b",
  "^(show me|mostra(-me)?|ou en (est|sont|suis)|wie (steht|geht)|an welche[mn]?|come (sto|va|vanno))\\b",
  "^(hoe (sta|staat|gaat)|jak (idzie|ida|wyglada))\\b",
);

export const subcategoryNounPattern = re("\\b(sub-?categor\\w*|sous-categor\\w*|unterkategor\\w*|sottocategor\\w*|podkategor\\w*)\\b");

export const nameAnchors: ReadonlySet<string> = new Set(["pagar", "pago", "pagos", "suscripcion", "suscripciones", "cobro", "pay", "payment", "subscription", "bill", "for", "pagamento", "assinatura", "payer", "paiement", "abonnement", "zahlen", "zahlung", "pagare", "abbonamento", "betalen", "zaplacic"]);

export const nameSkips: ReadonlySet<string> = new Set(["el", "la", "los", "las", "mi", "mis", "de", "del", "a", "al", "un", "una", "para", "por", "the", "my", "an", "for", "of", "to", "o", "os", "as", "meu", "minha", "le", "les", "mon", "ma", "mes", "du", "des", "der", "die", "das", "il", "lo", "mio", "mia", "het", "mijn", "fijo", "fija", "fijos", "recurrente", "recurrentes", "mensual", "semanal", "anual", "nuevo", "nueva", "recurring", "monthly", "weekly", "yearly", "new"]);

export const nameStops: ReadonlySet<string> = new Set(["cada", "todos", "todas", "el", "al", "por", "con", "en", "que", "y", "every", "each", "on", "per", "a", "and", "with", "in", "at", "soles", "sol", "dolares", "dollars", "euros", "pesos", "usd", "pen", "eur", "mensual", "semanal", "anual", "monthly", "weekly", "yearly", "de", "of", "um", "uma", "chaque", "jeden", "ogni", "elke", "jeder", "jede"]);

export const calledAnchors: ReadonlySet<string> = new Set(["llamada", "llamado", "llamadas", "llamados", "llame", "called", "named", "chamada", "chamado", "appele", "appelee", "namens", "genannt", "chiamato", "chiamata", "genaamd", "nazwie", "nombre"]);

export const calledSkips: ReadonlySet<string> = new Set(["que", "se", "el", "la", "de", "como", "o", "le", "il", "het", "the"]);

export const nameStopsAfterCalled: ReadonlySet<string> = new Set(["con", "en", "por", "para", "y", "que", "with", "in", "for", "and", "on", "com", "em", "avec", "dans", "mit", "fur", "per", "met", "voor", "z", "w"]);

export const insideWords: ReadonlySet<string> = new Set(["en", "dentro", "in", "inside", "under", "na", "no", "dans", "unter", "nella", "nel", "binnen", "w"]);

export const withWords: ReadonlySet<string> = new Set(["con", "with", "com", "avec", "mit", "met", "z"]);

export const joinWords: ReadonlySet<string> = new Set(["y", "e", "and", "et", "und", "ed", "i", "o", "or", "ou", "oder"]);

export const nameFillers: ReadonlySet<string> = new Set(["un", "una", "unas", "unos", "la", "las", "el", "los", "nueva", "nuevas", "nuevo", "llamada", "llamadas", "llamado", "que", "se", "llame", "llamen", "de", "para", "a", "an", "the", "new", "called", "named", "for", "uma", "um", "nova", "novas", "une", "des", "nouvelle", "nouvelles", "eine", "neue", "nuove", "een", "nieuwe", "nowa", "nowe"]);

export const groupOtherPaidWords: ReadonlySet<string> = new Set(["pago", "pagaron", "paid", "pagou", "paye", "bezahlt", "pagato", "betaald", "zaplacil", "zaplacila"]);

export const groupOwesVerbs: ReadonlySet<string> = new Set(["debe", "debia", "debian", "deben", "debo", "debiamos", "owes", "owe", "owed", "deve", "devia", "doit", "devait", "schuldet", "schuldete", "doveva", "schuldt", "winien"]);

export const groupFirstPersonOwes: ReadonlySet<string> = new Set(["debo", "devo", "dois", "schulde", "debbo", "wisze"]);

export const groupSelfWords: ReadonlySet<string> = new Set(["yo", "me", "mi", "nosotros", "nosotras", "conmigo", "i", "us", "we", "eu", "nos", "moi", "nous", "ich", "uns", "wir", "io", "noi", "ik", "wij", "ja", "my"]);

export const groupNounWords: ReadonlySet<string> = new Set(["grupo", "group", "groupe", "gruppe", "gruppo", "groep", "grupa", "grupe"]);

export const groupForWords: ReadonlySet<string> = new Set(["para", "for", "pour", "fur", "per", "voor", "dla", "del", "de"]);

export const groupCompanyWords: ReadonlySet<string> = new Set(["con", "entre", "with", "between", "com", "avec", "mit", "zwischen", "tra", "fra", "met", "z"]);

export const groupJoinWords: ReadonlySet<string> = new Set(["y", "e", "and", "et", "und", "ed", "en", "i"]);

export const groupArticles: ReadonlySet<string> = new Set(["el", "la", "los", "las", "un", "una", "mi", "the", "a", "an", "my", "o", "le", "les", "der", "die", "das", "il", "lo", "het", "de"]);

export const groupLinkWords: ReadonlySet<string> = new Set(["de", "del", "por", "para", "en", "for", "on", "of", "da", "do", "du", "des", "fur", "di", "van", "na"]);

export const groupStopWords: ReadonlySet<string> = new Set(["con", "entre", "y", "with", "between", "and", "com", "avec", "et", "mit", "und", "tra", "e", "met", "en", "z", "que", "pague", "pago", "paid", "hoy", "ayer", "today", "yesterday", "grupo", "group", "gasto", "gastos", "expense", "expenses", "despesa", "depense", "ausgabe", "spesa", "uitgave", "wydatek", "compartido", "shared", "deuda", "debt"]);

export const groupCurrencyWords: ReadonlySet<string> = new Set(["soles", "sol", "s/", "dolares", "dollars", "usd", "euros", "euro", "eur", "pesos", "reales", "reais", "pen", "$", "libras", "pounds", "k", "mil", "lucas"]);

export const groupExpenseVerbs: ReadonlySet<string> = new Set(["pague", "pago", "gaste", "compre", "divide", "dividi", "dividan", "reparte", "repartan", "anota", "registra", "agrega", "pon", "paid", "spent", "bought", "split", "add", "paguei", "gastei", "comprei", "costo", "salio"]);
