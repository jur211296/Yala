/**
 * Lote 3 de «Yala web como la app»: la navegación. Qué abre cada dirección y qué se marca en la barra lateral y en las
 * pestañas del celular. El recorrido en navegador (teclado, ⌘K, 390 px) es
 * `docs/web-app/parecida-a-la-app/herramientas/recorrido-navegacion.mjs`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import {
  capaDe,
  crearNavegacion,
  escribirDireccion,
  FULL_CLOUD,
  leerDireccion,
  pathOf,
  secFromPath,
  SECTIONS,
  segmentOf,
  shortcutLabel,
  SIDE,
  sideOf,
  tabOf,
  TABS,
  TABS_SOLO,
  type Sec,
  type Ventana,
} from "../src/client/app/navegacion";
import { TEXTOS } from "../src/client/i18n/areas/navegacion";

// Sin tipos: usa el almacén del navegador, que la compilación de las pruebas no conoce.
const { ACCESOS, destinoDe } = (await import(/* @vite-ignore */ new URL("../src/client/app/disposicion.ts", import.meta.url).href)) as {
  ACCESOS: readonly string[];
  destinoDe: (a: string, home: Sec) => { sec: Sec } | null;
};

describe("las direcciones de antes siguen funcionando", () => {
  it.each([
    ["/", "panel"],
    ["/registros", "registros"],
    ["/registros/", "registros"],
    ["/bandeja", "bandeja"],
    ["/presupuestos", "presupuestos"],
    ["/pagos", "pagos"],
    ["/cuotas", "cuotas"],
    ["/cuentas", "cuentas"],
    ["/estadisticas", "estadisticas"],
    ["/grupos", "grupos"],
    ["/configurar", "configurar"],
    ["/mas", "mas"],
    ["/planificacion", "planificacion"],
    ["/no-existe", "panel"],
  ] as const)("%s abre %s", (url, sec) => {
    expect(secFromPath(url, "panel")).toBe(sec);
  });

  it("una cuenta «solo Grupos» abre en Grupos", () => {
    expect(secFromPath("/", "grupos")).toBe("grupos");
    expect(pathOf("grupos", "grupos")).toBe("/");
  });

  it("cada sección vuelve a su propia dirección", () => {
    for (const s of SECTIONS) expect(secFromPath(pathOf(s, "panel"), "panel")).toBe(s);
  });
});

describe("Planificación reúne Presupuestos, Pagos planificados y Cuotas", () => {
  it("/presupuestos y /planificacion abren Presupuestos; /pagos y /cuotas, el suyo", () => {
    expect(segmentOf("presupuestos")).toBe("presupuestos");
    expect(segmentOf("planificacion")).toBe("presupuestos");
    expect(segmentOf("pagos")).toBe("pagos");
    expect(segmentOf("cuotas")).toBe("cuotas");
  });

  it("las cuatro marcan Planificación en la barra lateral", () => {
    for (const s of ["planificacion", "presupuestos", "pagos", "cuotas"] as Sec[]) expect(sideOf(s)).toBe("planificacion");
    expect(sideOf("registros")).toBe("registros");
  });

  it("Cuentas cuelga del Panel: marca Panel en la barra y en las pestañas, y es de la nube completa", () => {
    expect([sideOf("cuentas"), tabOf("cuentas", false)]).toEqual(["panel", "panel"]);
    expect(FULL_CLOUD).toContain("cuentas");
  });

  it("es de la nube completa: una cuenta «solo Grupos» no la ve", () => {
    for (const s of ["planificacion", "presupuestos", "pagos", "cuotas"] as Sec[]) expect(FULL_CLOUD).toContain(s);
  });
});

