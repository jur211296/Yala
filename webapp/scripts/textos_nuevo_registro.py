#!/usr/bin/env python3
"""Genera los textos de Nuevo registro que ya existen en la app, y las palabras de cada día de sus categorías.

Uso, desde `webapp/`: python3 scripts/textos_nuevo_registro.py

Escribe `src/client/i18n/areas/nuevo-registro.ts` y `src/client/app/apuntar/palabrasDeCategoria.ts` con lo de
`Yala/Resources/<idioma>.lproj`. Lo que la app no dice está abajo, en PROPIOS, con sus 16 idiomas.
"""
import json
import re
from pathlib import Path

WEB = Path(__file__).resolve().parents[1]
RECURSOS = WEB.parent / "Yala" / "Resources"
IDIOMAS = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "pt", "pt-BR", "pt-PT", "fr", "de", "it", "nl", "pl", "ja", "zh-Hans"]
LINEA = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', re.M)
SEMILLAS = "restaurants delivery supermarkets rideshare publicTransport fuel parking pharmacy health clothing tech gifts beauty rent utilities phone streaming bars shows travel fitness education petFood salary".split()

# nombre en la web → (clave de la app, nombres de los parámetros)
DE_LA_APP = {
    "paraGuardarFalta": ("l2d.missing.toSave", "x"),
    "faltaMonto": ("l2d.missing.amount", ""),
    "faltaCuenta": ("l2d.missing.account", ""),
    "faltaCategoria": ("l2d.missing.category", ""),
    "faltaOrigen": ("l2d.missing.sourceAccount", ""),
    "faltaDestino": ("l2d.missing.destinationAccount", ""),
    "dosDistintas": ("l2d.missing.twoDifferentAccounts", ""),
    "descartarRegistro": ("l2d.discard.title", ""),
    "descartarFavorito": ("asistenteFavorito.discard.title", ""),
    "descartarCambios": ("inbox.discardChangesTitle", ""),
    "sePierden": ("inbox.discardChangesMessage", ""),
    "descartar": ("inbox.discardChanges", ""),
    "seguir": ("inbox.keepEditing", ""),
    "recuperado": ("l2d.draft.restored", ""),
    "deCero": ("l2d.draft.startOver", ""),
    "gastoGuardado": ("l2d.saved.expense", "x"),
    "ingresoGuardado": ("l2d.saved.income", "x"),
    "transferenciaGuardada": ("l2d.saved.transfer", "x"),
    "cambiosGuardados": ("l2d.saved.changes", ""),
    "editar": ("action.edit", ""),
    "deshacer": ("cuentas24.archivadas.deshacer", ""),
    "recientes": ("transaction.recents", ""),
    "nuevaCuenta": ("account.new", ""),
    "nuevaEtiqueta": ("tag.new", ""),
    "origen": ("transaction.sourceAccount", ""),
    "destino": ("transaction.destinationAccount", ""),
    "agregarOtro": ("nr.addAnother", ""),
    "guardarCon": ("nr.save.withAmount", "x"),
    "enCuotas": ("cuotasTarjeta.a11y.inInstallments", ""),
    "atajos": ("transaction.descriptionHint", ""),
    "compartirQuitaMiParte": ("accesoCompartido.miParteNuevo", ""),
    "compartirCon": ("accesoCompartido.hojaTitulo", ""),
    "sinGrupos": ("accesoCompartido.vacioGrupo", ""),
    "atras": ("action.back", ""),
    "siguiente": ("action.next", ""),
    "total": ("transaction.total", ""),
    # Leer con IA
    "leiVarios": ("image.entry.reviewTitleMany", "n"),
    "marcarTodos": ("voice.review.selectAll", ""),
    "quitarTodos": ("voice.review.deselectAll", ""),
    "marcados": ("voice.review.selectedOf", "n,m"),
    "guardarMarcados": ("voice.review.saveSelected", "n,x"),
    "incluir": ("voice.review.includeA11y", "x"),
    "completa": ("voice.review.missingHint", ""),
    "fallaUna": ("image.entry.photoFailedOne", ""),
    "fallanVarias": ("image.entry.photoFailedMany", "n"),
    "leyendoFoto": ("image.entry.readingProgress", "n,m"),
    "claveTitulo": ("image.entry.password.title", ""),
    "claveNota": ("image.entry.password.message", ""),
    "claveCampo": ("image.entry.password.field", ""),
    "claveAbrir": ("image.entry.password.open", ""),
    "claveMala": ("image.entry.password.wrong", ""),
    "clavePista": ("image.entry.passwordHint", ""),
    "paginaFuera": ("image.entry.pagesLeftOutOne", "m"),
    "paginasFuera": ("image.entry.pagesLeftOutMany", "n,m"),
    "fotosFueraDia": ("image.entry.dailyLimitLeftOutMany", "n"),
    "fotosFueraPrueba": ("image.entry.trialLeftOutMany", "n"),
    "archivoNoAbre": ("image.entry.failure.unreadableFile.message", ""),
    # El asistente de favoritos
    "aSePierde": ("asistente.discard.message", ""),
    "aPaso": ("asistente.stepOf", "n,m"),
    "aFormulario": ("asistente.useForm", ""),
    "aTipo": ("asistenteFavorito.kind.question", ""),
    "aTipoNota": ("asistenteFavorito.kind.detail", ""),
    "aGasto": ("asistenteFavorito.kind.hint.expense", ""),
    "aIngreso": ("asistenteFavorito.kind.hint.income", ""),
    "aTransferencia": ("asistenteFavorito.kind.hint.transfer", ""),
    "aCategoria": ("asistenteFavorito.category.question", ""),
    "aCategoriaNota": ("asistenteFavorito.category.detail", ""),
    "aOtraCategoria": ("asistenteFavorito.category.other", ""),
    "aSinCategoria": ("asistenteFavorito.category.none", ""),
    "aAlUsarlo": ("asistenteFavorito.category.noneHint", ""),
    "aNombre": ("asistenteFavorito.name.question", ""),
    "aNombreNota": ("asistenteFavorito.name.detail", ""),
    "aMontoGasto": ("asistenteFavorito.amount.question.expense", ""),
    "aMontoIngreso": ("asistenteFavorito.amount.question.income", ""),
    "aMontoTransferencia": ("asistenteFavorito.amount.question.transfer", ""),
    "aMontoNota": ("asistenteFavorito.amount.detail", ""),
    "aCuentaGasto": ("asistenteFavorito.account.question.expense", ""),
    "aCuentaIngreso": ("asistenteFavorito.account.question.income", ""),
    "aCuentaTransferencia": ("asistenteFavorito.account.question.transfer", ""),
    "aCuentaNota": ("asistenteFavorito.account.detail", ""),
    "aSinCuenta": ("asistenteFavorito.account.none", ""),
    "aDestino": ("asistenteFavorito.destination.question", ""),
    "aDestinoNota": ("asistenteFavorito.destination.detail", ""),
    "aResumen": ("asistenteFavorito.summary.question", ""),
    "aResumenNota": ("asistenteFavorito.summary.detail", ""),
    "aMontoVacio": ("asistenteFavorito.summary.amountEmpty", ""),
    "aCrear": ("asistenteFavorito.create", ""),
}

