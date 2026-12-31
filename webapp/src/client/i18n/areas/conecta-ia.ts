/**
 * Textos de «Conecta tu IA» en la Bandeja vacía: la tarjeta y los pasos de cada IA (YAL-877). Son los de la app, copiados de
 * `Yala/Resources/*.lproj/ConectaTuIA.strings`; si cambia uno allí, cámbialo aquí. Lo comprueba `test/paridad3-bandeja/`.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  tarjeta: "Apunta desde tu IA",
  tarjetaTexto: "Dile a Claude, ChatGPT o Grok «apunta 25 de almuerzo» y llega aquí.",
  conectar: "Conectar",
  titulo: "Conecta tu IA",
  texto: "Pregúntale por tus gastos o dile «apunta 25 de almuerzo». Lo que apunte te espera en la Bandeja.",
  como: "Cómo conectarla",
  copiar: "Copiar",
  copiada: "Copiada",
  copiarPista: "Copia la dirección del conector",
  notaChatGPT: "Necesita un plan de pago de ChatGPT y activar su modo desarrollador.",
  pie: "Gratis. Puedes desconectarla cuando quieras.",
  pasos: {
    claude: [
      "En Claude, ve a Ajustes → Conectores → Añadir conector personalizado.",
      "Ponle de nombre «Yala» y pega esta dirección:",
      "Toca Conectar, acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
    chatgpt: [
      "En ChatGPT, ve a Ajustes → Apps y conectores → Ajustes avanzados y activa el modo desarrollador.",
      "Crea un conector llamado «Yala», con autenticación OAuth, y pega esta dirección:",
      "Acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
    grok: [
      "En Grok, busca la opción para añadir un conector personalizado (MCP).",
      "Ponle de nombre «Yala» y pega esta dirección:",
      "Acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
  },
};

type Textos = typeof ES;

const L_es_419: Textos = {
  tarjeta: "Apunta desde tu IA",
  tarjetaTexto: "Dile a Claude, ChatGPT o Grok «apunta 25 de almuerzo» y llega aquí.",
  conectar: "Conectar",
  titulo: "Conecta tu IA",
  texto: "Pregúntale por tus gastos o dile «apunta 25 de almuerzo». Lo que apunte te espera en la Bandeja.",
  como: "Cómo conectarla",
  copiar: "Copiar",
  copiada: "Copiada",
  copiarPista: "Copia la dirección del conector",
  notaChatGPT: "Necesita un plan de pago de ChatGPT y activar su modo desarrollador.",
  pie: "Gratis. Puedes desconectarla cuando quieras.",
  pasos: {
    claude: [
      "En Claude, ve a Ajustes → Conectores → Añadir conector personalizado.",
      "Ponle de nombre «Yala» y pega esta dirección:",
      "Toca Conectar, acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
    chatgpt: [
      "En ChatGPT, ve a Ajustes → Apps y conectores → Ajustes avanzados y activa el modo desarrollador.",
      "Crea un conector llamado «Yala», con autenticación OAuth, y pega esta dirección:",
      "Acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
    grok: [
      "En Grok, busca la opción para añadir un conector personalizado (MCP).",
      "Ponle de nombre «Yala» y pega esta dirección:",
      "Acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
  },
};

const L_es_AR: Textos = {
  tarjeta: "Apuntá desde tu IA",
  tarjetaTexto: "Decile a Claude, ChatGPT o Grok «apuntá 25 de almuerzo» y llega aquí.",
  conectar: "Conectar",
  titulo: "Conectá tu IA",
  texto: "Preguntale por tus gastos o decile «apuntá 25 de almuerzo». Lo que apunte te espera en la Bandeja.",
  como: "Cómo conectarla",
  copiar: "Copiar",
  copiada: "Copiada",
  copiarPista: "Copia la dirección del conector",
  notaChatGPT: "Necesita un plan de pago de ChatGPT y activar su modo desarrollador.",
  pie: "Gratis. Podés desconectarla cuando quieras.",
  pasos: {
    claude: [
      "En Claude, ve a Ajustes → Conectores → Añadir conector personalizado.",
      "Ponele de nombre «Yala» y pegá esta dirección:",
      "Tocá Conectar, aceptá el permiso de Yala e iniciá sesión con Apple o Google.",
    ],
    chatgpt: [
      "En ChatGPT, andá a Ajustes → Apps y conectores → Ajustes avanzados y activá el modo desarrollador.",
      "Creá un conector llamado «Yala», con autenticación OAuth, y pegá esta dirección:",
      "Aceptá el permiso de Yala e iniciá sesión con Apple o Google.",
    ],
    grok: [
      "En Grok, buscá la opción para añadir un conector personalizado (MCP).",
      "Ponele de nombre «Yala» y pegá esta dirección:",
      "Aceptá el permiso de Yala e iniciá sesión con Apple o Google.",
    ],
  },
};

const L_es_ES: Textos = {
  tarjeta: "Apunta desde tu IA",
  tarjetaTexto: "Dile a Claude, ChatGPT o Grok «apunta 25 de almuerzo» y llega aquí.",
  conectar: "Conectar",
  titulo: "Conecta tu IA",
  texto: "Pregúntale por tus gastos o dile «apunta 25 de almuerzo». Lo que apunte te espera en la Bandeja.",
  como: "Cómo conectarla",
  copiar: "Copiar",
  copiada: "Copiada",
  copiarPista: "Copia la dirección del conector",
  notaChatGPT: "Necesita un plan de pago de ChatGPT y activar su modo desarrollador.",
  pie: "Gratis. Puedes desconectarla cuando quieras.",
  pasos: {
    claude: [
      "En Claude, ve a Ajustes → Conectores → Añadir conector personalizado.",
      "Ponle de nombre «Yala» y pega esta dirección:",
      "Toca Conectar, acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
    chatgpt: [
      "En ChatGPT, ve a Ajustes → Apps y conectores → Ajustes avanzados y activa el modo desarrollador.",
      "Crea un conector llamado «Yala», con autenticación OAuth, y pega esta dirección:",
      "Acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
    grok: [
      "En Grok, busca la opción para añadir un conector personalizado (MCP).",
      "Ponle de nombre «Yala» y pega esta dirección:",
      "Acepta el permiso de Yala e inicia sesión con Apple o Google.",
    ],
  },
};

const L_en: Textos = {
  tarjeta: "Log from your AI",
  tarjetaTexto: "Tell Claude, ChatGPT or Grok “log 25 for lunch” and it lands here.",
  conectar: "Connect",
  titulo: "Connect your AI",
  texto: "Ask it about your spending or say “log 25 for lunch”. Whatever it logs waits for you in the Inbox.",
  como: "How to connect it",
  copiar: "Copy",
  copiada: "Copied",
  copiarPista: "Copies the connector address",
  notaChatGPT: "Requires a paid ChatGPT plan and turning on its developer mode.",
  pie: "Free. You can disconnect it whenever you want.",
  pasos: {
    claude: [
      "In Claude, go to Settings → Connectors → Add custom connector.",
      "Name it “Yala” and paste this address:",
      "Tap Connect, accept Yala’s permission and sign in with Apple or Google.",
    ],
    chatgpt: [
      "In ChatGPT, go to Settings → Apps & Connectors → Advanced settings and turn on developer mode.",
      "Create a connector called “Yala”, with OAuth authentication, and paste this address:",
      "Accept Yala’s permission and sign in with Apple or Google.",
    ],
    grok: [
      "In Grok, look for the option to add a custom connector (MCP).",
      "Name it “Yala” and paste this address:",
      "Accept Yala’s permission and sign in with Apple or Google.",
    ],
  },
};

const L_en_GB: Textos = {
  tarjeta: "Log from your AI",
  tarjetaTexto: "Tell Claude, ChatGPT or Grok “log 25 for lunch” and it lands here.",
  conectar: "Connect",
  titulo: "Connect your AI",
  texto: "Ask it about your spending or say “log 25 for lunch”. Whatever it logs waits for you in the Inbox.",
  como: "How to connect it",
  copiar: "Copy",
  copiada: "Copied",
  copiarPista: "Copies the connector address",
  notaChatGPT: "Requires a paid ChatGPT plan and turning on its developer mode.",
  pie: "Free. You can disconnect it whenever you want.",
  pasos: {
    claude: [
      "In Claude, go to Settings → Connectors → Add custom connector.",
      "Name it “Yala” and paste this address:",
      "Tap Connect, accept Yala’s permission and sign in with Apple or Google.",
    ],
    chatgpt: [
      "In ChatGPT, go to Settings → Apps & Connectors → Advanced settings and turn on developer mode.",
      "Create a connector called “Yala”, with OAuth authentication, and paste this address:",
      "Accept Yala’s permission and sign in with Apple or Google.",
    ],
    grok: [
      "In Grok, look for the option to add a custom connector (MCP).",
      "Name it “Yala” and paste this address:",
      "Accept Yala’s permission and sign in with Apple or Google.",
    ],
  },
};

const L_de: Textos = {
  tarjeta: "Aus deiner KI eintragen",
  tarjetaTexto: "Sag Claude, ChatGPT oder Grok „trag 25 fürs Mittagessen ein“ und es landet hier.",
  conectar: "Verbinden",
  titulo: "Verbinde deine KI",
  texto: "Frag sie nach deinen Ausgaben oder sag „trag 25 fürs Mittagessen ein“. Was sie einträgt, wartet im Posteingang auf dich.",
  como: "So verbindest du sie",
  copiar: "Kopieren",
  copiada: "Kopiert",
  copiarPista: "Kopiert die Adresse des Connectors",
  notaChatGPT: "Erfordert ein kostenpflichtiges ChatGPT-Abo und den aktivierten Entwicklermodus.",
  pie: "Kostenlos. Du kannst sie jederzeit trennen.",
  pasos: {
    claude: [
      "Öffne in Claude Einstellungen → Connectors → Eigenen Connector hinzufügen.",
      "Nenne ihn „Yala“ und füge diese Adresse ein:",
      "Tippe auf Verbinden, erlaube Yala den Zugriff und melde dich mit Apple oder Google an.",
    ],
    chatgpt: [
      "Öffne in ChatGPT Einstellungen → Apps & Connectors → Erweiterte Einstellungen und aktiviere den Entwicklermodus.",
      "Erstelle einen Connector namens „Yala“ mit OAuth-Anmeldung und füge diese Adresse ein:",
      "Erlaube Yala den Zugriff und melde dich mit Apple oder Google an.",
    ],
    grok: [
      "Suche in Grok die Option, einen eigenen Connector (MCP) hinzuzufügen.",
      "Nenne ihn „Yala“ und füge diese Adresse ein:",
      "Erlaube Yala den Zugriff und melde dich mit Apple oder Google an.",
    ],
  },
};

const L_fr: Textos = {
  tarjeta: "Note depuis ton IA",
  tarjetaTexto: "Dis à Claude, ChatGPT ou Grok « note 25 pour le déjeuner » et ça arrive ici.",
  conectar: "Connecter",
  titulo: "Connecte ton IA",
  texto: "Pose-lui des questions sur tes dépenses ou dis « note 25 pour le déjeuner ». Ce qu’elle note t’attend dans la boîte de réception.",
  como: "Comment la connecter",
  copiar: "Copier",
  copiada: "Copiée",
  copiarPista: "Copie l’adresse du connecteur",
  notaChatGPT: "Nécessite un abonnement payant à ChatGPT et l’activation de son mode développeur.",
  pie: "Gratuit. Tu peux la déconnecter quand tu veux.",
  pasos: {
    claude: [
      "Dans Claude, va dans Réglages → Connecteurs → Ajouter un connecteur personnalisé.",
      "Nomme-le « Yala » et colle cette adresse :",
      "Touche Connecter, accepte l’autorisation de Yala et connecte-toi avec Apple ou Google.",
    ],
    chatgpt: [
      "Dans ChatGPT, va dans Réglages → Apps et connecteurs → Réglages avancés et active le mode développeur.",
      "Crée un connecteur nommé « Yala », avec authentification OAuth, et colle cette adresse :",
      "Accepte l’autorisation de Yala et connecte-toi avec Apple ou Google.",
    ],
    grok: [
      "Dans Grok, cherche l’option pour ajouter un connecteur personnalisé (MCP).",
      "Nomme-le « Yala » et colle cette adresse :",
      "Accepte l’autorisation de Yala et connecte-toi avec Apple ou Google.",
    ],
  },
};

const L_it: Textos = {
  tarjeta: "Segna dalla tua IA",
  tarjetaTexto: "Di’ a Claude, ChatGPT o Grok «segna 25 per il pranzo» e arriva qui.",
  conectar: "Collega",
  titulo: "Collega la tua IA",
  texto: "Chiedile delle tue spese o dille «segna 25 per il pranzo». Quello che segna ti aspetta nella Posta in arrivo.",
  como: "Come collegarla",
  copiar: "Copia",
  copiada: "Copiato",
  copiarPista: "Copia l’indirizzo del connettore",
  notaChatGPT: "Serve un piano a pagamento di ChatGPT e attivare la sua modalità sviluppatore.",
  pie: "Gratis. Puoi scollegarla quando vuoi.",
  pasos: {
    claude: [
      "In Claude, vai su Impostazioni → Connettori → Aggiungi connettore personalizzato.",
      "Chiamalo «Yala» e incolla questo indirizzo:",
      "Tocca Collega, accetta l’autorizzazione di Yala e accedi con Apple o Google.",
    ],
    chatgpt: [
      "In ChatGPT, vai su Impostazioni → App e connettori → Impostazioni avanzate e attiva la modalità sviluppatore.",
      "Crea un connettore chiamato «Yala», con autenticazione OAuth, e incolla questo indirizzo:",
      "Accetta l’autorizzazione di Yala e accedi con Apple o Google.",
    ],
    grok: [
      "In Grok, cerca l’opzione per aggiungere un connettore personalizzato (MCP).",
      "Chiamalo «Yala» e incolla questo indirizzo:",
      "Accetta l’autorizzazione di Yala e accedi con Apple o Google.",
    ],
  },
};

const L_ja: Textos = {
  tarjeta: "AIから記録",
  tarjetaTexto: "Claude、ChatGPT、Grokに「ランチに25と記録して」と頼むと、ここに届きます。",
  conectar: "接続",
  titulo: "AIを接続",
  texto: "支出について質問したり、「ランチに25と記録して」と頼んだりできます。記録した内容は受信箱で待っています。",
  como: "接続方法",
  copiar: "コピー",
  copiada: "コピーしました",
  copiarPista: "コネクタのアドレスをコピーします",
  notaChatGPT: "ChatGPTの有料プランと開発者モードの有効化が必要です。",
  pie: "無料です。いつでも接続を解除できます。",
  pasos: {
    claude: [
      "Claudeで「設定」→「コネクタ」→「カスタムコネクタを追加」を開きます。",
      "名前を「Yala」にして、このアドレスを貼り付けます：",
      "「接続」をタップし、Yalaの許可を承認して、AppleまたはGoogleでサインインします。",
    ],
    chatgpt: [
      "ChatGPTで「設定」→「アプリとコネクタ」→「詳細設定」を開き、開発者モードをオンにします。",
      "OAuth認証で「Yala」という名前のコネクタを作成し、このアドレスを貼り付けます：",
      "Yalaの許可を承認し、AppleまたはGoogleでサインインします。",
    ],
    grok: [
      "Grokで、カスタムコネクタ（MCP）を追加するオプションを探します。",
      "名前を「Yala」にして、このアドレスを貼り付けます：",
      "Yalaの許可を承認し、AppleまたはGoogleでサインインします。",
    ],
  },
};

const L_nl: Textos = {
  tarjeta: "Noteer via je AI",
  tarjetaTexto: "Zeg tegen Claude, ChatGPT of Grok ‘noteer 25 voor lunch’ en het komt hier binnen.",
  conectar: "Koppelen",
  titulo: "Koppel je AI",
  texto: "Vraag haar naar je uitgaven of zeg ‘noteer 25 voor lunch’. Wat ze noteert, wacht op je in de inbox.",
  como: "Zo koppel je haar",
  copiar: "Kopiëren",
  copiada: "Gekopieerd",
  copiarPista: "Kopieert het adres van de connector",
  notaChatGPT: "Vereist een betaald ChatGPT-abonnement en de ontwikkelaarsmodus.",
  pie: "Gratis. Je kunt haar loskoppelen wanneer je wilt.",
  pasos: {
    claude: [
      "Ga in Claude naar Instellingen → Connectors → Aangepaste connector toevoegen.",
      "Noem hem ‘Yala’ en plak dit adres:",
      "Tik op Verbinden, accepteer de toestemming van Yala en log in met Apple of Google.",
    ],
    chatgpt: [
      "Ga in ChatGPT naar Instellingen → Apps en connectors → Geavanceerde instellingen en zet de ontwikkelaarsmodus aan.",
      "Maak een connector ‘Yala’ met OAuth-verificatie en plak dit adres:",
      "Accepteer de toestemming van Yala en log in met Apple of Google.",
    ],
    grok: [
      "Zoek in Grok de optie om een aangepaste connector (MCP) toe te voegen.",
      "Noem hem ‘Yala’ en plak dit adres:",
      "Accepteer de toestemming van Yala en log in met Apple of Google.",
    ],
  },
};

const L_pl: Textos = {
  tarjeta: "Zapisuj przez AI",
  tarjetaTexto: "Powiedz Claude, ChatGPT lub Grok „zapisz 25 za obiad”, a trafi tutaj.",
  conectar: "Połącz",
  titulo: "Połącz swoją AI",
  texto: "Zapytaj ją o swoje wydatki albo powiedz „zapisz 25 za obiad”. To, co zapisze, czeka na Ciebie w Skrzynce.",
  como: "Jak ją połączyć",
  copiar: "Kopiuj",
  copiada: "Skopiowano",
  copiarPista: "Kopiuje adres konektora",
  notaChatGPT: "Wymaga płatnego planu ChatGPT i włączenia trybu dewelopera.",
  pie: "Za darmo. Możesz ją odłączyć, kiedy chcesz.",
  pasos: {
    claude: [
      "W Claude otwórz Ustawienia → Konektory → Dodaj własny konektor.",
      "Nazwij go „Yala” i wklej ten adres:",
      "Stuknij Połącz, zaakceptuj uprawnienia Yala i zaloguj się przez Apple lub Google.",
    ],
    chatgpt: [
      "W ChatGPT otwórz Ustawienia → Aplikacje i konektory → Ustawienia zaawansowane i włącz tryb dewelopera.",
      "Utwórz konektor o nazwie „Yala” z uwierzytelnianiem OAuth i wklej ten adres:",
      "Zaakceptuj uprawnienia Yala i zaloguj się przez Apple lub Google.",
    ],
    grok: [
      "W Grok poszukaj opcji dodania własnego konektora (MCP).",
      "Nazwij go „Yala” i wklej ten adres:",
      "Zaakceptuj uprawnienia Yala i zaloguj się przez Apple lub Google.",
    ],
  },
};

const L_pt: Textos = {
  tarjeta: "Anote pela sua IA",
  tarjetaTexto: "Diga ao Claude, ChatGPT ou Grok “anota 25 de almoço” e chega aqui.",
  conectar: "Conectar",
  titulo: "Conecte sua IA",
  texto: "Pergunte sobre seus gastos ou diga “anota 25 de almoço”. O que ela anotar espera por você na Caixa de entrada.",
  como: "Como conectar",
  copiar: "Copiar",
  copiada: "Copiado",
  copiarPista: "Copia o endereço do conector",
  notaChatGPT: "Precisa de um plano pago do ChatGPT e de ativar o modo desenvolvedor.",
  pie: "Grátis. Você pode desconectar quando quiser.",
  pasos: {
    claude: [
      "No Claude, vá em Configurações → Conectores → Adicionar conector personalizado.",
      "Dê o nome “Yala” e cole este endereço:",
      "Toque em Conectar, aceite a permissão do Yala e entre com a Apple ou o Google.",
    ],
    chatgpt: [
      "No ChatGPT, vá em Configurações → Apps e conectores → Configurações avançadas e ative o modo desenvolvedor.",
      "Crie um conector chamado “Yala”, com autenticação OAuth, e cole este endereço:",
      "Aceite a permissão do Yala e entre com a Apple ou o Google.",
    ],
    grok: [
      "No Grok, procure a opção para adicionar um conector personalizado (MCP).",
      "Dê o nome “Yala” e cole este endereço:",
      "Aceite a permissão do Yala e entre com a Apple ou o Google.",
    ],
  },
};

const L_pt_BR: Textos = {
  tarjeta: "Anote pela sua IA",
  tarjetaTexto: "Diga ao Claude, ChatGPT ou Grok “anota 25 de almoço” e chega aqui.",
  conectar: "Conectar",
  titulo: "Conecte sua IA",
  texto: "Pergunte sobre seus gastos ou diga “anota 25 de almoço”. O que ela anotar espera por você na Caixa de entrada.",
  como: "Como conectar",
  copiar: "Copiar",
  copiada: "Copiado",
  copiarPista: "Copia o endereço do conector",
  notaChatGPT: "Precisa de um plano pago do ChatGPT e de ativar o modo desenvolvedor.",
  pie: "Grátis. Você pode desconectar quando quiser.",
  pasos: {
    claude: [
      "No Claude, vá em Configurações → Conectores → Adicionar conector personalizado.",
      "Dê o nome “Yala” e cole este endereço:",
      "Toque em Conectar, aceite a permissão do Yala e entre com a Apple ou o Google.",
    ],
    chatgpt: [
      "No ChatGPT, vá em Configurações → Apps e conectores → Configurações avançadas e ative o modo desenvolvedor.",
      "Crie um conector chamado “Yala”, com autenticação OAuth, e cole este endereço:",
      "Aceite a permissão do Yala e entre com a Apple ou o Google.",
    ],
    grok: [
      "No Grok, procure a opção para adicionar um conector personalizado (MCP).",
      "Dê o nome “Yala” e cole este endereço:",
      "Aceite a permissão do Yala e entre com a Apple ou o Google.",
    ],
  },
};

const L_pt_PT: Textos = {
  tarjeta: "Aponta a partir da tua IA",
  tarjetaTexto: "Diz ao Claude, ChatGPT ou Grok “aponta 25 de almoço” e chega aqui.",
  conectar: "Ligar",
  titulo: "Liga a tua IA",
  texto: "Pergunta-lhe pelos teus gastos ou diz “aponta 25 de almoço”. O que ela apontar espera por ti na Caixa de entrada.",
  como: "Como ligar",
  copiar: "Copiar",
  copiada: "Copiado",
  copiarPista: "Copia o endereço do conector",
  notaChatGPT: "Precisa de um plano pago do ChatGPT e de ativar o modo de programador.",
  pie: "Grátis. Podes desligá-la quando quiseres.",
  pasos: {
    claude: [
      "No Claude, vai a Definições → Conectores → Adicionar conector personalizado.",
      "Dá-lhe o nome “Yala” e cola este endereço:",
      "Toca em Ligar, aceita a permissão do Yala e inicia sessão com a Apple ou a Google.",
    ],
    chatgpt: [
      "No ChatGPT, vai a Definições → Apps e conectores → Definições avançadas e ativa o modo de programador.",
      "Cria um conector chamado “Yala”, com autenticação OAuth, e cola este endereço:",
      "Aceita a permissão do Yala e inicia sessão com a Apple ou a Google.",
    ],
    grok: [
      "No Grok, procura a opção para adicionar um conector personalizado (MCP).",
      "Dá-lhe o nome “Yala” e cola este endereço:",
      "Aceita a permissão do Yala e inicia sessão com a Apple ou a Google.",
    ],
  },
};

const L_zh_Hans: Textos = {
  tarjeta: "用 AI 记账",
  tarjetaTexto: "对 Claude、ChatGPT 或 Grok 说“记一笔午餐 25”，就会出现在这里。",
  conectar: "连接",
  titulo: "连接你的 AI",
  texto: "问它你的开销，或者说“记一笔午餐 25”。它记下的内容会在收件箱里等你。",
  como: "如何连接",
  copiar: "复制",
  copiada: "已复制",
  copiarPista: "复制连接器地址",
  notaChatGPT: "需要 ChatGPT 付费方案并开启开发者模式。",
  pie: "免费。你可以随时断开连接。",
  pasos: {
    claude: [
      "在 Claude 中，前往“设置”→“连接器”→“添加自定义连接器”。",
      "将它命名为“Yala”，然后粘贴这个地址：",
      "轻点“连接”，接受 Yala 的授权，然后用 Apple 或 Google 登录。",
    ],
    chatgpt: [
      "在 ChatGPT 中，前往“设置”→“应用和连接器”→“高级设置”，开启开发者模式。",
      "创建一个名为“Yala”的连接器，选择 OAuth 认证，然后粘贴这个地址：",
      "接受 Yala 的授权，然后用 Apple 或 Google 登录。",
    ],
    grok: [
      "在 Grok 中，找到添加自定义连接器（MCP）的选项。",
      "将它命名为“Yala”，然后粘贴这个地址：",
      "接受 Yala 的授权，然后用 Apple 或 Google 登录。",
    ],
  },
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": L_es_419,
  "es-AR": L_es_AR,
  "es-ES": L_es_ES,
  en: L_en,
  "en-GB": L_en_GB,
  de: L_de,
  fr: L_fr,
  it: L_it,
  ja: L_ja,
  nl: L_nl,
  pl: L_pl,
  pt: L_pt,
  "pt-BR": L_pt_BR,
  "pt-PT": L_pt_PT,
  "zh-Hans": L_zh_Hans,
};

export const tConectaIA = deArea(TEXTOS);
