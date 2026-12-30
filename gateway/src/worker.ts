/**
 * Punto de entrada del Worker (wrangler `main`). Reexporta la app de `index.ts` tal cual y añade la entrada interna de
 * Yala web, que solo se alcanza por un *service binding* desde otro Worker de la cuenta (no tiene ruta pública).
 *
 * Va en un fichero aparte porque `cloudflare:workers` no existe en Node: los tests importan `index.ts` y siguen igual.
 */
import { campanasPublicadas, type ProCampaign } from "./ofertasPro/campanas";
import { WorkerEntrypoint } from "cloudflare:workers";
import type { Env } from "./env";
import { readGroupRequestsForWeb, readGroupsForWeb, type WebGroupRequestsResult, type WebGroupsResult } from "./web/groupsReader";
import {
  addWebExpense,
  moveWebRecord,
  addWebSettlement,
  addWebLoan,
  confirmWebSettlement,
  updateWebLoanDate,
  approveWebMember,
  createWebGroup,
  createWebPerson,
  createWebInvite,
  deleteWebExpense,
  deleteWebSettlement,
  editWebExpense,
  leaveWebGroup,
  listWebInvites,
  removeWebMember,
  renameWebMember,
  revokeWebInvite,
  updateWebGroup,
  deleteWebGroup,
  deleteWebOpeningBalance,
  joinWebGroup,
  saveWebOpeningBalance,
  setWebMemberRole,
  transferWebGroup,
  type WebJoinInput,
  type WebJoinResult,
  type WebOpeningBalanceInput,
  type WebCreateGroupInput,
  type WebCreatePersonInput,
  type WebCreateGroupResult,
  type WebEditExpenseInput,
  type WebExpenseInput,
  type WebMoveRecordInput,
  type WebInviteResult,
  type WebInvitesResult,
  type WebMemberInput,
  type WebLoanDateInput,
  type WebLoanInput,
  type WebRowRef,
  type WebSettlementInput,
  type WebUpdateGroupInput,
  type WebWriteResult,
} from "./web/groupsWriter";
import {
  runWebChatTask,
  runWebTranscriptionTask,
  type WebAIResult,
  type WebChatInput,
  type WebTranscriptionInput,
} from "./web/aiGateway";
import { deleteWebAccount } from "./web/accountDelete";
import { activateWebMail, getWebMailState, type WebMailResult } from "./web/mailSettings";

export { default } from "./index";
export { RateLimiter } from "./rate_limiter";
export { ConnectorDrafts } from "./connector/entrypoint";

/** Lectura de Grupos para Yala web (lote 3). Ver `src/web/groupsReader.ts`. */
export class WebGroupsReader extends WorkerEntrypoint<Env> {
  async snapshot(token: string, only?: string): Promise<WebGroupsResult> {
    return readGroupsForWeb(this.env, typeof token === "string" ? token : "", typeof only === "string" && only ? only : undefined);
  }

  /** YAL-878: los grupos en los que la persona espera respuesta (`webapp/supabase/web9_27_paridad_grupos_administrar.sql`). */
  async requests(token: string): Promise<WebGroupRequestsResult> {
    return readGroupRequestsForWeb(this.env, typeof token === "string" ? token : "");
  }
}

/**
 * Escritura de Grupos para Yala web (lote 3, opción A, y paridad 5/9): operaciones cerradas, una por función de la base. Ver `src/web/groupsWriter.ts`.
 * El aviso push a los demás miembros corre después de responder (`waitUntil`).
 */
export class WebGroupsWriter extends WorkerEntrypoint<Env> {
  private defer = (p: Promise<unknown>) => this.ctx.waitUntil(p);

  async addExpense(token: string, input: WebExpenseInput): Promise<WebWriteResult> {
    return addWebExpense(this.env, typeof token === "string" ? token : "", input, this.defer);
  }

  /** YAL-850: un registro tuyo pasa a ser un gasto del grupo (`webapp/supabase/web9_10_paridad_registros_acciones.sql`). */
  async moveRecord(token: string, input: WebMoveRecordInput): Promise<WebWriteResult> {
    return moveWebRecord(this.env, typeof token === "string" ? token : "", input, this.defer);
  }

  async addSettlement(token: string, input: WebSettlementInput): Promise<WebWriteResult> {
    return addWebSettlement(this.env, typeof token === "string" ? token : "", input, this.defer);
  }

  async createInvite(token: string, groupId: string): Promise<WebInviteResult> {
    return createWebInvite(this.env, typeof token === "string" ? token : "", typeof groupId === "string" ? groupId : "");
  }

  // Paridad 5/9 (YAL-586): gestionar grupos, gastos, pagos, miembros y enlaces. Cada una con su función en la base
  // (`webapp/supabase/web7_02_grupos_gestion.sql`).
  private tok = (token: unknown) => (typeof token === "string" ? token : "");

  async createGroup(token: string, input: WebCreateGroupInput): Promise<WebCreateGroupResult> {
    return createWebGroup(this.env, this.tok(token), input);
  }

  /** YAL-880: una persona sin crear un grupo (`webapp/supabase/web9_28_paridad_personas.sql`). */
  async createPerson(token: string, input: WebCreatePersonInput): Promise<WebCreateGroupResult> {
    return createWebPerson(this.env, this.tok(token), input);
  }

  async updateGroup(token: string, input: WebUpdateGroupInput): Promise<WebWriteResult> {
    return updateWebGroup(this.env, this.tok(token), input, this.defer);
  }