# Lo que la app no dice. Un idioma ausente toma el de su familia (`FAMILIA`).
FAMILIA = {"es-419": "es", "es-AR": "es", "es-ES": "es", "en-GB": "en", "pt": "pt-BR", "pt-PT": "pt-BR"}
PROPIOS = {
    "crearEtiqueta": ("x", {
        "es": "Crear «{x}»", "en": "Create “{x}”", "en-GB": "Create ‘{x}’", "pt-BR": "Criar “{x}”", "pt-PT": "Criar «{x}»", "fr": "Créer « {x} »",
        "de": "„{x}“ anlegen", "it": "Crea «{x}»", "nl": "‘{x}’ maken", "pl": "Utwórz „{x}”", "ja": "「{x}」を作成", "zh-Hans": "新建“{x}”"}),
    "etiquetaNoCreada": ("", {
        "es": "No se pudo crear la etiqueta. Inténtalo de nuevo.", "es-AR": "No se pudo crear la etiqueta. Intentalo de nuevo.", "en": "Couldn't create the tag. Try again.",
        "pt-BR": "Não deu para criar a etiqueta. Tente de novo.", "pt-PT": "Não foi possível criar a etiqueta. Tenta de novo.", "fr": "Impossible de créer l’étiquette. Réessaie.",
        "de": "Das Tag ließ sich nicht anlegen. Versuch es noch einmal.", "it": "Impossibile creare l’etichetta. Riprova.", "nl": "De tag kon niet worden gemaakt. Probeer het opnieuw.",
        "pl": "Nie udało się utworzyć tagu. Spróbuj ponownie.", "ja": "タグを作成できませんでした。もう一度お試しください。", "zh-Hans": "无法创建标签，请重试。"}),
    "elegirFotos": ("", {
        "es": "Elegir fotos o PDF", "en": "Choose photos or PDF", "pt-BR": "Escolher fotos ou PDF", "fr": "Choisir des photos ou un PDF", "de": "Fotos oder PDF wählen",
        "it": "Scegli foto o PDF", "nl": "Foto’s of pdf kiezen", "pl": "Wybierz zdjęcia lub PDF", "ja": "写真またはPDFを選ぶ", "zh-Hans": "选择照片或 PDF"}),
    "agregarFotos": ("", {
        "es": "Agregar más", "es-ES": "Añadir más", "en": "Add more", "pt-BR": "Adicionar mais", "fr": "En ajouter", "de": "Weitere hinzufügen",
        "it": "Aggiungi altre", "nl": "Meer toevoegen", "pl": "Dodaj więcej", "ja": "さらに追加", "zh-Hans": "继续添加"}),
    "fotosPista": ("", {
        "es": "Hasta 10 fotos o páginas a la vez, también de un PDF con contraseña. Se preparan en tu navegador antes de enviarlas.",
        "en": "Up to 10 photos or pages at once, even from a password-protected PDF. They're prepared in your browser before they're sent.",
        "pt-BR": "Até 10 fotos ou páginas por vez, também de um PDF com senha. Elas são preparadas no seu navegador antes do envio.",
        "pt-PT": "Até 10 fotos ou páginas de cada vez, também de um PDF com palavra-passe. São preparadas no teu navegador antes do envio.",
        "fr": "Jusqu’à 10 photos ou pages à la fois, même d’un PDF avec mot de passe. Elles sont préparées dans ton navigateur avant l’envoi.",
        "de": "Bis zu 10 Fotos oder Seiten auf einmal, auch aus einem PDF mit Passwort. Sie werden vor dem Senden in deinem Browser vorbereitet.",
        "it": "Fino a 10 foto o pagine alla volta, anche da un PDF con password. Vengono preparate nel browser prima dell’invio.",
        "nl": "Tot 10 foto’s of pagina’s tegelijk, ook uit een pdf met wachtwoord. Ze worden in je browser voorbereid voordat ze worden verstuurd.",
        "pl": "Do 10 zdjęć lub stron naraz, także z PDF-a z hasłem. Są przygotowywane w przeglądarce przed wysłaniem.",
        "ja": "写真またはページは一度に10枚まで。パスワード付きPDFにも対応しています。送信前にブラウザで準備されます。",
        "zh-Hans": "每次最多 10 张照片或 10 页，也支持有密码的 PDF。发送前会先在浏览器中处理。"}),
    "fotoN": ("n", {
        "es": "Foto {n}", "en": "Photo {n}", "pt-BR": "Foto {n}", "fr": "Photo {n}", "de": "Foto {n}", "it": "Foto {n}", "nl": "Foto {n}", "pl": "Zdjęcie {n}", "ja": "写真{n}", "zh-Hans": "照片 {n}"}),
    "paginaN": ("n,x", {
        "es": "Página {n} de {x}", "en": "Page {n} of {x}", "pt-BR": "Página {n} de {x}", "fr": "Page {n} de {x}", "de": "Seite {n} von {x}", "it": "Pagina {n} di {x}",
        "nl": "Pagina {n} van {x}", "pl": "Strona {n} z {x}", "ja": "{x} の{n}ページ", "zh-Hans": "{x} 第 {n} 页"}),
    "quitar": ("x", {
        "es": "Quitar {x}", "en": "Remove {x}", "pt-BR": "Remover {x}", "fr": "Retirer {x}", "de": "{x} entfernen", "it": "Rimuovi {x}", "nl": "{x} verwijderen",
        "pl": "Usuń: {x}", "ja": "{x}を外す", "zh-Hans": "移除{x}"}),
    "noLeida": ("", {
        "es": "No se leyó", "en": "Not read", "pt-BR": "Não foi lida", "fr": "Non lue", "de": "Nicht gelesen", "it": "Non letta", "nl": "Niet gelezen", "pl": "Nieodczytane", "ja": "読み取れませんでした", "zh-Hans": "未读取"}),
    "fotoFueraDia": ("", {
        "es": "Llegaste al límite de hoy: quedó 1 sin leer.", "en": "You've reached today's limit: 1 wasn't read.", "pt-BR": "Você chegou ao limite de hoje: 1 ficou sem ler.",
        "pt-PT": "Chegaste ao limite de hoje: 1 ficou por ler.", "fr": "Limite du jour atteinte : 1 n’a pas été lue.", "de": "Tageslimit erreicht: 1 wurde nicht gelesen.",
        "it": "Hai raggiunto il limite di oggi: 1 non è stata letta.", "nl": "Je hebt de limiet van vandaag bereikt: 1 is niet gelezen.", "pl": "Osiągnięto dzisiejszy limit: 1 nieodczytane.",
        "ja": "本日の上限に達しました。1枚が未読です。", "zh-Hans": "已达今日上限：还有 1 张未读取。"}),
    "demasiadas": ("m", {
        "es": "Se leen hasta {m} por vez. Las demás no se agregaron.", "es-ES": "Se leen hasta {m} cada vez. Las demás no se han añadido.", "en": "Up to {m} are read at a time. The rest weren't added.",
        "pt-BR": "São lidas até {m} por vez. As outras não foram adicionadas.", "fr": "Jusqu’à {m} à la fois. Les autres n’ont pas été ajoutées.", "de": "Es werden bis zu {m} auf einmal gelesen. Der Rest wurde nicht hinzugefügt.",
        "it": "Se ne leggono fino a {m} alla volta. Le altre non sono state aggiunte.", "nl": "Er worden er maximaal {m} tegelijk gelezen. De rest is niet toegevoegd.", "pl": "Naraz odczytujemy do {m}. Pozostałych nie dodano.",
        "ja": "一度に読み取れるのは{m}枚までです。残りは追加されませんでした。", "zh-Hans": "每次最多读取 {m} 张，其余未添加。"}),
    "heic": ("x", {
        "es": "{x} es una foto HEIC, el formato del iPhone, y este navegador no la abre. En la Mac, ábrela en Vista Previa y expórtala como JPG. Para que salgan así desde el iPhone: Configuración › Cámara › Formatos › Más compatible.",
        "es-ES": "{x} es una foto HEIC, el formato del iPhone, y este navegador no la abre. En el Mac, ábrela en Vista Previa y expórtala como JPG. Para que salgan así desde el iPhone: Ajustes › Cámara › Formatos › Más compatible.",
        "es-AR": "{x} es una foto HEIC, el formato del iPhone, y este navegador no la abre. En la Mac, abrila en Vista Previa y exportala como JPG. Para que salgan así desde el iPhone: Configuración › Cámara › Formatos › Más compatible.",
        "en": "{x} is a HEIC photo, the iPhone format, and this browser can't open it. On a Mac, open it in Preview and export it as JPG. To shoot in JPG on your iPhone: Settings › Camera › Formats › Most Compatible.",
        "pt-BR": "{x} é uma foto HEIC, o formato do iPhone, e este navegador não a abre. No Mac, abra-a na Pré-Visualização e exporte como JPG. Para que já saiam assim do iPhone: Ajustes › Câmera › Formatos › Mais Compatível.",
        "pt-PT": "{x} é uma foto HEIC, o formato do iPhone, e este navegador não a abre. No Mac, abre-a na Pré-visualização e exporta-a como JPG. Para saírem assim do iPhone: Definições › Câmara › Formatos › Mais compatível.",
        "fr": "{x} est une photo HEIC, le format de l’iPhone, et ce navigateur ne l’ouvre pas. Sur Mac, ouvre-la dans Aperçu et exporte-la en JPG. Pour les prendre ainsi sur l’iPhone : Réglages › Appareil photo › Formats › Le plus compatible.",
        "de": "{x} ist ein HEIC-Foto, das iPhone-Format, und dieser Browser kann es nicht öffnen. Öffne es am Mac in der Vorschau und exportiere es als JPG. Damit das iPhone gleich so speichert: Einstellungen › Kamera › Formate › Maximale Kompatibilität.",
        "it": "{x} è una foto HEIC, il formato dell’iPhone, e questo browser non la apre. Sul Mac, aprila in Anteprima ed esportala come JPG. Per scattarle così dall’iPhone: Impostazioni › Fotocamera › Formati › Più compatibile.",
        "nl": "{x} is een HEIC-foto, het iPhone-formaat, en deze browser kan die niet openen. Open de foto op een Mac in Voorvertoning en exporteer als JPG. Zo maakt je iPhone ze meteen: Instellingen › Camera › Structuren › Meest compatibel.",
        "pl": "{x} to zdjęcie HEIC, format iPhone’a, i ta przeglądarka go nie otwiera. Na Macu otwórz je w Podglądzie i wyeksportuj jako JPG. Aby iPhone od razu tak zapisywał: Ustawienia › Aparat › Formaty › Najbardziej zgodny.",
        "ja": "{x} はiPhoneのHEIC形式の写真で、このブラウザでは開けません。Macの「プレビュー」で開いてJPGで書き出してください。iPhoneで最初からJPGにするには：設定 › カメラ › フォーマット › 互換性優先。",
        "zh-Hans": "{x} 是 iPhone 的 HEIC 格式照片，此浏览器无法打开。请在 Mac 的“预览”中打开并导出为 JPG。要让 iPhone 直接保存为 JPG：设置 › 相机 › 格式 › 兼容性最佳。"}),
    "noAbre": ("x", {
        "es": "No se pudo abrir {x}. Prueba con otra foto.", "es-AR": "No se pudo abrir {x}. Probá con otra foto.", "en": "Couldn't open {x}. Try another photo.", "pt-BR": "Não deu para abrir {x}. Tente com outra foto.",
        "pt-PT": "Não foi possível abrir {x}. Tenta com outra foto.", "fr": "Impossible d’ouvrir {x}. Essaie une autre photo.", "de": "{x} ließ sich nicht öffnen. Versuch ein anderes Foto.", "it": "Impossibile aprire {x}. Prova con un’altra foto.",
        "nl": "{x} kon niet worden geopend. Probeer een andere foto.", "pl": "Nie udało się otworzyć {x}. Spróbuj z innym zdjęciem.", "ja": "{x} を開けませんでした。別の写真をお試しください。", "zh-Hans": "无法打开 {x}，请换一张照片。"}),
    "preparando": ("", {
        "es": "Preparando…", "en": "Preparing…", "pt-BR": "Preparando…", "pt-PT": "A preparar…", "fr": "Préparation…", "de": "Wird vorbereitet…", "it": "Preparazione…", "nl": "Voorbereiden…", "pl": "Przygotowywanie…", "ja": "準備中…", "zh-Hans": "正在准备…"}),
    "reintentarNoLeidas": ("", {
        "es": "Reintentar solo esas", "en": "Retry only those", "pt-BR": "Tentar só essas de novo", "fr": "Réessayer seulement celles-là", "de": "Nur diese erneut versuchen", "it": "Riprova solo quelle", "nl": "Alleen die opnieuw proberen",
        "pl": "Ponów tylko te", "ja": "それだけ再試行", "zh-Hans": "仅重试这些"}),
    "vozHasta": ("", {
        "es": "Hasta 2 minutos por nota.", "en": "Up to 2 minutes per note.", "pt-BR": "Até 2 minutos por nota.", "fr": "Jusqu’à 2 minutes par note.", "de": "Bis zu 2 Minuten pro Notiz.", "it": "Fino a 2 minuti per nota.", "nl": "Tot 2 minuten per notitie.",
        "pl": "Do 2 minut na notatkę.", "ja": "1件につき2分まで。", "zh-Hans": "每条语音最长 2 分钟。"}),
    "vozQuedan": ("n", {
        "es": "Quedan {n} s: a los 2 minutos se detiene sola.", "en": "{n} s left: it stops on its own at 2 minutes.", "pt-BR": "Faltam {n} s: aos 2 minutos ela para sozinha.", "fr": "Encore {n} s : elle s’arrête toute seule à 2 minutes.",
        "de": "Noch {n} s: Bei 2 Minuten stoppt sie von selbst.", "it": "Restano {n} s: a 2 minuti si ferma da sola.", "nl": "Nog {n} s: bij 2 minuten stopt de opname vanzelf.", "pl": "Zostało {n} s: po 2 minutach zatrzyma się samo.",
        "ja": "残り{n}秒。2分で自動的に止まります。", "zh-Hans": "还剩 {n} 秒：满 2 分钟会自动停止。"}),
    "vozTope": ("", {
        "es": "Llegaste a los 2 minutos y la nota se detuvo. Lee lo que dijiste y graba otra: se suma a esta.", "es-AR": "Llegaste a los 2 minutos y la nota se detuvo. Leé lo que dijiste y grabá otra: se suma a esta.",
        "es-ES": "Has llegado a los 2 minutos y la nota se ha detenido. Lee lo que has dicho y graba otra: se suma a esta.", "en": "You reached 2 minutes and the note stopped. Read what you said and record another: it's added to this one.",
        "pt-BR": "Você chegou aos 2 minutos e a nota parou. Leia o que disse e grave outra: ela se soma a esta.", "pt-PT": "Chegaste aos 2 minutos e a nota parou. Lê o que disseste e grava outra: junta-se a esta.",
        "fr": "Tu as atteint 2 minutes et la note s’est arrêtée. Fais lire ce que tu as dit et enregistre-en une autre : elle s’ajoute.", "de": "2 Minuten sind erreicht und die Notiz wurde gestoppt. Lies das Gesagte ein und nimm eine weitere auf: Sie kommt dazu.",
        "it": "Hai raggiunto i 2 minuti e la nota si è fermata. Leggi ciò che hai detto e registrane un’altra: si aggiunge a questa.", "nl": "Je zit op 2 minuten en de notitie is gestopt. Laat lezen wat je zei en neem er nog een op: die komt erbij.",
        "pl": "Minęły 2 minuty i nagrywanie się zatrzymało. Odczytaj to, co powiedziano, i nagraj kolejną notatkę: zostanie dodana.", "ja": "2分に達したため録音を止めました。ここまでを読み取ってから次を録音すると、続けて追加されます。",
        "zh-Hans": "已满 2 分钟，录音已停止。先读取这段内容，再录一条：会加到这次的结果里。"}),
    "sumarVoz": ("", {
        "es": "Grabar otra y sumarla", "en": "Record another and add it", "pt-BR": "Gravar outra e somar", "fr": "En enregistrer une autre et l’ajouter", "de": "Weitere aufnehmen und dazunehmen", "it": "Registrane un’altra e aggiungila",
        "nl": "Nog een opnemen en toevoegen", "pl": "Nagraj kolejną i dodaj", "ja": "もう1件録音して追加", "zh-Hans": "再录一条并加入"}),
    "sumarFoto": ("", {
        "es": "Agregar otra foto", "es-ES": "Añadir otra foto", "en": "Add another photo", "pt-BR": "Adicionar outra foto", "fr": "Ajouter une autre photo", "de": "Weiteres Foto hinzufügen", "it": "Aggiungi un’altra foto", "nl": "Nog een foto toevoegen",
        "pl": "Dodaj kolejne zdjęcie", "ja": "写真をもう1枚追加", "zh-Hans": "再加一张照片"}),
    "sumarTexto": ("", {
        "es": "Escribir otro y sumarlo", "en": "Write another and add it", "pt-BR": "Escrever outro e somar", "fr": "En écrire un autre et l’ajouter", "de": "Weitere schreiben und dazunehmen", "it": "Scrivine un altro e aggiungilo",
        "nl": "Nog een schrijven en toevoegen", "pl": "Napisz kolejny i dodaj", "ja": "もう1件入力して追加", "zh-Hans": "再写一条并加入"}),
    "volverALoLeido": ("", {
        "es": "Volver a lo leído", "en": "Back to what was read", "pt-BR": "Voltar ao que foi lido", "fr": "Revenir à ce qui a été lu", "de": "Zurück zum Gelesenen", "it": "Torna a ciò che è stato letto", "nl": "Terug naar wat is gelezen",
        "pl": "Wróć do odczytanych", "ja": "読み取り結果に戻る", "zh-Hans": "返回已读取内容"}),
    "arrastra": ("", {
        "es": "Arrastra para cambiar el orden, o usa las flechas. Es el mismo en tu iPhone.", "es-AR": "Arrastrá para cambiar el orden, o usá las flechas. Es el mismo en tu iPhone.", "en": "Drag to reorder, or use the arrows. It's the same order on your iPhone.",
        "pt-BR": "Arraste para mudar a ordem ou use as setas. É a mesma no seu iPhone.", "pt-PT": "Arrasta para mudar a ordem ou usa as setas. É a mesma no teu iPhone.", "fr": "Fais glisser pour changer l’ordre, ou utilise les flèches. C’est le même sur ton iPhone.",
        "de": "Zieh, um die Reihenfolge zu ändern, oder nutze die Pfeile. Auf deinem iPhone ist sie gleich.", "it": "Trascina per cambiare l’ordine o usa le frecce. È lo stesso sul tuo iPhone.", "nl": "Sleep om de volgorde te wijzigen, of gebruik de pijlen. Op je iPhone is die hetzelfde.",
        "pl": "Przeciągnij, aby zmienić kolejność, albo użyj strzałek. Na iPhonie jest taka sama.", "ja": "ドラッグまたは矢印で並べ替えます。iPhoneでも同じ順番になります。", "zh-Hans": "拖动或用箭头调整顺序，iPhone 上的顺序相同。"}),
}


