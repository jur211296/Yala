/**
 * Los textos de la lista de Compartido (YAL-879): el nombre de la sección, la fila de cada grupo y la cabecera. Son los de la app;
 * su clave va al lado. El rótulo del neto y «Le debes a Ana» ya estaban en `grp` de cada idioma.
 */
import { deArea, type PorIdioma } from "./comun";

const ES = {
  /** `groups.title` */
  compartido: "Compartido",
  /** `groups.member.activeCount` */
  miembros: (n: number) => (n === 1 ? "1 miembro activo" : `${n} miembros activos`),
  /** `groups.member.pendingCount` */
  solicitudes: (n: number) => (n === 1 ? "1 solicitud pendiente" : `${n} solicitudes pendientes`),
  /** `groups.card.andMore` */
  yMas: (n: number) => `y ${n} más`,
  /** `groups.l19.archived.owedLine` */
  archivadosTeDeben: (m: string) => `+ ${m} que te deben en grupos archivados`,
  /** `groups.l19.archived.oweLine` */
  archivadosDebes: (m: string) => `+ ${m} que debes en grupos archivados`,
};
type Textos = typeof ES;
const AR: Textos = { ...ES, archivadosDebes: (m: string) => `+ ${m} que debés en grupos archivados` };
const EN: Textos = {
  compartido: "Shared",
  miembros: (n: number) => (n === 1 ? "1 active member" : `${n} active members`),
  solicitudes: (n: number) => (n === 1 ? "1 pending request" : `${n} pending requests`),
  yMas: (n: number) => `and ${n} more`,
  archivadosTeDeben: (m: string) => `+ ${m} owed to you in archived groups`,
  archivadosDebes: (m: string) => `+ ${m} you owe in archived groups`,
};
const DE: Textos = {
  compartido: "Geteilt",
  miembros: (n: number) => (n === 1 ? "1 aktives Mitglied" : `${n} aktive Mitglieder`),
  solicitudes: (n: number) => (n === 1 ? "1 ausstehende Anfrage" : `${n} ausstehende Anfragen`),
  yMas: (n: number) => `und ${n} weitere`,
  archivadosTeDeben: (m: string) => `+ ${m}, die man dir in archivierten Gruppen schuldet`,
  archivadosDebes: (m: string) => `+ ${m}, die du in archivierten Gruppen schuldest`,
};
const FR: Textos = {
  compartido: "Partagé",
  miembros: (n: number) => (n === 1 ? "1 membre actif" : `${n} membres actifs`),
  solicitudes: (n: number) => (n === 1 ? "1 demande en attente" : `${n} demandes en attente`),
  yMas: (n: number) => `et ${n} de plus`,
  archivadosTeDeben: (m: string) => `+ ${m} qu’on te doit dans des groupes archivés`,
  archivadosDebes: (m: string) => `+ ${m} que tu dois dans des groupes archivés`,
};
const IT: Textos = {
  compartido: "Condivisi",
  miembros: (n: number) => (n === 1 ? "1 membro attivo" : `${n} membri attivi`),
  solicitudes: (n: number) => (n === 1 ? "1 richiesta in attesa" : `${n} richieste in attesa`),
  yMas: (n: number) => `e altri ${n}`,
  archivadosTeDeben: (m: string) => `+ ${m} che ti devono in gruppi archiviati`,
  archivadosDebes: (m: string) => `+ ${m} che devi in gruppi archiviati`,
};
const JA: Textos = {
  compartido: "共有",
  miembros: (n: number) => `${n}人のアクティブメンバー`,
  solicitudes: (n: number) => `${n}件の保留中のリクエスト`,
  yMas: (n: number) => `ほか ${n} 件`,
  archivadosTeDeben: (m: string) => `+ アーカイブ済みのグループで貸している${m}`,
  archivadosDebes: (m: string) => `+ アーカイブ済みのグループで借りている${m}`,
};
const NL: Textos = {
  compartido: "Gedeeld",
  miembros: (n: number) => (n === 1 ? "1 actief lid" : `${n} actieve leden`),
  solicitudes: (n: number) => (n === 1 ? "1 openstaand verzoek" : `${n} openstaande verzoeken`),
  yMas: (n: number) => `en nog ${n}`,
  archivadosTeDeben: (m: string) => `+ ${m} die je nog krijgt in gearchiveerde groepen`,
  archivadosDebes: (m: string) => `+ ${m} die je nog moet betalen in gearchiveerde groepen`,
};
const PL: Textos = {
  compartido: "Wspólne",
  miembros: (n: number) => (n === 1 ? "1 aktywny członek" : `${n} aktywnych członków`),
  solicitudes: (n: number) => (n === 1 ? "1 oczekujący wniosek" : [2, 3, 4].includes(n % 10) && ![12, 13, 14].includes(n % 100) ? `${n} oczekujące wnioski` : `${n} oczekujących wniosków`),
  yMas: (n: number) => `i ${n} więcej`,
  archivadosTeDeben: (m: string) => `+ ${m}, które ci są winni w zarchiwizowanych grupach`,
  archivadosDebes: (m: string) => `+ ${m}, które jesteś winien w zarchiwizowanych grupach`,
};
const BR: Textos = {
  compartido: "Compartilhado",
  miembros: (n: number) => (n === 1 ? "1 membro ativo" : `${n} membros ativos`),
  solicitudes: (n: number) => (n === 1 ? "1 solicitação pendente" : `${n} solicitações pendentes`),
  yMas: (n: number) => `e mais ${n}`,
  archivadosTeDeben: (m: string) => `+ ${m} que te devem em grupos arquivados`,
  archivadosDebes: (m: string) => `+ ${m} que você deve em grupos arquivados`,
};
const PT: Textos = {
  compartido: "Partilhado",
  miembros: (n: number) => (n === 1 ? "1 membro ativo" : `${n} membros ativos`),
  solicitudes: (n: number) => (n === 1 ? "1 pedido pendente" : `${n} pedidos pendentes`),
  yMas: (n: number) => `e mais ${n}`,
  archivadosTeDeben: (m: string) => `+ ${m} que te devem em grupos arquivados`,
  archivadosDebes: (m: string) => `+ ${m} que deves em grupos arquivados`,
};
const ZH: Textos = {
  compartido: "共享",
  miembros: (n: number) => `${n} 位活跃成员`,
  solicitudes: (n: number) => `${n} 个待处理请求`,
  yMas: (n: number) => `还有 ${n} 项`,
  archivadosTeDeben: (m: string) => `+ 已归档群组中别人欠你的${m}`,
  archivadosDebes: (m: string) => `+ 你在已归档群组中欠的${m}`,
};

export const TEXTOS: PorIdioma<Textos> = {
  es: ES,
  "es-419": ES,
  "es-AR": AR,
  "es-ES": ES,
  en: EN,
  "en-GB": EN,
  de: DE,
  fr: FR,
  it: IT,
  ja: JA,
  nl: NL,
  pl: PL,
  pt: BR,
  "pt-BR": BR,
  "pt-PT": PT,
  "zh-Hans": ZH,
};
export const tLista = deArea(TEXTOS);
