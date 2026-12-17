/**
 * Textos comunes de la web, y la forma de los textos por área.
 *
 * Desde el lote 1 de la auditoría del 16-dic-2026, los textos nuevos van en `i18n/areas/<área>.ts`: UN archivo por área
 * con los 16 idiomas dentro. Así dos lotes a la vez no editan los mismos 14 archivos. La forma:
 *
 *   const ES = { … };
 *   export const TEXTOS: PorIdioma<typeof ES> = { es: ES, "es-419": ES, "es-AR": { ...ES, … }, … };
 *   export const tPagos = deArea(TEXTOS);
 *
 * `PorIdioma` es un `Record` de los 16: si falta un idioma o una clave, no compila. `test/idiomas.test.ts` recorre la
 * carpeta, así que un área nueva entra sola en sus redes. Antes de inventar un texto, busca la clave en
 * `Yala/Resources/*.lproj`. Y cada vista nueva importa su propio `.css` desde su `.tsx`, no en `app.css`.
 */
import { lang, texts, type Lang } from "../../i18n";

/** Los 16 idiomas de un área. */
export type PorIdioma<T> = Record<Lang, T>;

/** Los textos del área en el idioma de la página (ya cargado: `main.tsx` lo espera antes de importar las pantallas). */
export function deArea<T>(textos: PorIdioma<T>): T {
  return textos[lang()];
}

const ES = {
  /** `panel.syncSignIn.body` de la app. */
  puedeNoEstarAlDia: "Lo que ves aquí puede no estar al día con tu cuenta.",
  /** `connectedBrowsers.closeFailed` de la app. */
  noSeCerro: "No se pudo cerrar. Revisa tu conexión y vuelve a intentarlo.",
  noSeDescarto: "No se pudo descartar. Vuelve a intentarlo.",
  sinCuentas: "No se pudieron cargar tus cuentas o categorías.",
  masDePorRevisar: (n: number) => `Más de ${n} por revisar en tu iPhone`,
  soloRecientes: (n: number) => `Aquí salen los ${n} más recientes. El resto está en la Bandeja de Entrada de tu iPhone.`,
  zonaSupuesta: (tz: string) => `No sabemos tu zona horaria y usamos ${tz}: lo del primer y el último día puede caer en otro período.`,
  divisaSupuesta: (d: string) => `No tienes una divisa principal guardada: usamos ${d}.`,
  futuros: (n: number) => (n === 1 ? "1 movimiento con fecha posterior a hoy no está en tus saldos." : `${n} movimientos con fecha posterior a hoy no están en tus saldos.`),
  saldoSinConvertir: "El saldo de alguna cuenta no está en el total: Yala no reconoce su divisa.",
  movSinConvertir: (n: number) => (n === 1 ? "1 movimiento no está sumado: Yala no reconoce su divisa." : `${n} movimientos no están sumados: Yala no reconoce su divisa.`),
  otroAviso: "Alguna cifra puede estar incompleta. Compruébala en tu iPhone.",
};
export type Comun = typeof ES;

const EN: Comun = {
  puedeNoEstarAlDia: "What you see here may not be up to date with your account.",
  noSeCerro: "Couldn't sign it out. Check your connection and try again.",
  noSeDescarto: "Couldn't discard it. Please try again.",
  sinCuentas: "Couldn't load your accounts or categories.",
  masDePorRevisar: (n) => `More than ${n} to review on your iPhone`,
  soloRecientes: (n) => `These are the ${n} most recent. The rest are in your iPhone's Inbox.`,
  zonaSupuesta: (tz) => `We don't know your time zone, so we use ${tz}: the first and last day may fall in another period.`,
  divisaSupuesta: (d) => `You don't have a main currency saved, so we use ${d}.`,
  futuros: (n) => (n === 1 ? "1 transaction dated after today isn't in your balances." : `${n} transactions dated after today aren't in your balances.`),
  saldoSinConvertir: "One account's balance isn't in the total: Yala doesn't recognize its currency.",
  movSinConvertir: (n) => (n === 1 ? "1 transaction isn't counted: Yala doesn't recognize its currency." : `${n} transactions aren't counted: Yala doesn't recognize their currency.`),
  otroAviso: "Some figures may be incomplete. Check them on your iPhone.",
};