def leer(idioma: str) -> dict[str, str]:
    textos: dict[str, str] = {}
    for f in sorted((RECURSOS / f"{idioma}.lproj").glob("*.strings")):
        for k, v in LINEA.findall(f.read_text(encoding="utf-8")):
            textos.setdefault(k, re.sub(r"\\(.)", lambda m: {"n": "\n"}.get(m[1], m[1]), v))
    return textos


def texto(v: str, params: str) -> str:
    if not params:
        return json.dumps(v, ensure_ascii=False)
    nombres = params.split(",")
    v = v.replace("\\", "\\\\").replace("`", "\\`").replace("${", "\\${")
    siguiente = iter(nombres)
    v = re.sub(r"%(?:(\d)\$)?(?:lld|d|@)", lambda m: "${" + (nombres[int(m[1]) - 1] if m[1] else next(siguiente)) + "}", v)
    v = re.sub(r"\{(\w)\}", r"${\1}", v).replace("$${", "${")
    return f"({', '.join(nombres)}) => `{v}`"


def firma(params: str) -> str:
    return "(" + ", ".join(f"{p}: {'string' if p == 'x' else 'number'}" for p in params.split(",")) + ") => string" if params else "string"


apps = {i: leer(i) for i in IDIOMAS}
salida = [
    "/**",
    " * Textos de Nuevo registro, Favoritos y la lectura con IA que igualan la web con la app (YAL-867).",
    " *",
    " * GENERADO por `scripts/textos_nuevo_registro.py`: no se edita a mano. Casi todos son los de la app, con su misma clave.",
    " */",
    'import { deArea, type PorIdioma } from "./comun";',
    "",
    "export interface NuevoRegistro {",
]
for k, (clave, ps) in DE_LA_APP.items():
    salida += [f"  /** `{clave}`. */", f"  {k}: {firma(ps)};"]
