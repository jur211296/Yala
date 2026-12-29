/** La columna de la Gota en la entrada (maqueta aprobada, 28-dic-2026). Lo demás de la entrada está en `i18n/<idioma>.ts`. */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  lema: "Tu dinero, claro.",
  lemaTexto: "Lo mismo que ves en tu iPhone, con más espacio para revisarlo.",
};
type TextosEntrada = typeof ES;

const EN: TextosEntrada = { lema: "Your money, clear.", lemaTexto: "The same as on your iPhone, with more room to go over it." };
const PT_BR: TextosEntrada = { lema: "Seu dinheiro, às claras.", lemaTexto: "O mesmo que você vê no iPhone, com mais espaço para conferir." };

export const TEXTOS: PorIdioma<TextosEntrada> = {
  es: ES,
  "es-419": ES,
  "es-AR": { lema: "Tu plata, clara.", lemaTexto: "Lo mismo que ves en tu iPhone, con más espacio para revisarlo." },
  "es-ES": ES,
  en: EN,
  "en-GB": EN,
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": { lema: "O teu dinheiro, às claras.", lemaTexto: "O mesmo que vês no iPhone, com mais espaço para rever." },
  fr: { lema: "Ton argent, en clair.", lemaTexto: "La même chose que sur ton iPhone, avec plus de place pour tout revoir." },
  de: { lema: "Dein Geld, ganz klar.", lemaTexto: "Dasselbe wie auf deinem iPhone, mit mehr Platz zum Durchsehen." },
  it: { lema: "I tuoi soldi, chiari.", lemaTexto: "Quello che vedi sul tuo iPhone, con più spazio per controllarlo." },
  nl: { lema: "Je geld, helder.", lemaTexto: "Hetzelfde als op je iPhone, met meer ruimte om alles na te kijken." },
  pl: { lema: "Twoje pieniądze, jasno.", lemaTexto: "To samo co na iPhonie, z większą przestrzenią do przeglądania." },
  ja: { lema: "お金のことを、わかりやすく。", lemaTexto: "iPhone と同じ内容を、広い画面でじっくり確認できます。" },
  "zh-Hans": { lema: "你的钱，一目了然。", lemaTexto: "内容与 iPhone 上一致，空间更大，查看更方便。" },
};

export const tEntrada = deArea(TEXTOS);