const PT_BR: Comun = {
  puedeNoEstarAlDia: "O que você vê aqui pode não estar atualizado com sua conta.",
  noSeCerro: "Não foi possível encerrar. Verifique sua conexão e tente de novo.",
  noSeDescarto: "Não foi possível descartar. Tente de novo.",
  sinCuentas: "Não foi possível carregar suas contas ou categorias.",
  masDePorRevisar: (n) => `Mais de ${n} para revisar no seu iPhone`,
  soloRecientes: (n) => `Aqui aparecem os ${n} mais recentes. O restante está na Caixa de Entrada do seu iPhone.`,
  zonaSupuesta: (tz) => `Não sabemos o seu fuso horário e usamos ${tz}: o primeiro e o último dia podem cair em outro período.`,
  divisaSupuesta: (d) => `Você não tem uma moeda principal salva: usamos ${d}.`,
  futuros: (n) => (n === 1 ? "1 movimento com data posterior a hoje não está nos seus saldos." : `${n} movimentos com data posterior a hoje não estão nos seus saldos.`),
  saldoSinConvertir: "O saldo de alguma conta não está no total: o Yala não reconhece a moeda dela.",
  movSinConvertir: (n) => (n === 1 ? "1 movimento não foi somado: o Yala não reconhece a moeda dele." : `${n} movimentos não foram somados: o Yala não reconhece a moeda deles.`),
  otroAviso: "Algum número pode estar incompleto. Confira no seu iPhone.",
};

/** Plural polaco: 1, 2-4 (salvo 12-14) y el resto, como en `pl.ts`. */
function pl(n: number, one: string, few: string, many: string): string {
  if (n === 1) return one;
  const d = n % 10;
  const c = n % 100;
  return d >= 2 && d <= 4 && (c < 12 || c > 14) ? few : many;
}

