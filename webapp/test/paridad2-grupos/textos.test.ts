/** Los textos del reparto (YAL-902) son los de la app, en los 16 idiomas. */
import { readdirSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { CLAVES, TEXTOS } from "../../src/client/i18n/areas/grupos-reparto";

const RES = new URL("../../../Yala/Resources/", import.meta.url);
function app(idioma: string): Map<string, string> {
  const dir = new URL(`${idioma}.lproj/`, RES);
  const out = new Map<string, string>();
  for (const f of readdirSync(dir).filter((x) => x.endsWith(".strings")))
    for (const m of readFileSync(new URL(f, dir), "utf8").matchAll(/^\s*"([^"]+)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;/gm)) out.set(m[1]!, m[2]!.replace(/\\"/g, '"'));
  return out;
}

describe.each(Object.keys(TEXTOS))("%s", (idioma) => {
  it("los de la app, con sus huecos en orden", () => {
    const suyos = app(idioma);
    const mios = TEXTOS[idioma as keyof typeof TEXTOS] as unknown as Record<string, string | ((...a: string[]) => string)>;
    for (const [k, clave] of Object.entries(CLAVES)) {
      const de = suyos.get(clave);
      expect(de, clave).toBeDefined();
      let n = 0;
      const mio = mios[k]!;
      expect(typeof mio === "string" ? mio : mio("Ana", "S/ 5"), clave).toBe(de!.replace(/%(?:(\d)\$)?@/g, (_x, i) => ["Ana", "S/ 5"][Number(i ?? ++n) - 1]!));
    }
  });
});
