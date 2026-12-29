/**
 * La Gota en la web (pieza 2 del rediseño, 28-dic-2026).
 *
 * 1. El dibujo es el del iPhone: los mismos 18 estados que `MascotaEstado.swift` y los colores de `MascotaPaleta.swift`.
 * 2. Una sola se mueve por página, y con «Reducir movimiento» ninguna.
 * 3. Hasta 64 px en pantallas de uso.
 * 4. Oculta en Ajustes, desaparece el dibujo y se quedan el texto y sus botones.
 * 5. `mascota.css` no trae degradados, colores sueltos ni tamaños de letra fuera de los seis.
 */
import { readFileSync } from "node:fs";
import * as React from "react";
import { createElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, describe, expect, it } from "vitest";
import { crearTurno, ESTADOS, gotaVisible, guardarGotaVisible, ladoVisible, suscribirGotaVisible, TOPE_EN_USO } from "../src/client/app/mascota/mascota";
import { TEXTOS } from "../src/client/i18n/areas/mascota";

const leer = (ruta: string) => readFileSync(new URL(ruta, new URL("../../", import.meta.url)), "utf8");
const SWIFT = "Yala/App/DesignSystem/Mascota";

type Pieza = (p: Record<string, unknown>) => ReactNode;
// El compilador de las pruebas traduce el JSX a `React.createElement`.
(globalThis as { React?: unknown }).React = React;
/** Los `.tsx` se importan por dirección: las pruebas compilan con los tipos del Worker, sin JSX. */
async function pieza(nombre: "Gota" | "GotaDice" | "Vacio"): Promise<(p?: Record<string, unknown>) => string> {
  const url = new URL(`../src/client/app/mascota/${nombre}.tsx`, import.meta.url).href;
  const m = (await import(/* @vite-ignore */ url)) as Record<string, Pieza>;
  return (p = {}) => renderToStaticMarkup(createElement(m[nombre]!, p));
}