export const TEXTOS: PorIdioma<Comun> = {
  es: ES,
  "es-419": ES,
  "es-AR": {
    ...ES,
    puedeNoEstarAlDia: "Lo que ves acá puede no estar al día con tu cuenta.",
    noSeCerro: "No se pudo cerrar. Revisá tu conexión y volvé a intentarlo.",
    noSeDescarto: "No se pudo descartar. Volvé a intentarlo.",
    soloRecientes: (n) => `Acá salen los ${n} más recientes. El resto está en la Bandeja de Entrada de tu iPhone.`,
    divisaSupuesta: (d) => `No tenés una divisa principal guardada: usamos ${d}.`,
    otroAviso: "Alguna cifra puede estar incompleta. Fijate en tu iPhone.",
  },
  "es-ES": {
    ...ES,
    noSeCerro: "No se ha podido cerrar. Revisa tu conexión y vuelve a intentarlo.",
    noSeDescarto: "No se ha podido descartar. Vuelve a intentarlo.",
    sinCuentas: "No se han podido cargar tus cuentas o categorías.",
  },
  en: EN,
  "en-GB": {
    ...EN,
    saldoSinConvertir: "One account's balance isn't in the total: Yala doesn't recognise its currency.",
    movSinConvertir: (n) => (n === 1 ? "1 transaction isn't counted: Yala doesn't recognise its currency." : `${n} transactions aren't counted: Yala doesn't recognise their currency.`),
  },
  de: {
    puedeNoEstarAlDia: "Was du hier siehst, ist vielleicht nicht auf dem Stand deines Kontos.",
    noSeCerro: "Abmelden fehlgeschlagen. Prüfe deine Verbindung und versuch es noch einmal.",
    noSeDescarto: "Verwerfen fehlgeschlagen. Versuch es noch einmal.",
    sinCuentas: "Deine Konten oder Kategorien konnten nicht geladen werden.",
    masDePorRevisar: (n) => `Mehr als ${n} zum Prüfen auf deinem iPhone`,
    soloRecientes: (n) => `Hier siehst du die ${n} neuesten. Der Rest liegt im Posteingang auf deinem iPhone.`,
    zonaSupuesta: (tz) => `Wir kennen deine Zeitzone nicht und verwenden ${tz}: Der erste und der letzte Tag können in einen anderen Zeitraum fallen.`,
    divisaSupuesta: (d) => `Du hast keine Hauptwährung gespeichert: Wir verwenden ${d}.`,
    futuros: (n) => (n === 1 ? "1 Buchung mit einem Datum nach heute ist nicht in deinen Salden." : `${n} Buchungen mit einem Datum nach heute sind nicht in deinen Salden.`),
    saldoSinConvertir: "Der Saldo eines Kontos fehlt in der Summe: Yala kennt seine Währung nicht.",
    movSinConvertir: (n) => (n === 1 ? "1 Buchung ist nicht mitgezählt: Yala kennt ihre Währung nicht." : `${n} Buchungen sind nicht mitgezählt: Yala kennt ihre Währung nicht.`),
    otroAviso: "Manche Zahl kann unvollständig sein. Prüfe sie auf deinem iPhone.",
  },
  fr: {
    puedeNoEstarAlDia: "Ce que tu vois ici n’est peut-être pas à jour avec ton compte.",
    noSeCerro: "Impossible de déconnecter. Vérifie ta connexion et réessaie.",
    noSeDescarto: "Impossible d’écarter. Réessaie.",
    sinCuentas: "Impossible de charger tes comptes ou tes catégories.",
    masDePorRevisar: (n) => `Plus de ${n} à vérifier sur ton iPhone`,
    soloRecientes: (n) => `Voici les ${n} plus récents. Le reste est dans la Boîte de réception de ton iPhone.`,
    zonaSupuesta: (tz) => `Nous ne connaissons pas ton fuseau horaire et utilisons ${tz} : le premier et le dernier jour peuvent tomber dans une autre période.`,
    divisaSupuesta: (d) => `Tu n’as pas de devise principale enregistrée : nous utilisons ${d}.`,
    futuros: (n) => (n === 1 ? "1 opération datée d’après aujourd’hui n’est pas dans tes soldes." : `${n} opérations datées d’après aujourd’hui ne sont pas dans tes soldes.`),
    saldoSinConvertir: "Le solde d’un compte n’est pas dans le total : Yala ne reconnaît pas sa devise.",
    movSinConvertir: (n) => (n === 1 ? "1 opération n’est pas comptée : Yala ne reconnaît pas sa devise." : `${n} opérations ne sont pas comptées : Yala ne reconnaît pas leur devise.`),
    otroAviso: "Certains chiffres peuvent être incomplets. Vérifie-les sur ton iPhone.",
  },
  it: {
    puedeNoEstarAlDia: "Quello che vedi qui potrebbe non essere aggiornato con il tuo account.",
    noSeCerro: "Impossibile chiuderla. Controlla la connessione e riprova.",
    noSeDescarto: "Impossibile scartarlo. Riprova.",
    sinCuentas: "Impossibile caricare i tuoi conti o le tue categorie.",
    masDePorRevisar: (n) => `Più di ${n} da controllare sul tuo iPhone`,
    soloRecientes: (n) => `Qui trovi i ${n} più recenti. Il resto è nella Posta in arrivo del tuo iPhone.`,
    zonaSupuesta: (tz) => `Non conosciamo il tuo fuso orario e usiamo ${tz}: il primo e l’ultimo giorno possono ricadere in un altro periodo.`,
    divisaSupuesta: (d) => `Non hai una valuta principale salvata: usiamo ${d}.`,
    futuros: (n) => (n === 1 ? "1 movimento con data successiva a oggi non è nei tuoi saldi." : `${n} movimenti con data successiva a oggi non sono nei tuoi saldi.`),
    saldoSinConvertir: "Il saldo di un conto non è nel totale: Yala non riconosce la sua valuta.",
    movSinConvertir: (n) => (n === 1 ? "1 movimento non è sommato: Yala non riconosce la sua valuta." : `${n} movimenti non sono sommati: Yala non riconosce la loro valuta.`),
    otroAviso: "Qualche cifra potrebbe essere incompleta. Controllala sul tuo iPhone.",
  },
  ja: {
    puedeNoEstarAlDia: "ここに表示されている内容は、アカウントの最新の状態ではない可能性があります。",
    noSeCerro: "ログアウトできませんでした。接続を確認して、もう一度お試しください。",
    noSeDescarto: "破棄できませんでした。もう一度お試しください。",
    sinCuentas: "口座またはカテゴリを読み込めませんでした。",
    masDePorRevisar: (n) => `iPhone で確認待ち：${n}件超`,
    soloRecientes: (n) => `ここには最新の${n}件を表示しています。残りは iPhone の受信箱にあります。`,
    zonaSupuesta: (tz) => `タイムゾーンが不明なため ${tz} を使用しています。期間の最初と最後の日は、別の期間に入る可能性があります。`,
    divisaSupuesta: (d) => `メインの通貨が保存されていないため、${d} を使用しています。`,
    futuros: (n) => `今日より後の日付の記録${n}件は、残高に含まれていません。`,
    saldoSinConvertir: "一部の口座の残高は合計に含まれていません。Yala がその通貨に対応していないためです。",
    movSinConvertir: (n) => `${n}件の記録は合計に含まれていません。Yala がその通貨に対応していないためです。`,
    otroAviso: "一部の数値が不完全な可能性があります。iPhone で確認してください。",
  },
  nl: {
    puedeNoEstarAlDia: "Wat je hier ziet, is misschien niet bijgewerkt met je account.",
    noSeCerro: "Afmelden is niet gelukt. Controleer je verbinding en probeer het opnieuw.",
    noSeDescarto: "Verwijderen is niet gelukt. Probeer het opnieuw.",
    sinCuentas: "Je rekeningen of categorieën konden niet worden geladen.",
    masDePorRevisar: (n) => `Meer dan ${n} te controleren op je iPhone`,
    soloRecientes: (n) => `Dit zijn de ${n} meest recente. De rest staat in de Inbox op je iPhone.`,
    zonaSupuesta: (tz) => `We kennen je tijdzone niet en gebruiken ${tz}: de eerste en de laatste dag kunnen in een andere periode vallen.`,
    divisaSupuesta: (d) => `Je hebt geen hoofdvaluta opgeslagen: we gebruiken ${d}.`,
    futuros: (n) => (n === 1 ? "1 transactie met een datum na vandaag zit niet in je saldi." : `${n} transacties met een datum na vandaag zitten niet in je saldi.`),
    saldoSinConvertir: "Het saldo van een rekening zit niet in het totaal: Yala herkent de valuta niet.",
    movSinConvertir: (n) => (n === 1 ? "1 transactie is niet meegeteld: Yala herkent de valuta niet." : `${n} transacties zijn niet meegeteld: Yala herkent de valuta niet.`),
    otroAviso: "Sommige cijfers kunnen onvolledig zijn. Controleer ze op je iPhone.",
  },
  pl: {
    puedeNoEstarAlDia: "To, co tu widzisz, może nie być aktualne względem twojego konta.",
    noSeCerro: "Nie udało się wylogować. Sprawdź połączenie i spróbuj ponownie.",
    noSeDescarto: "Nie udało się odrzucić. Spróbuj ponownie.",
    sinCuentas: "Nie udało się wczytać Twoich kont lub kategorii.",
    masDePorRevisar: (n) => `Ponad ${n} do sprawdzenia na iPhonie`,
    soloRecientes: (n) => `Liczba najnowszych pozycji widocznych tutaj: ${n}. Reszta jest w Skrzynce na Twoim iPhonie.`,
    zonaSupuesta: (tz) => `Nie znamy Twojej strefy czasowej i używamy ${tz}: pierwszy i ostatni dzień mogą trafić do innego okresu.`,
    divisaSupuesta: (d) => `Nie masz zapisanej głównej waluty: używamy ${d}.`,
    futuros: (n) =>
      pl(n, "1 transakcja z datą późniejszą niż dzisiaj nie wchodzi do Twoich sald.", `${n} transakcje z datą późniejszą niż dzisiaj nie wchodzą do Twoich sald.`, `${n} transakcji z datą późniejszą niż dzisiaj nie wchodzi do Twoich sald.`),
    saldoSinConvertir: "Saldo jednego z kont nie wchodzi do sumy: Yala nie rozpoznaje jego waluty.",
    movSinConvertir: (n) =>
      pl(n, "1 transakcja nie jest wliczona: Yala nie rozpoznaje jej waluty.", `${n} transakcje nie są wliczone: Yala nie rozpoznaje ich waluty.`, `${n} transakcji nie jest wliczonych: Yala nie rozpoznaje ich waluty.`),
    otroAviso: "Niektóre kwoty mogą być niepełne. Sprawdź je na iPhonie.",
  },
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": {
    puedeNoEstarAlDia: "O que vês aqui pode não estar atualizado com a tua conta.",
    noSeCerro: "Não foi possível terminar. Verifica a tua ligação e tenta de novo.",
    noSeDescarto: "Não foi possível descartar. Tenta de novo.",
    sinCuentas: "Não foi possível carregar as tuas contas ou categorias.",
    masDePorRevisar: (n) => `Mais de ${n} por rever no teu iPhone`,
    soloRecientes: (n) => `Aqui aparecem os ${n} mais recentes. O resto está na Caixa de Entrada do teu iPhone.`,
    zonaSupuesta: (tz) => `Não sabemos o teu fuso horário e usamos ${tz}: o primeiro e o último dia podem cair noutro período.`,
    divisaSupuesta: (d) => `Não tens uma moeda principal guardada: usamos ${d}.`,
    futuros: (n) => (n === 1 ? "1 movimento com data posterior a hoje não está nos teus saldos." : `${n} movimentos com data posterior a hoje não estão nos teus saldos.`),
    saldoSinConvertir: "O saldo de alguma conta não está no total: o Yala não reconhece a moeda dela.",
    movSinConvertir: (n) => (n === 1 ? "1 movimento não foi somado: o Yala não reconhece a moeda dele." : `${n} movimentos não foram somados: o Yala não reconhece a moeda deles.`),
    otroAviso: "Algum valor pode estar incompleto. Confirma no teu iPhone.",
  },
  "zh-Hans": {
    puedeNoEstarAlDia: "这里显示的内容可能与你的账户不同步。",
    noSeCerro: "无法退出。请检查网络连接后重试。",
    noSeDescarto: "无法丢弃。请重试。",
    sinCuentas: "无法加载你的账户或类别。",
    masDePorRevisar: (n) => `超过 ${n} 条待在 iPhone 上检查`,
    soloRecientes: (n) => `这里显示最近的 ${n} 条。其余的在你 iPhone 的收件箱中。`,
    zonaSupuesta: (tz) => `我们不知道你的时区，因此使用 ${tz}：期间的第一天和最后一天可能会落入其他期间。`,
    divisaSupuesta: (d) => `你没有保存主要货币，因此使用 ${d}。`,
    futuros: (n) => `${n} 笔日期晚于今天的交易未计入你的余额。`,
    saldoSinConvertir: "有账户的余额未计入总额：Yala 无法识别其货币。",
    movSinConvertir: (n) => `${n} 笔交易未计入：Yala 无法识别其货币。`,
    otroAviso: "部分数字可能不完整。请在 iPhone 上核对。",
  },
};

