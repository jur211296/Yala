/**
 * Los montos se escriben igual en la app y en la web (29-dic-2026, YAL-825): un caso por diferencia del ticket
 * `paridad-formato-de-montos`, con su ejemplo.
 */
import { readFileSync } from "node:fs";
import { createElement, type ReactElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, describe, expect, it, vi } from "vitest";
import { LANGS, loadLang } from "../../src/client/i18n";
import { SIMBOLOS } from "../../src/client/app/divisa";
import { magnitudDelCambio, textoDelCambio } from "../../src/client/app/estadisticas/cambio";
import { cifraDeEje, money, moneyCompleto } from "../../src/client/app/format";
import { fijarPreferencias } from "../../src/client/app/preferencias";
import { cifraCorta } from "../../src/client/app/registro";
import { PREFERENCIAS_DE_FABRICA } from "../../src/worker/lecturas/preferencias";

type PropsDeMonto = { importe: number; divisa: string; signo?: boolean; className?: string; completa?: boolean };
const { Monto, MontoCompleto } = (await import(/* @vite-ignore */ new URL("../../src/client/app/Monto.tsx", import.meta.url).href)) as {
  Monto: (p: PropsDeMonto) => ReactElement;
  MontoCompleto: (p: PropsDeMonto) => ReactElement;
};

const plano = (s: string) => s.replace(/\s/g, " ");
const region = (...languages: string[]) => vi.stubGlobal("navigator", { languages });
const texto = (html: string) => plano(html.replace(/<[^>]+>/g, ""));

afterEach(() => {
  vi.unstubAllGlobals();
  fijarPreferencias(PREFERENCIAS_DE_FABRICA);
});