const g = globalThis as { localStorage?: unknown };
function memStorage() {
  const m = new Map<string, string>();
  return { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
}
afterEach(() => {
  g.localStorage = memStorage();
  guardarGotaVisible(true);
  delete g.localStorage;
});

describe("el dibujo", () => {
  it("tiene los estados de la app, ni uno más ni uno menos", () => {
    const swift = leer(`${SWIFT}/MascotaEstado.swift`);
    const cuerpo = swift.slice(swift.indexOf("enum MascotaEstado"), swift.indexOf("var caras"));
    expect([...cuerpo.matchAll(/^ {4}case (\w+)$/gm)].map((m) => m[1]).sort()).toEqual([...ESTADOS].sort());
  });

  it("cada estado se dibuja, y solo comparten dibujo los dos errores", async () => {
    const Gota = await pieza("Gota");
    const sinClase = (h: string) => h.replace(/e-\w+/, "");
    const dibujos = ESTADOS.map((estado) => sinClase(Gota({ estado })));
    for (const d of dibujos) expect(d).toMatch(/^<svg/);
    expect(sinClase(Gota({ estado: "error" }))).toBe(sinClase(Gota({ estado: "iaNoPudo" })));
    expect(new Set(dibujos).size).toBe(ESTADOS.length - 1);
  });

  it("usa los colores de la paleta de la app", async () => {
    const paleta = leer(`${SWIFT}/MascotaPaleta.swift`);
    const deLaApp = new Set([...paleta.matchAll(/rgb\(0x(\w\w), 0x(\w\w), 0x(\w\w)\)/g)].map((m) => `#${m[1]}${m[2]}${m[3]}`.toUpperCase()));
    // Los que la app calcula mezclando el cuerpo con blanco o negro (`pintarCuerpo`), y el blanco y la sombra.
    const mezclas = ["#7679F3", "#494BB7", "#2B2D6C", "#FFFFFF", "#000000"];
    const Gota = await pieza("Gota");
    const usados = new Set(ESTADOS.flatMap((estado) => [...Gota({ estado }).matchAll(/#[0-9A-Fa-f]{6}\b/g)].map((m) => m[0].toUpperCase())));
    expect([...usados].filter((c) => !deLaApp.has(c) && !mezclas.includes(c))).toEqual([]);
  });

  it("es decorativa: no la lee un lector de pantalla", async () => {
    expect((await pieza("Gota"))()).toContain('aria-hidden="true"');
  });
});

describe("los límites de uso", () => {
  it("64 px en uso; más grande solo con `amplia`", async () => {
    expect(TOPE_EN_USO).toBe(64);
    expect([ladoVisible(56), ladoVisible(112), ladoVisible(112, true)]).toEqual([56, 64, 112]);
    const Gota = await pieza("Gota");
    expect(Gota({ lado: 112 })).toContain('width="64"');
    expect(Gota({ lado: 112, amplia: true })).toContain('width="112"');
  });

  it("se mueve una: gana el gesto, luego el saludo, luego la de la barra lateral", () => {
    const t = crearTurno();
    const [barra, consejo, vacio, otro] = [{}, {}, {}, {}];
    const mueven = () => [barra, consejo, vacio, otro].filter(t.leToca);
    t.pedir(barra, "viva", true);
    expect(mueven()).toEqual([barra]);
    t.pedir(consejo, "saluda", true);
    expect(mueven()).toEqual([consejo]);
    t.pedir(vacio, "gesto", true);
    t.pedir(otro, "gesto", true);
    expect(mueven()).toEqual([vacio]);
    t.soltar(vacio);
    expect(mueven()).toEqual([otro]);
    t.soltar(otro);
    t.soltar(consejo);
    expect(mueven()).toEqual([barra]);
  });

  it("la que no se ve no gasta el turno, y la que ya saludó no lo vuelve a pedir", () => {
    const t = crearTurno();
    const [barra, celular, saludo] = [{}, {}, {}];
    let avisos = 0;
    t.suscribir(() => avisos++);
    t.pedir(barra, "viva", false);
    t.pedir(celular, "viva", true);
    expect([t.leToca(barra), t.leToca(celular)]).toEqual([false, true]);
    t.pedir(saludo, "saluda", false);
    t.ver(saludo, true);
    expect(t.leToca(saludo)).toBe(true);
    t.soltar(saludo);
    t.ver(saludo, false);
    t.ver(saludo, true);
    expect(t.leToca(celular)).toBe(true);
    t.ver(celular, false);
    expect([barra, celular, saludo].some(t.leToca)).toBe(false);
    expect(avisos).toBe(4);
  });
});

describe("el interruptor de Ajustes", () => {
  it("encendida de fábrica; se guarda en el navegador y avisa a quien la pinta", () => {
    g.localStorage = memStorage();
    expect(gotaVisible()).toBe(true);
    let avisos = 0;
    const soltar = suscribirGotaVisible(() => avisos++);
    guardarGotaVisible(false);
    expect(gotaVisible()).toBe(false);
    guardarGotaVisible(true);
    expect(gotaVisible()).toBe(true);
    soltar();
    guardarGotaVisible(false);
    expect(avisos).toBe(2);
  });

  it("si el navegador no deja guardar, vale para esta visita", () => {
    const falla = () => {
      throw new Error("bloqueado");
    };
    g.localStorage = { getItem: falla, setItem: falla, removeItem: falla };
    expect(gotaVisible()).toBe(true);
    guardarGotaVisible(false);
    expect(gotaVisible()).toBe(false);
  });

  it("oculta, quedan el mensaje, el vacío y sus botones", async () => {
    const [Gota, GotaDice, Vacio] = [await pieza("Gota"), await pieza("GotaDice"), await pieza("Vacio")];
    const boton = createElement("button", null, "Crear meta");
    const dice = { acciones: boton, children: "Vas bien" };
    const vacio = { de: "metas", accion: boton };
    expect(GotaDice(dice)).toMatch(/<svg.*Vas bien.*Crear meta/);
    expect(Vacio(vacio)).toMatch(/<svg.*¿Para qué quieres ahorrar\?.*Crear meta/);
    g.localStorage = memStorage();
    guardarGotaVisible(false);
    expect(Gota()).toBe("");
    for (const [html, texto] of [[GotaDice(dice), "Vas bien"], [Vacio(vacio), "¿Para qué quieres ahorrar?"]] as const) {
      expect(html).not.toContain("<svg");
      expect(html).toContain(texto);
      expect(html).toContain("Crear meta");
    }
  });
});

describe("los vacíos", () => {
  it("cada uno con su texto, y una pantalla puede poner el suyo", async () => {
    const Vacio = await pieza("Vacio");
    for (const [de, t] of Object.entries(TEXTOS.es.vacios)) {
      expect(Vacio({ de }), de).toContain(t.titulo);
      expect(Vacio({ de }), de).toContain(t.texto);
    }
    const propio = Vacio({ estado: "ayuda", titulo: "No encontré registros", texto: "Nada coincide." });
    expect(propio).toContain("No encontré registros");
    expect(propio).toContain("e-ayuda");
  });
});

describe("mascota.css", () => {
  const css = leer("webapp/src/client/app/mascota/mascota.css").replace(/\/\*[\s\S]*?\*\//g, "");

  it("sin degradados, sin colores sueltos y con los seis tamaños de letra", () => {
    expect(css).not.toMatch(/gradient\(|#[0-9a-f]{3,8}\b|rgba?\(/i);
    for (const m of css.matchAll(/font-size: (\d+)px/g)) expect([13, 15, 17, 22, 28, 44]).toContain(Number(m[1]));
  });

  it("con «Reducir movimiento» no se mueve nada", () => {
    const i = css.indexOf("@media (prefers-reduced-motion: no-preference)");
    const fin = css.indexOf("@keyframes");
    expect(i).toBeGreaterThan(0);
    expect(css.slice(0, i) + css.slice(fin)).not.toMatch(/animation(-\w+)?:/);
  });

  it("cada gesto que se usa existe", () => {
    const usados = new Set([...css.matchAll(/animation: (g-\w+)/g)].map((m) => m[1]));
    const hechos = new Set([...css.matchAll(/@keyframes (g-\w+)/g)].map((m) => m[1]));
    expect([...usados].sort()).toEqual([...hechos].sort());
  });
});