salida += ["  /** `l2d.date.futureDaysNote`, partida por su enlace a Pagos planificados. */", "  diasQueVienen: { antes: string; enlace: string; despues: string };"]
for k, (ps, _) in PROPIOS.items():
    salida.append(f"  {k}: {firma(ps)};")
salida += ["}", "", "export const TEXTOS: PorIdioma<NuevoRegistro> = {"]
for i in IDIOMAS:
    salida.append(f'  {json.dumps(i)}: {{')
    for k, (clave, ps) in DE_LA_APP.items():
        salida.append(f"    {k}: {texto(apps[i][clave], ps)},")
    antes, enlace, despues = re.match(r"(.*)\[(.*)\]\(yala-form://scheduled\)(.*)", apps[i]["l2d.date.futureDaysNote"], re.S).groups()
    salida.append(f"    diasQueVienen: {{ antes: {json.dumps(antes, ensure_ascii=False)}, enlace: {json.dumps(enlace, ensure_ascii=False)}, despues: {json.dumps(despues, ensure_ascii=False)} }},")
    for k, (ps, t) in PROPIOS.items():
        salida.append(f"    {k}: {texto(t.get(i) or t[FAMILIA[i]], ps)},")
    salida.append("  },")
salida += ["};", "", "export const tNuevo = deArea(TEXTOS);", ""]
(WEB / "src/client/i18n/areas/nuevo-registro.ts").write_text("\n".join(salida), encoding="utf-8")

