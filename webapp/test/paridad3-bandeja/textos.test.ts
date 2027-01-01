/** Los textos nuevos de la Bandeja (YAL-877) son los de la app, en los 16 idiomas; y la tarjeta «Conecta tu IA». */
import { readdirSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { direccionDelConector } from "../../src/client/app/bandejaMotor";
import { TEXTOS } from "../../src/client/i18n/areas/bandeja";
import { TEXTOS as DE_IA } from "../../src/client/i18n/areas/conecta-ia";

const RES = new URL("../../../Yala/Resources/", import.meta.url);
function app(idioma: string): Map<string, string> {
  const dir = new URL(`${idioma}.lproj/`, RES);
  const out = new Map<string, string>();
  for (const f of readdirSync(dir).filter((x) => x.endsWith(".strings")))
    for (const m of readFileSync(new URL(f, dir), "utf8").matchAll(/^\s*"([^"]+)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;/gm)) out.set(m[1]!, m[2]!.replace(/\\"/g, '"').replace(/\\n/g, "\n"));
  return out;
}
const CLAVES = {
  vacioTexto: "inbox.noPendingDescription", guardarListos: "inbox.saveReady", enTotal: "inbox.bulkSuccess.total", faltanCompletar: "inbox.stillPending", movido: "inbox.draft.movedToArchived",
  deshacer: "inbox.draft.undo", cuentaArchivada: "inbox.errorArchivedAccount", pagoA: "inbox.groupSettlementDraft.paidTo", pagoDe: "inbox.groupSettlementDraft.paidBy",
  guardarYRecurrente: "rfr.inbox.approveAndMakeRecurring", cuotas: "cuotas.registro.chip.label", unaCuota: "cuotas.registro.chip.one", nCuotas: "cuotas.registro.chip.many %d", cuotasPista: "cuotas.registro.chip.hint",
  digitosTitulo: "avisoBanco.digitos.titulo", digitosDetalle: "avisoBanco.digitos.detalle", digitosGuardado: "avisoBanco.digitos.guardado", porVencer: "avisos24.bandeja.porVencer",
  verPagos: "mascotaBandeja.pestanas.decidir.verPagos", eliminar: "inbox.delete", sugeridoIA: "avisoBanco.sugeridoIA",
} as const;

describe.each(Object.keys(TEXTOS))("%s", (idioma) => {
  const suyos = app(idioma);
  it("los de la app, con sus huecos en orden", () => {
    const mios = TEXTOS[idioma as keyof typeof TEXTOS] as unknown as Record<string, string | ((...a: unknown[]) => string)>;
    for (const [k, clave] of Object.entries(CLAVES)) {
      const de = suyos.get(clave);
      expect(de, clave).toBeDefined();
      let n = 0;
      const mio = mios[k]!;
      expect(typeof mio === "string" ? mio : mio(11, 22), clave).toBe(de!.replace(/%(?:(\d)\$)?[@d]/g, (_x, i) => String(11 * Number(i ?? ++n))));
    }
  });
  it("la tarjeta de tu IA", () => {
    const x = DE_IA[idioma as keyof typeof DE_IA];
    expect([x.tarjeta, x.tarjetaTexto, x.conectar]).toEqual(["title", "message", "button"].map((k) => suyos.get(`conectaTuIA.inbox.${k}`)));
    for (const ia of ["claude", "chatgpt", "grok"] as const) expect(x.pasos[ia].every((p) => p.length > 0)).toBe(true);
  });
  it("la tarjeta se titula como la hoja que abre: «Conecta tu IA»", () => {
    const x = DE_IA[idioma as keyof typeof DE_IA];
    expect(x.tarjeta).toBe(suyos.get("conectaTuIA.header.title"));
    expect(x.titulo).toBe(x.tarjeta);
    if (idioma.startsWith("es")) expect(x.tarjeta).toBe(idioma === "es-AR" ? "Conectá tu IA" : "Conecta tu IA");
  });
  it("el mismo nombre de pantalla y el correo entre lo que llega", () => {
    expect(suyos.get("inbox.noPendingDescription")).toMatch(/correo|e-?mail|メール|邮件/i);
    expect(suyos.get("mascotaBandeja.pestanas.bandeja.explicacion")).toMatch(/correo|e-?mail|メール|邮件/i);
    if (idioma.startsWith("es")) expect(suyos.get("inbox.title")).toBe("Bandeja");
    if (idioma.startsWith("es")) expect(suyos.get("inbox.openInbox")).toMatch(/^Abrir bandeja$/i);
  });
});

it("la dirección del conector es la de la misma nube que la web", () => {
  expect(direccionDelConector("app.yala-app.pe")).toBe("https://mcp.yala-app.pe/mcp");
  for (const h of ["localhost", "yala-app.pe.malo.com", "yala-web-staging.workers.dev"]) expect(direccionDelConector(h)).toContain("staging");
});