describe("las pestañas del celular", () => {
  it("Panel, Registros, Planificación y Grupos marcan la suya; la Bandeja ninguna; el resto, Más", () => {
    expect(TABS).toEqual(["panel", "registros", "planificacion", "grupos", "mas"]);
    for (const s of TABS) expect(tabOf(s, false)).toBe(s);
    for (const s of ["presupuestos", "pagos", "cuotas", "metas"] as Sec[]) expect(tabOf(s, false)).toBe("planificacion");
    expect(tabOf("personas", false)).toBe("grupos");
    expect(tabOf("bandeja", false)).toBeNull();
    for (const s of ["estadisticas", "reportes", "ia", "configurar"] as Sec[]) expect(tabOf(s, false)).toBe("mas");
  });

  it("una cuenta «solo Grupos» tiene Grupos y Ajustes", () => {
    expect(TABS_SOLO).toEqual(["grupos", "configurar"]);
    expect(tabOf("grupos", true)).toBe("grupos");
    expect(tabOf("personas", true)).toBe("grupos");
    expect(tabOf("configurar", true)).toBe("configurar");
    for (const s of ["panel", "bandeja", "planificacion", "mas"] as Sec[]) expect(tabOf(s, true)).toBeNull();
  });
});

describe("el marco del rediseño (28-dic-2026)", () => {
  const leer = (f: string) => readFileSync(new URL(`../src/client/${f}`, import.meta.url), "utf8");
  const css = leer("app.css").replace(/\/\*[\s\S]*?\*\//g, "");
  const shell = leer("app/Shell.tsx");

  it("a toda sección se llega desde la barra lateral y, en el celular, desde las pestañas o «Más»", () => {
    expect(SIDE).toEqual(["panel", "bandeja", "registros", "planificacion", "grupos", "estadisticas", "reportes"]);
    // Yala IA y Ajustes van al pie de la barra; Ajustes, además, cierra «Más».
    const enBarra = new Set<Sec>([...SIDE, "ia", "configurar"]);
    // «Más» lleva a cada pantalla, estén o no en la barra (`paridad3-navegacion-bienvenida/`).
    const enCelular = new Set<Sec>([...TABS, ...ACCESOS.flatMap((a) => destinoDe(a, "panel")?.sec ?? [])]);
    for (const s of SECTIONS.filter((x) => x !== "mas")) {
      expect(enBarra, s).toContain(sideOf(s));
      expect(enCelular, s).toContain(sideOf(s));
    }
  });

  it("los cortes son 760 y 1.120 px: barra completa, íconos y celular", () => {
    expect(css).toMatch(/\.app \{\s*display: grid;\s*grid-template-columns: 252px /);
    const medio = css.match(/@media \(min-width: 761px\) and \(max-width: 1120px\) \{([\s\S]*?)\n\}/)![1]!;
    expect(medio).toMatch(/grid-template-columns: 76px /);
    // En íconos el nombre se esconde a la vista, no a los lectores de pantalla.
    const nombres = medio.match(/\.side :is\(([^)]*)\) \{\s*position: absolute;[^}]*\}/)!;
    expect(nombres[1]).toContain(".nv .sp");
    expect(nombres[0]).toMatch(/clip-path/);
    expect(nombres[0]).not.toMatch(/display: none/);
  });

  it("Registrar abre la hoja y el «+» del celular, su menú; los dos, solo con la nube completa", () => {
    expect(shell).toMatch(/\{full \? \(\s*<button className="btn-p reg"/);
    expect(shell).toMatch(/\{full \? \(\s*<BotonMas /);
  });

  it("los saldos de la barra se tapan con el ojo, y sin la Gota queda un ícono", () => {
    const cuentas = shell.slice(shell.indexOf("function CuentasDeLaBarra"), shell.indexOf("export function Shell("));
    expect(cuentas.match(/className="amt"/g)).toHaveLength(2);
    expect(css).toMatch(/\.hideamt \.amt,/);
    expect(shell).toMatch(/conGota \? <Gota lado=\{44\} mov="viva" \/> : <span className="lia-i">/);
  });

  it.each(Object.keys(TEXTOS))("los nombres del marco en %s", (l) => {
    const { registrar, tusCuentas, quePreguntas } = TEXTOS[l as keyof typeof TEXTOS];
    for (const x of [registrar, tusCuentas, quePreguntas]) expect(x.trim()).not.toBe("");
    expect(registrar.length).toBeLessThanOrEqual(12);
  });
});

describe("el atajo de la búsqueda", () => {
  it("se escribe ⌘K en Apple y Ctrl K en el resto", () => {
    expect(shortcutLabel("MacIntel")).toBe("⌘K");
    expect(shortcutLabel("iPhone")).toBe("⌘K");
    expect(shortcutLabel("Win32")).toBe("Ctrl K");
    expect(shortcutLabel("Linux x86_64")).toBe("Ctrl K");
  });
});

describe("/planificacion la sirve el Worker sin configuración nueva", () => {
  it("staging y producción devuelven la página para cualquier dirección que no es /api ni /auth", () => {
    const toml = readFileSync(new URL("../wrangler.toml", import.meta.url), "utf8");
    const blocks = [...toml.matchAll(/\[(?:env\.production\.)?assets\]([\s\S]*?)(?=\n\[)/g)].map((m) => m[1]!);
    expect(blocks).toHaveLength(2);
    for (const b of blocks) expect(b).toMatch(/not_found_handling\s*=\s*"single-page-application"/);
  });
});

describe("cada detalle tiene su dirección", () => {
  it.each(["/registros/8F1C-a", "/grupos/8F1C-a", "/presupuestos/8F1C-a", "/pagos/8F1C-a", "/cuotas/8F1C-a", "/cuentas/8F1C-a"])("%s", (url) => {
    const d = leerDireccion(url, "panel");
    expect(d).toEqual({ sec: url.split("/")[1], id: "8F1C-a", q: {} });
    expect(escribirDireccion(d, "panel")).toBe(url);
  });

  it("una sección sin detalle, un id raro o de más abre la de inicio, como cualquier dirección que no existe", () => {
    for (const url of ["/estadisticas/x", "/panel/x", "/grupos/a/b", "/grupos/%3Cb%3E", "/registros/a b", `/registros/${"a".repeat(81)}`]) {
      expect(leerDireccion(url, "panel"), url).toEqual({ sec: "panel", id: null, q: {} });
    }
  });

  it("los filtros y la pestaña van y vuelven, con tildes y signos", () => {
    const url = escribirDireccion({ sec: "registros", id: "m1", q: { periodo: "todo", cuenta: "Niños & casa", categoria: undefined } }, "panel");
    expect(url).not.toMatch(/[ ñ]/);
    expect(leerDireccion(url, "panel")).toEqual({ sec: "registros", id: "m1", q: { periodo: "todo", cuenta: "Niños & casa" } });
    expect(leerDireccion("/grupos/g1?pestana=gastos", "panel").q).toEqual({ pestana: "gastos" });
    expect(leerDireccion("/cuotas/v1?pestana=ventas&monto=300", "panel")).toEqual({ sec: "cuotas", id: "v1", q: { pestana: "ventas" } });
    expect(leerDireccion("/cuentas/c1?periodo=pasado&linea=c2&saldo=300", "panel")).toEqual({ sec: "cuentas", id: "c1", q: { periodo: "pasado", linea: "c2" } });
  });

  it("un texto buscado, un importe o lo que no esté en la lista no se escribe ni se lee", () => {
    expect(escribirDireccion({ sec: "registros", q: { texto: "farmacia", importe: "38.50" } }, "panel")).toBe("/registros");
    expect(leerDireccion("/registros?texto=farmacia&importe=38.50", "panel").q).toEqual({});
  });

  it("en una cuenta «solo Grupos» la lista es «/» y un grupo, su dirección", () => {
    expect(escribirDireccion({ sec: "grupos" }, "grupos")).toBe("/");
    expect(escribirDireccion({ sec: "grupos", id: "g1" }, "grupos")).toBe("/grupos/g1");
  });
});

/** Un navegador de mentira: solo el historial, y `back()` avisa más tarde, como el de verdad. */
function navegador(url: string) {
  const pasos: { url: string; estado: unknown }[] = [{ url, estado: null }];
  let i = 0;
  const oyentes: (() => void)[] = [];
  const mover = async (n: number) => {
    i = Math.min(pasos.length - 1, Math.max(0, i + n));
    await Promise.resolve();
    oyentes.forEach((f) => f());
  };
  const w: Ventana = {
    location: {
      get pathname() {
        return pasos[i]!.url.split("?")[0]!;
      },
      get search() {
        const s = pasos[i]!.url.split("?")[1];
        return s ? `?${s}` : "";
      },
    },
    history: {
      get state() {
        return structuredClone(pasos[i]!.estado);
      },
      pushState: (estado, _, u) => {
        pasos.splice(i + 1, pasos.length, { url: u, estado: structuredClone(estado) });
        i++;
      },
      replaceState: (estado, _, u) => {
        pasos[i] = { url: u, estado: structuredClone(estado) };
      },
      back: () => void mover(-1),
    },
    addEventListener: (_, f) => void oyentes.push(f),
  };
  return { w, mover, pasos, aqui: () => i };
}
const espera = () => new Promise((r) => setTimeout(r, 0));

describe("Atrás y Adelante", () => {
  it("Panel → Grupos → un grupo → su hoja: Atrás cierra la hoja, luego el grupo, y vuelve a la lista", async () => {
    const b = navegador("/");
    const n = crearNavegacion(b.w);
    n.ir("/grupos");
    n.ir("/grupos/g1");
    n.abrir({ tipo: "gasto" });
    expect(capaDe(n.paso(), "gasto")).toBeDefined();
    await b.mover(-1);
    expect(n.paso()).toMatchObject({ url: "/grupos/g1", capas: [] });
    await b.mover(-1);
    expect(n.paso().url).toBe("/grupos");
    await b.mover(2);
    expect(n.paso()).toMatchObject({ url: "/grupos/g1", capas: [{ tipo: "gasto" }] });
  });

  it("cerrar lo que se abrió desde la web es volver atrás, y dos cierres seguidos no retroceden dos pasos", async () => {
    const b = navegador("/");
    const n = crearNavegacion(b.w);
    n.ir("/registros");
    n.ir("/registros/m1");
    n.cerrar("/registros");
    n.cerrar("/registros");
    await espera();
    expect(n.paso().url).toBe("/registros");
    expect(b.aqui()).toBe(1);
  });

  it("cerrar lo que se abrió por un enlace deja su lista, sin salir de la web", () => {
    const b = navegador("/grupos/g1?pestana=pagos");
    const n = crearNavegacion(b.w);
    n.cerrar("/grupos");
    expect(n.paso().url).toBe("/grupos");
    expect(b.pasos).toHaveLength(1);
  });

  it("si el paso anterior no es su lista, cerrar va a la lista y no a donde se estaba", () => {
    const b = navegador("/");
    const n = crearNavegacion(b.w);
    n.ir("/grupos/g1");
    n.cerrar("/grupos");
    expect(n.paso().url).toBe("/grupos");
    expect(b.aqui()).toBe(1);
  });

  it("desde la búsqueda, cerrar un registro vuelve a los resultados, y cerrarlos, a la pantalla de antes", async () => {
    const b = navegador("/estadisticas");
    const n = crearNavegacion(b.w);
    n.abrir({ tipo: "buscar" });
    n.ir("/registros/m1", { debajo: "/estadisticas", capas: [{ tipo: "buscar" }, { tipo: "registro", id: "m1" }] });
    n.cerrar();
    await espera();
    expect(n.paso()).toMatchObject({ url: "/estadisticas", capas: [{ tipo: "buscar" }], debajo: null });
    n.cerrar();
    await espera();
    expect(n.paso()).toMatchObject({ url: "/estadisticas", capas: [] });
  });

  it("un filtro no añade pasos, y recargar conserva lo abierto y el texto buscado", () => {
    const b = navegador("/registros");
    const n = crearNavegacion(b.w);
    n.ir("/registros?periodo=todo", { reemplazar: true });
    n.anotarTexto("farmacia");
    n.abrir({ tipo: "nuevo" });
    expect(b.pasos).toHaveLength(2);
    expect(b.pasos.map((p) => p.url).join()).not.toContain("farmacia");
    expect(crearNavegacion(b.w).paso()).toEqual(n.paso());
    expect(n.paso()).toMatchObject({ url: "/registros?periodo=todo", texto: "farmacia", capas: [{ tipo: "nuevo" }], desde: "/registros?periodo=todo" });
  });

  it("un estado ajeno o roto en el historial no rompe la página", () => {
    const b = navegador("/pagos");
    b.pasos[0]!.estado = { capas: [null, 3, { tipo: 1 }], debajo: 4, texto: {}, desde: [] };
    expect(crearNavegacion(b.w).paso()).toEqual({ url: "/pagos", capas: [], debajo: null, texto: "", desde: null });
  });
});

describe("un cierre que llega tarde (pulido 2 de la auditoría del 17-dic)", () => {
  /** Panel → Registros → su hoja de Exportar, ya pulsado «Exportar». */
  const exportando = (url = "/") => {
    const b = navegador(url);
    const n = crearNavegacion(b.w);
    n.ir("/registros");
    n.abrir({ tipo: "exportar" });
    return { b, n, hoja: capaDe(n.paso(), "exportar")! };
  };

  it("si nadie la cerró, cierra su hoja y se queda en Registros", async () => {
    const { b, n, hoja } = exportando();
    n.cerrarSuya(hoja);
    await espera();
    expect(n.paso()).toMatchObject({ url: "/registros", capas: [] });
    expect(b.aqui()).toBe(1);
  });

  it("si la persona ya la cerró con Esc, no toca el historial", async () => {
    const { b, n, hoja } = exportando();
    n.cerrar();
    await espera();
    n.cerrarSuya(hoja);
    await espera();
    expect(n.paso()).toMatchObject({ url: "/registros", capas: [] });
    expect(b.aqui()).toBe(1);
  });

  it("si Esc y el final llegan a la vez, retrocede un solo paso", async () => {
    const { b, n, hoja } = exportando();
    n.cerrar();
    n.cerrarSuya(hoja);
    await espera();
    expect(n.paso().url).toBe("/registros");
    expect(b.aqui()).toBe(1);
  });

  it("si la cerró y se fue a otra sección, o abrió otra hoja igual, se queda donde está", async () => {
    const { b, n, hoja } = exportando();
    n.cerrar();
    await espera();
    n.ir("/grupos");
    n.cerrarSuya(hoja);
    await espera();
    expect(n.paso().url).toBe("/grupos");
    await b.mover(-1);
    n.abrir({ tipo: "exportar" });
    n.cerrarSuya(hoja);
    await espera();
    expect(capaDe(n.paso(), "exportar")).toBeDefined();
  });

  it("con la búsqueda encima, la búsqueda se queda; al cerrarla, la hoja acabada ya no está y no sobra un paso", async () => {
    const { b, n, hoja } = exportando();
    n.abrir({ tipo: "buscar" });
    n.cerrarSuya(hoja);
    await espera();
    expect(n.paso().capas.map((c) => c.tipo)).toEqual(["buscar"]);
    n.cerrar();
    await espera();
    await espera();
    expect(n.paso()).toMatchObject({ url: "/registros", capas: [] });
    expect(b.aqui()).toBe(1);
  });

  it("también tras recargar con la hoja abierta, y sin hoja no hace nada", async () => {
    const { b } = exportando();
    const n = crearNavegacion(b.w);
    n.cerrarSuya(undefined);
    n.cerrarSuya(capaDe(n.paso(), "exportar"));
    await espera();
    expect(n.paso()).toMatchObject({ url: "/registros", capas: [] });
  });

  it("exportar, enviar, el gasto y el pago cierran así", () => {
    const leer = (f: string) => readFileSync(new URL(`../src/client/app/${f}`, import.meta.url), "utf8");
    const tramo = (src: string, desde: string, hasta: string) => src.slice(src.indexOf(desde), src.indexOf(hasta, src.indexOf(desde)));
    const tarde: [string, string, string, number][] = [
      ["Registros.tsx", "const exportar = async", "const groups = useMemo", 1],
      ["Shell.tsx", "{apuntar ? (", "{buscar ? (", 5],
      ["Grupos.tsx", "const done = ", "const opts = ", 1],
      ["Personas.tsx", "onDone={(msg)", "</Abierto>", 1],
    ];
    for (const [f, desde, hasta, veces] of tarde) {
      const codigo = tramo(leer(f), desde, hasta);
      expect(codigo.match(/nav\(\)\.cerrarSuya\(/g), f).toHaveLength(veces);
      expect(codigo, f).not.toMatch(/(?<!on\w+=\{)\bcerrar\(\)/);
    }
  });
});

describe("la Bandeja y su detalle", () => {
  it("Bandeja → un gasto → Atrás enseña la lista; otra vez Atrás, la pantalla de antes", async () => {
    const b = navegador("/registros");
    const n = crearNavegacion(b.w);
    n.ir("/bandeja", { debajo: "/registros" });
    n.abrir({ tipo: "pendiente", id: "p1" });
    expect(capaDe(n.paso(), "pendiente")?.id).toBe("p1");
    await b.mover(-1);
    expect(n.paso()).toMatchObject({ url: "/bandeja", debajo: "/registros", capas: [] });
    await b.mover(-1);
    expect(n.paso()).toMatchObject({ url: "/registros", debajo: null });
  });

  it("Esc en el detalle vuelve a la lista, también si se entró por /bandeja", async () => {
    const b = navegador("/bandeja");
    const n = crearNavegacion(b.w);
    n.abrir({ tipo: "pendiente", id: "p1" });
    n.cerrar();
    await espera();
    expect(n.paso()).toMatchObject({ url: "/bandeja", capas: [] });
  });

  it("la lista abre el detalle por el historial, con su identificador y sin importe ni texto", () => {
    const src = readFileSync(new URL("../src/client/app/Bandeja.tsx", import.meta.url), "utf8");
    expect(src).toContain('nav().abrir({ tipo: "pendiente", id: b.sync_id, lista:');
    expect(src).toContain('capaDe(usePaso(), "pendiente")');
    expect(src).not.toContain("onOpen={setAbierto}");
  });
});

describe("Reportes (lote 19 de la auditoría del 16-dic)", () => {
  it("/reportes abre la Comparativa, va en la barra lateral y en el celular cuelga de «Más»", () => {
    expect(secFromPath("/reportes", "panel")).toBe("reportes");
    expect(SECTIONS).toContain("reportes");
    expect(FULL_CLOUD).toContain("reportes");
    expect(sideOf("reportes")).toBe("reportes");
    expect(tabOf("reportes", false)).toBe("mas");
  });

  it("el período, con qué se compara y los niveles van y vuelven; un importe no se escribe", () => {
    const url = escribirDireccion({ sec: "reportes", q: { periodo: "pasado", contra: "anio", niveles: "tipo,cuenta,categoria", importe: "38.50" } }, "panel");
    expect(url).not.toMatch(/importe|38/);
    expect(leerDireccion(url, "panel")).toEqual({ sec: "reportes", id: null, q: { periodo: "pasado", contra: "anio", niveles: "tipo,cuenta,categoria" } });
    expect(leerDireccion("/reportes/x", "panel").sec).toBe("panel");
  });
});
