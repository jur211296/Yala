/**
 * Textos del candado de Yala Pro que lleva al iPhone (YAL-638). «Ahora no» es `mascotaChat.ahoraNo` de la app
 * (`Yala/Resources/*.lproj`); lo demás es de la web. Viven aquí y no en `i18n/areas/` para que el componente vaya entero
 * en su carpeta.
 */
import { deArea, type PorIdioma } from "../../i18n/areas/comun";

const ES = {
  /** Encima del código, en la computadora. */
  qrTitulo: "Ábrelo en tu iPhone",
  qrTexto: "Escanea el código con la cámara de tu iPhone y Yala Pro se abre en la app.",
  qrAlt: "Código QR para abrir Yala Pro en tu iPhone",
  /** El botón, en el celular. */
  boton: "Abrir Yala Pro en el iPhone",
  ahoraNo: "Ahora no",
};

export type TextosCandadoPro = typeof ES;

const AR: TextosCandadoPro = {
  ...ES,
  qrTitulo: "Abrilo en tu iPhone",
  qrTexto: "Escaneá el código con la cámara de tu iPhone y Yala Pro se abre en la app.",
};

const ES_ES: TextosCandadoPro = {
  ...ES,
  qrTexto: "Escanea el código con la cámara de tu iPhone y Yala Pro se abrirá en la app.",
};

const EN: TextosCandadoPro = {
  qrTitulo: "Open it on your iPhone",
  qrTexto: "Scan the code with your iPhone camera and Yala Pro opens in the app.",
  qrAlt: "QR code to open Yala Pro on your iPhone",
  boton: "Open Yala Pro on iPhone",
  ahoraNo: "Not now",
};

const DE: TextosCandadoPro = {
  qrTitulo: "Öffne es auf deinem iPhone",
  qrTexto: "Scanne den Code mit der Kamera deines iPhone und Yala Pro öffnet sich in der App.",
  qrAlt: "QR-Code zum Öffnen von Yala Pro auf deinem iPhone",
  boton: "Yala Pro auf dem iPhone öffnen",
  ahoraNo: "Jetzt nicht",
};

const FR: TextosCandadoPro = {
  qrTitulo: "Ouvre-le sur ton iPhone",
  qrTexto: "Scanne le code avec l’appareil photo de ton iPhone et Yala Pro s’ouvre dans l’app.",
  qrAlt: "Code QR pour ouvrir Yala Pro sur ton iPhone",
  boton: "Ouvrir Yala Pro sur l’iPhone",
  ahoraNo: "Pas maintenant",
};

const IT: TextosCandadoPro = {
  qrTitulo: "Aprilo sul tuo iPhone",
  qrTexto: "Inquadra il codice con la fotocamera del tuo iPhone e Yala Pro si apre nell’app.",
  qrAlt: "Codice QR per aprire Yala Pro sul tuo iPhone",
  boton: "Apri Yala Pro sull’iPhone",
  ahoraNo: "Non ora",
};

const JA: TextosCandadoPro = {
  qrTitulo: "iPhone で開く",
  qrTexto: "iPhone のカメラでコードを読み取ると、アプリで Yala Pro が開きます。",
  qrAlt: "iPhone で Yala Pro を開く QR コード",
  boton: "iPhone で Yala Pro を開く",
  ahoraNo: "今はしない",
};

const NL: TextosCandadoPro = {
  qrTitulo: "Open het op je iPhone",
  qrTexto: "Scan de code met de camera van je iPhone en Yala Pro opent in de app.",
  qrAlt: "QR-code om Yala Pro op je iPhone te openen",
  boton: "Yala Pro openen op iPhone",
  ahoraNo: "Nu niet",
};

const PL: TextosCandadoPro = {
  qrTitulo: "Otwórz na iPhonie",
  qrTexto: "Zeskanuj kod aparatem iPhone’a, a Yala Pro otworzy się w aplikacji.",
  qrAlt: "Kod QR do otwarcia Yala Pro na iPhonie",
  boton: "Otwórz Yala Pro na iPhonie",
  ahoraNo: "Nie teraz",
};

const PT_BR: TextosCandadoPro = {
  qrTitulo: "Abra no seu iPhone",
  qrTexto: "Escaneie o código com a câmera do seu iPhone e o Yala Pro abre no app.",
  qrAlt: "Código QR para abrir o Yala Pro no seu iPhone",
  boton: "Abrir o Yala Pro no iPhone",
  ahoraNo: "Agora não",
};

const PT_PT: TextosCandadoPro = {
  qrTitulo: "Abre no teu iPhone",
  qrTexto: "Lê o código com a câmara do teu iPhone e o Yala Pro abre na app.",
  qrAlt: "Código QR para abrir o Yala Pro no teu iPhone",
  boton: "Abrir o Yala Pro no iPhone",
  ahoraNo: "Agora não",
};

const ZH: TextosCandadoPro = {
  qrTitulo: "在 iPhone 上打开",
  qrTexto: "用 iPhone 相机扫码，即可在 App 中打开 Yala Pro。",
  qrAlt: "在 iPhone 上打开 Yala Pro 的二维码",
  boton: "在 iPhone 上打开 Yala Pro",
  ahoraNo: "暂时不用",
};

export const TEXTOS: PorIdioma<TextosCandadoPro> = {
  es: ES,
  "es-419": ES,
  "es-AR": AR,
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

export const tCandadoPro = deArea(TEXTOS);