describe("AJU-02 · los decimales elegidos valen en los totales, no en cada registro", () => {
  it("«Sin decimales», gasto de 12.50: el registro dice S/ 12.50 y el total, sin decimales", () => {
    region("es-PE");
    fijarPreferencias({ ...PREFERENCIAS_DE_FABRICA, decimales: 0 });
    expect(plano(moneyCompleto(12.5, "PEN"))).toBe("S/ 12.50");
    expect(texto(renderToStaticMarkup(createElement(MontoCompleto, { importe: 12.5, divisa: "PEN" })))).toBe("S/ 12.50");
    expect(texto(renderToStaticMarkup(createElement(Monto, { importe: 12.5, divisa: "PEN" })))).toBe("S/ 12");
    expect(plano(money(1234.56, "PEN"))).toBe("S/ 1,235");
  });

  it("las pantallas que nombran una operación usan la precisión completa", () => {
    const fuente = (f: string) => readFileSync(new URL(`../../src/client/app/${f}.tsx`, import.meta.url), "utf8");
    // Todo lo de estas pantallas es una operación: ni un `money()` ni un `Monto` que sigan los decimales elegidos.
    for (const f of ["GastoGrupo", "Grupos", "GrupoGestion", "Personas", "DividirBoleta", "Bandeja", "BandejaDetalle", "PagoDetalle", "Favoritos", "Importar", "Busqueda", "Apuntar"]) {
      expect(fuente(f), f).not.toMatch(/(?<![\w.])money\(|<Monto\s/);
    }
    for (const f of ["FilaRegistro", "Cuotas", "Metas", "Pagos", "panel/Tarjetas"]) expect(fuente(f), f).toMatch(/moneyCompleto\(|<MontoCompleto\s/);
  });
});

describe("AJU-16 · cada divisa con el símbolo de la app", () => {
  it("100 CAD y 100 USD no se confunden", () => {
    region("es-PE");
    expect(plano(money(100, "CAD"))).toBe("C$ 100.00");
    expect(plano(money(100, "USD"))).toBe("$ 100.00");
    expect(plano(money(100, "PAB"))).toBe("B/. 100.00");
  });

  it("la tabla es la de `CurrencyCode.symbol`, con las mismas divisas", () => {
    const swift = readFileSync(new URL("../../../Yala/Utils/CurrencyUtils.swift", import.meta.url), "utf8");
    const desde = swift.indexOf("var symbol: String");
    const bloque = swift.slice(desde, swift.indexOf("\n    }\n", desde));
    const app: Record<string, string> = {};
    for (const [, casos, simbolo] of bloque.matchAll(/case ([^:]+):\s*(?:return )?"([^"]*)"/g)) {
      for (const [, c] of casos!.matchAll(/\.(\w+)/g)) app[c!.toUpperCase()] = simbolo!;
    }
    expect(Object.keys(app).length).toBeGreaterThan(50);
    expect(SIMBOLOS).toEqual(app);
  });
});

describe("AJU-44 y AJU-45 · símbolo delante, con espacio, y el signo pegado a la cifra", () => {
  it("un gasto de 20 soles es «S/ -20.00», y con signo, «S/ +20.00»", () => {
    region("es-PE");
    expect(plano(money(-20, "PEN"))).toBe("S/ -20.00");
    expect(plano(money(20, "PEN", { sign: true }))).toBe("S/ +20.00");
    expect(texto(renderToStaticMarkup(createElement(Monto, { importe: -20, divisa: "PEN" })))).toBe("S/ -20.00");
    expect(plano(money(-0.001, "PEN"))).toBe("S/ 0.00");
  });

  it("1234.50 euros en España: «€ 1.234,50»", () => {
    region("es-ES");
    expect(plano(money(1234.5, "EUR"))).toBe("€ 1.234,50");
  });

  it("en los 16 idiomas el símbolo va delante", async () => {
    region("de-DE");
    for (const { code } of LANGS) {
      await loadLang(code);
      expect(plano(money(-1234.5, "EUR")), code).toBe("€ -1.234,50");
    }
  });
});

describe("AJU-46 · puntos y comas de la región del navegador", () => {
  it("con Yala en español, España escribe 1.234,50 y Perú 1,234.50", async () => {
    await loadLang("es");
    region("es-ES", "es");
    expect(money(1234.5, null)).toBe("1.234,50");
    region("es-PE");
    expect(money(1234.5, null)).toBe("1,234.50");
  });

  it("manda la primera etiqueta con región; sin ninguna, el idioma de Yala", async () => {
    region("es", "de-DE", "en-US");
    expect(money(1234.5, null)).toBe("1.234,50");
    await loadLang("es");
    region("es");
    expect(money(1234.5, null)).toBe("1,234.50");
  });

  it("siempre cifras latinas", () => {
    region("ar-EG");
    expect(money(1234.5, "EGP")).toMatch(/^E£\s1.234.50$/);
  });
});

describe("AJU-47 · la cifra corta de las gráficas", () => {
  it("1500 es «1.5K» también en español de España", () => {
    region("es-ES");
    expect(cifraDeEje(1500)).toBe("1.5K");
    expect(cifraDeEje(1500, 500)).toBe("1.5K");
  });

  it("los decimales salen del paso, sin ceros de sobra y sin millones, como `axisK`", () => {
    expect([1750, 1800, 1850].map((v) => cifraDeEje(v, 50))).toEqual(["1.75K", "1.8K", "1.85K"]);
    expect([0, 5000, 10000].map((v) => cifraDeEje(v, 5000))).toEqual(["0", "5K", "10K"]);
    expect(cifraDeEje(1_500_000, 500_000)).toBe("1500K");
    expect(cifraDeEje(-40_000, 20_000)).toBe("-40K");
    expect(cifraDeEje(850)).toBe("850");
  });

  it("el calendario, con la cifra corta de la app", () => {
    region("en-US");
    expect(cifraCorta(10_500)).toBe("10.5k");
  });
});

describe("EST-52 · el porcentaje de cambio", () => {
  const de = (antes: number, ahora: number) => ((ahora - antes) / Math.abs(antes)) * 100;

  it("los tres ejemplos del ticket", () => {
    region("es-PE");
    expect(plano(textoDelCambio(de(1000, 1045)))).toBe("4.5 %");
    expect(plano(textoDelCambio(de(10, 200)))).toBe("> 999 %");
    expect(plano(textoDelCambio(de(1000, 1004)))).toBe("0.4 %");
    expect(magnitudDelCambio(de(1000, 1004))).toBe("menor");
  });

  it("los umbrales de `ComparisonChange`", () => {
    region("es-PE");
    expect(magnitudDelCambio(0.04)).toBe("igual");
    expect(magnitudDelCambio(-0.05)).toBe("menor");
    expect(magnitudDelCambio(-1)).toBe("normal");
    expect(plano(textoDelCambio(-27.4))).toBe("27 %");
    expect(plano(textoDelCambio(999))).toBe("999 %");
  });

  it("Reportes y Estadísticas usan la misma regla", () => {
    for (const f of ["Reportes.tsx", "estadisticas/Distribucion.tsx"]) {
      const s = readFileSync(new URL(`../../src/client/app/${f}`, import.meta.url), "utf8");
      expect(s, f).toContain("magnitudDelCambio(");
      expect(s, f).toContain("textoDelCambio(");
    }
  });
});