  async editExpense(token: string, input: WebEditExpenseInput): Promise<WebWriteResult> {
    return editWebExpense(this.env, this.tok(token), input, this.defer);
  }

  async deleteExpense(token: string, input: WebRowRef): Promise<WebWriteResult> {
    return deleteWebExpense(this.env, this.tok(token), input, this.defer);
  }

  async deleteSettlement(token: string, input: WebRowRef): Promise<WebWriteResult> {
    return deleteWebSettlement(this.env, this.tok(token), input, this.defer);
  }

  /** YAL-853: quien recibe un pago lo confirma (`webapp/supabase/web9_13_paridad_grupos.sql`). */
  async confirmSettlement(token: string, input: WebRowRef): Promise<WebWriteResult> {
    return confirmWebSettlement(this.env, this.tok(token), input, this.defer);
  }

  /** YAL-857: «Le presté» y «Me prestó» (`qa/cloud/prestamos_2_4_loan_columns.sql`). */
  async addLoan(token: string, input: WebLoanInput): Promise<WebWriteResult> {
    return addWebLoan(this.env, this.tok(token), input, this.defer);
  }

  /** YAL-857: la fecha para devolver (`webapp/supabase/web9_16_prestamos_personas.sql`). */
  async updateLoanDate(token: string, input: WebLoanDateInput): Promise<WebWriteResult> {
    return updateWebLoanDate(this.env, this.tok(token), input, this.defer);
  }

  async approveMember(token: string, input: WebMemberInput): Promise<WebWriteResult> {
    return approveWebMember(this.env, this.tok(token), input);
  }

  async removeMember(token: string, input: WebMemberInput): Promise<WebWriteResult> {
    return removeWebMember(this.env, this.tok(token), input);
  }

  async leaveGroup(token: string, groupId: string): Promise<WebWriteResult> {
    return leaveWebGroup(this.env, this.tok(token), typeof groupId === "string" ? groupId : "");
  }

  async renameMember(token: string, input: { groupId: string; name: string }): Promise<WebWriteResult> {
    return renameWebMember(this.env, this.tok(token), input);
  }

  async listInvites(token: string, groupId: string): Promise<WebInvitesResult> {
    return listWebInvites(this.env, this.tok(token), typeof groupId === "string" ? groupId : "");
  }

  async revokeInvite(token: string, input: { groupId: string; token: string }): Promise<WebWriteResult> {
    return revokeWebInvite(this.env, this.tok(token), input);
  }

  // YAL-878: administrar y entrar (`webapp/supabase/web9_27_paridad_grupos_administrar.sql`).
  async deleteGroup(token: string, groupId: string): Promise<WebWriteResult> {
    return deleteWebGroup(this.env, this.tok(token), typeof groupId === "string" ? groupId : "", this.defer);
  }

  async transferGroup(token: string, input: WebMemberInput): Promise<WebWriteResult> {
    return transferWebGroup(this.env, this.tok(token), input);
  }

  async setMemberRole(token: string, input: WebMemberInput & { admin: boolean }): Promise<WebWriteResult> {
    return setWebMemberRole(this.env, this.tok(token), input);
  }

  async saveOpeningBalance(token: string, input: WebOpeningBalanceInput): Promise<WebWriteResult> {
    return saveWebOpeningBalance(this.env, this.tok(token), input, this.defer);
  }

  async deleteOpeningBalance(token: string, input: WebRowRef): Promise<WebWriteResult> {
    return deleteWebOpeningBalance(this.env, this.tok(token), input, this.defer);
  }

  async joinGroup(token: string, input: WebJoinInput): Promise<WebJoinResult> {
    return joinWebGroup(this.env, this.tok(token), input);
  }

  /** YAL-859: eliminar la cuenta desde la web (`webapp/supabase/web9_18_paridad_ajustes.sql`). Ver `src/web/accountDelete.ts`. */
  async deleteAccount(token: string): Promise<WebWriteResult> {
    return deleteWebAccount(this.env, this.tok(token));
  }
}

/**
 * IA para Yala web (parte 6, YAL-578): tareas de chat y transcripción con el token `yala_web`, el plan de la cuenta y su
 * cuota. Ver `src/web/aiGateway.ts`. Las rutas `/v1/*` del iPhone (App Attest + StoreKit) no pasan por aquí.
 */
export class WebAIGateway extends WorkerEntrypoint<Env> {
  async runChatTask(token: string, input: WebChatInput): Promise<WebAIResult> {
    return runWebChatTask(this.env, token, input);
  }

  async runTranscriptionTask(token: string, input: WebTranscriptionInput): Promise<WebAIResult> {
    return runWebTranscriptionTask(this.env, token, input);
  }

  /** YAL-860: las campañas de Yala Pro, las mismas que `GET /config` enseña a cualquiera. Por eso no pide token. */
  async proCampaigns(): Promise<ProCampaign[]> {
    return campanasPublicadas(this.env.PRO_OFFER_CAMPAIGNS, Date.now());
  }
}

/**
 * El correo del banco para Yala web (paridad 8/9, YAL-589): ver y activar la dirección `auto+<code>@yalainbox.com` y leer
 * la confirmación de Gmail, con el token `yala_web`. Ver `src/web/mailSettings.ts`. Las rutas `/mail/*` del iPhone no
 * cambian.
 */
export class WebMailSettings extends WorkerEntrypoint<Env> {
  async estado(token: string): Promise<WebMailResult> {
    return getWebMailState(this.env, token);
  }

  async activar(token: string): Promise<WebMailResult> {
    return activateWebMail(this.env, token);
  }
}