palabras = [
    "/**",
    " * Las palabras de cada día de una categoría sembrada («taxi» → Transporte por app), como `CategoryEverydayWords` de la app.",
    " *",
    " * GENERADO por `scripts/textos_nuevo_registro.py`: no se edita a mano.",
    " */",
    'import type { Lang } from "../../i18n";',
    "",
    "/** Los nombres que puede tener cada semilla: la persona pudo empezar en otro idioma. */",
    "export const NOMBRES: Record<string, readonly string[]> = {",
]
for s in SEMILLAS:
    palabras.append(f"  {s}: {json.dumps(sorted({apps[i][f'subcategory.{s}'] for i in IDIOMAS}), ensure_ascii=False)},")
palabras += ["};", "", "export const PALABRAS: Record<Lang, Record<string, string>> = {"]
for i in IDIOMAS:
    palabras.append(f"  {json.dumps(i)}: {{")
    palabras += [f"    {s}: {json.dumps(apps[i][f'subcategory.words.{s}'], ensure_ascii=False)}," for s in SEMILLAS]
    palabras.append("  },")
palabras += ["};", ""]
(WEB / "src/client/app/apuntar/palabrasDeCategoria.ts").write_text("\n".join(palabras), encoding="utf-8")
print("listo:", len(DE_LA_APP) + len(PROPIOS) + 1, "textos,", len(SEMILLAS), "categorías")
