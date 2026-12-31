/** El asistente de «Nuevo grupo» (YAL-936): las mismas respuestas que en el iPhone crean el mismo grupo. */
import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it, vi } from "vitest";
import { AJUSTES_NUEVOS, ajustesQueCambian, aplicarAjustes, conIdea, divisaDelGrupo, FaltanAjustes, ICONOS_DEL_ASISTENTE, IDEAS, PASOS, type RespuestasDeGrupo } from "../../src/client/app/grupos/crear";
import { parseGroupSettings, parseNewGroup } from "../../src/worker/groupsWrite";

const SWIFT = readFileSync(new URL("../../../Yala/App/Views/Groups/AsistenteGrupo/AsistenteGrupoLogica.swift", import.meta.url), "utf8");
const G = "SplitGroup-7B0E9C1A-2C55-4F0B-9A41-0C2F7C0E5A11";
const R: RespuestasDeGrupo = { ...AJUSTES_NUEVOS, nombre: "", yo: "Ana", icono: "person.2.fill", color: "#8B5CF6", divisa: "PEN" };

describe("lo mismo que el iPhone", () => {
  it("las preguntas, las ideas y los iconos son los de la app", () => {
    expect([...SWIFT.matchAll(/^ {8}case (\w+)$/gm)].map((m) => m[1])).toEqual([...PASOS]);
    for (const x of IDEAS) {
      expect(SWIFT).toContain(`case .${x.id}: return "${x.icono}"`);
      expect(SWIFT).toContain(`case .${x.id}: return "${x.color}"`);
    }
    expect(ICONOS_DEL_ASISTENTE).toHaveLength(9);
    for (const x of ICONOS_DEL_ASISTENTE.slice(6)) expect(SWIFT).toContain(`Icono(nombre: "${x.icono}", color: "${x.color}")`);
  });

  it("una idea pone su nombre y su icono, salvo que el icono se eligiera a mano", () => {
    expect(conIdea(R, IDEAS[0], "Viaje", false)).toMatchObject({ nombre: "Viaje", icono: "airplane", color: "#0EA5E9" });
    expect(conIdea({ ...R, icono: "gift.fill" }, IDEAS[0], "Viaje", true)).toMatchObject({ nombre: "Viaje", icono: "gift.fill", color: "#8B5CF6" });
  });

  it("la moneda elegida solo cuenta si todo se ve en una", () => {
    expect(divisaDelGrupo({ unaSolaMoneda: false, divisa: "USD" }, "PEN")).toBe("PEN");
    expect(divisaDelGrupo({ unaSolaMoneda: true, divisa: "USD" }, "PEN")).toBe("USD");
  });

  it("el Worker acepta el grupo y los ajustes tal como salen", () => {
    expect(parseNewGroup({ id: G, nombre: "Viaje", miNombre: "Ana", divisa: "PEN", icono: "airplane", color: "#0EA5E9" })).not.toHaveProperty("error");
    expect(ajustesQueCambian(AJUSTES_NUEVOS)).toBeNull();
    const cambios = ajustesQueCambian({ ...R, reparto: "shares", menosPagos: false, unaSolaMoneda: true });
    expect(cambios).toEqual({ reparto: "shares", menosPagos: false, unaSolaMoneda: true });
    expect(parseGroupSettings({ grupo: G, ...cambios })).not.toHaveProperty("error");
  });
});

describe("los ajustes después de crear", () => {
  afterEach(() => vi.unstubAllGlobals());
  it("sin nada distinto no se pide nada", async () => {
    const f = vi.fn();
    vi.stubGlobal("fetch", f);
    await aplicarAjustes(G, R);
    expect(f).not.toHaveBeenCalled();
  });
  it("si fallan, se sabe qué grupo quedó creado", async () => {
    vi.spyOn(console, "error").mockImplementation(() => undefined);
    vi.stubGlobal("fetch", vi.fn(async () => Response.json({ error: "no_disponible" }, { status: 503 })));
    const err = await aplicarAjustes(G, { ...R, reparto: "exact" }).catch((e: unknown) => e);
    expect(err).toBeInstanceOf(FaltanAjustes);
    expect((err as FaltanAjustes).grupo).toBe(G);
  });
});
