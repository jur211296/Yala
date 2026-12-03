/**
 * Lote Legal y privacidad 2.3.1 (card «La invitación de yala-app.pe sale en español a quien tiene el navegador en
 * chino»): `detectLanguage` de la web cortaba el Accept-Language a dos letras («zh») y no casaba con 'zh-Hans', así que
 * /invite salía en español. Vive aquí porque `Web/` no tiene runner de tests y el job `gateway` del CI sí corre en cada
 * PR; importa el módulo de la web sin tocarlo, como `ai.policy-providers.test.ts` lee su política.
 */
import { describe, expect, it } from "vitest";
import { detectLanguage } from "../../Web/src/i18n/translations";

describe("detectLanguage de la web: el chino va a zh-Hans", () => {
  it.each(["zh", "zh-CN", "zh-SG", "zh-Hans", "zh-Hans-CN", "zh_CN", "ZH-cn"])("%s → zh-Hans", (tag) => {
    expect(detectLanguage(tag)).toBe("zh-Hans");
  });

  it("el de un navegador real, con pesos", () => {
    expect(detectLanguage("zh-CN,zh;q=0.9,en;q=0.8")).toBe("zh-Hans");
  });

  it("el tradicional no tiene página: sigue con el siguiente idioma, o el de siempre", () => {
    expect(detectLanguage("zh-TW,zh;q=0.9")).toBe("zh-Hans"); // el «zh» genérico de detrás sí casa
    expect(detectLanguage("zh-TW,en;q=0.8")).toBe("en");
    expect(detectLanguage("zh-Hant-HK")).toBe("es");
  });

  it("los demás idiomas, como antes", () => {
    expect(detectLanguage("en-US,en;q=0.9")).toBe("en");
    expect(detectLanguage("pt-BR")).toBe("pt");
    expect(detectLanguage("ja-JP")).toBe("ja");
    expect(detectLanguage("ko-KR")).toBe("es");
    expect(detectLanguage(null)).toBe("es");
  });
});