/**
 * Los avisos del servidor, en el idioma de la página y sin repetir. El núcleo los escribe en español y para Claude
 * (`shared-core`): aquí se reconocen por su texto. Los «aproximado» no salen: las cifras ya llevan «≈» y su explicación.
 * Uno que no se reconozca sale como `otroAviso`, no se calla. `test/arreglos.test.ts` los compara con los del núcleo.
 */
export function avisosAlPie(avisos: readonly string[], incompleto = false): string[] {
  const c = deArea(TEXTOS);
  const est = texts().est;
  const out = incompleto ? [est.incompleto] : [];
  for (const a of avisos) {
    const n = Number(/\d+/.exec(a)?.[0] ?? 0);
    if (/aproximad[oa]/.test(a)) continue;
    if (a.startsWith("Hay más datos")) out.push(est.incompleto);
    else if (a.startsWith("No se indicó zona horaria")) out.push(c.zonaSupuesta((/se usa (\S+)/.exec(a)?.[1] ?? "").replace(/_/g, " ")));
    else if (a.startsWith("No hay divisa preferida")) out.push(c.divisaSupuesta(/se usa ([A-Z]{3})/.exec(a)?.[1] ?? ""));
    else if (a.includes("con fecha posterior a hoy")) out.push(c.futuros(n));
    else if (a.includes("su saldo no está en el total")) out.push(c.saldoSinConvertir);
    else if (a.includes("no están sumados")) out.push(c.movSinConvertir(n));
    else if (a.includes("no tienen categoría")) out.push(est.sinCategoriaAviso(n));
    else out.push(c.otroAviso);
  }
  return [...new Set(out)];
}
