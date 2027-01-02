/**
 * Paridad 3 · Perfil, temas, letra y nombres de Ajustes (YAL-883). Cada diferencia de los tickets con su ejemplo. Los valores que la app
 * escribe y sus textos se leen de su código y de sus `Localizable.strings`: si allí cambian, aquí se nota.
 */
import { afterEach, describe, expect, it } from "vitest";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { letraRelativa } from "../../letraRelativa";
import { LANGS, loadLang, type Lang } from "../../src/client/i18n";
import { ES } from "../../src/client/i18n/es";
import { TEXTOS } from "../../src/client/i18n/areas/apariencia";
import { TEXTOS as COMUN } from "../../src/client/i18n/areas/comun";
import { letras } from "../../src/client/app/letras";
import { borrarFotos, fotoDelPerfil, guardarFoto } from "../../src/client/app/ajustes/fotoGuardada";
import { fijarPersonaDeLaGota, gotaVisible, guardarGotaVisible } from "../../src/client/app/mascota/mascota";
import {
  edicionDelPerfil,
  estiloDePreferencias,
  fijarPreferencias,
  idiomaDeVoz,
  nombreHasta30,
  PERFIL_SIMBOLOS,
  prefs,
  textoDeLaGota,
  textoDePreferencia,
  textosDelPerfil,
} from "../../src/client/app/preferencias";
import { promedioDeBarras, promedioDelSaldo } from "../../src/client/app/estadisticas/promedio";
import { anotarPro, anotarTemaDelIPhone, esDePro, guardarTema, olvidarTemaDeLaCuenta, temaElegido, TEMAS } from "../../src/client/tema";
import { guardarPreferencias, IDIOMAS_DE_VOZ, leerPreferencias, preferenciaValida, PREFERENCIAS_DE_FABRICA, TEMA_DE_LA_APP } from "../../src/worker/lecturas/preferencias";

const WEB = new URL("../../", import.meta.url).pathname;
const REPO = join(WEB, "..");
const leer = (r: string) => readFileSync(join(REPO, r), "utf8");
const deLaApp = (l: string, clave: string, tabla = "Localizable") =>
  new RegExp(`^"${clave.replace(/\./g, "\\.")}"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)"`, "m").exec(leer(`Yala/Resources/${l}.lproj/${tabla}.strings`))?.[1];

function almacen() {
  const m = new Map<string, string>();
  return {
    getItem: (k: string) => m.get(k) ?? null,
    setItem: (k: string, v: string) => void m.set(k, String(v)),
    removeItem: (k: string) => void m.delete(k),
    key: (i: number) => [...m.keys()][i] ?? null,
    get length() {
      return m.size;
    },
  };
}
const g = globalThis as { localStorage?: unknown };
afterEach(() => {
  delete g.localStorage;
  fijarPreferencias(null);
  fijarPreferencias(PREFERENCIAS_DE_FABRICA);
});
const con = (filas: Record<string, string>) => leerPreferencias(Object.entries(filas).map(([key, value]) => ({ key, value })) as never);

describe("los temas (AJU-27)", () => {
  it("con Pro y tema Rosa en el iPhone, la web sale en Rosa; lo que se elija aquí manda y se puede volver", () => {
    g.localStorage = almacen();
    expect(temaElegido()).toBe("sistema");
    anotarTemaDelIPhone(con({ temaDeLaApp: "rosa" }).temaDeLaApp);
    expect(temaElegido()).toBe("rosa");
    guardarTema("claro");
    expect(temaElegido()).toBe("claro");
    guardarTema(null);
    expect(temaElegido()).toBe("rosa");
  });

  it("sin Pro, un tema de Pro se ve como Liquid Glass, el mismo al que vuelve la app", () => {
    g.localStorage = almacen();
    guardarTema("teal");
    anotarPro(false);
    expect(temaElegido()).toBe("liquid");
    anotarPro(true);
    expect(temaElegido()).toBe("teal");
    expect(leer("Yala/App/Views/Subscription/DowngradeResolutionSheet.swift")).toContain("themeManager.userChoice = .liquidGlass");
  });

  it("al salir se va el de la cuenta y se queda el de este navegador", () => {
    g.localStorage = almacen();
    anotarTemaDelIPhone("rosa");
    olvidarTemaDeLaCuenta();
    expect(temaElegido()).toBe("sistema");
    guardarTema("oscuro");
    olvidarTemaDeLaCuenta();
    expect(temaElegido()).toBe("oscuro");
  });

  it("son los nueve de la app, con los mismos de Pro, y un nombre que no se conoce no rompe nada", () => {
    expect([...new Set(Object.values(TEMA_DE_LA_APP))].sort()).toEqual([...TEMAS].sort());
    expect(TEMAS.filter(esDePro)).toHaveLength(7); // cinco, y Traslúcido con sus tres colores
    expect(leer("Yala/App/Views/Shared/UIHelpers.swift")).toContain("case .indigo, .rosa, .teal, .minimalist, .translucent: return true");
    expect(con({ temaDeLaApp: "constructor" }).temaDeLaApp).toBeNull();
    expect(con({ userName: "Ana" }).temaDeLaApp).toBeNull();
  });

  it("se lee encima de los botones y en las tarjetas de cada tema de Pro (4,5:1)", () => {
    const css = readFileSync(join(WEB, "src/client/styles.css"), "utf8");
    const vars = (sel: string) => Object.fromEntries([...css.slice(css.indexOf(sel), css.indexOf("}", css.indexOf(sel))).matchAll(/(--[\w-]+): ([^;]+);/g)].map((m) => [m[1]!, m[2]!]));
    const comun = vars(':root:is([data-tema="indigo"]');
    type C = [number, number, number];
    const rgb = (v: string): [...C, number] => {
      const r = /rgba\(([^)]+)\)/.exec(v);
      if (r) return r[1]!.split(",").map(Number) as [...C, number];
      return [1, 3, 5].map((i) => parseInt(v.slice(i, i + 2), 16)).concat(1) as [...C, number];
    };
    const sobre = (v: string, f: C): C => {
      const [r, gr, b, a] = rgb(v);
      return [r * a + f[0] * (1 - a), gr * a + f[1] * (1 - a), b * a + f[2] * (1 - a)];
    };
    const lum = (c: C) => c.map((x) => (x / 255 <= 0.03928 ? x / 255 / 12.92 : ((x / 255 + 0.055) / 1.055) ** 2.4)).reduce((s, x, i) => s + x * [0.2126, 0.7152, 0.0722][i]!, 0);
    const contraste = (a: C, b: C) => (Math.max(lum(a), lum(b)) + 0.05) / (Math.min(lum(a), lum(b)) + 0.05);
    for (const t of TEMAS.filter(esDePro)) {
      const v = { ...comun, ...vars(`:root[data-tema="${t}"]`) } as Record<string, string>;
      const arriba = /gradient\(180deg, (#\w{6})/.exec(v["--bg-velo"]!)?.[1];
      const [fondo, relleno] = [sobre(arriba ?? v["--bg"]!, [0, 0, 0]), sobre(v["--fill"]!, [0, 0, 0])];
      const tarjeta = sobre(v["--card"]!, fondo);
      expect(contraste(sobre(v["--on-fill"]!, relleno), relleno), `${t}: botón`).toBeGreaterThanOrEqual(4.5);
      for (const k of ["--ink", "--ink2"]) for (const f of [fondo, tarjeta]) expect(contraste(sobre(v[k]!, f), f), `${t}: ${k}`).toBeGreaterThanOrEqual(4.5);
      for (const f of [fondo, tarjeta]) expect(contraste(sobre(v["--acc"]!, f), f), `${t}: enlace`).toBeGreaterThanOrEqual(4.5);
    }
  });
});

describe("la letra del navegador (AJU-52)", () => {
  it("con la letra de fábrica todo mide lo mismo; con la letra al doble, el doble", () => {
    expect(letraRelativa(".a{font-size: 13px}", true)).toBe(".a{font-size: 0.8125rem}");
    expect(letraRelativa(".a{font: 700 28px/1.15 var(--letra)}", true)).toBe(".a{font: 700 1.75rem/1.15 var(--letra)}");
    expect(letraRelativa(".a{width: 13px; border: 1px solid}", true)).toBe(".a{width: 13px; border: 1px solid}");
  });
  it("los cortes de ancho siguen a la letra, en el CSS y en el código", () => {
    expect(letraRelativa("@media (max-width: 760px) {}", true)).toBe("@media (max-width: 47.5rem) {}");
    expect(letraRelativa('const X = "(min-width: 1121px)";', false)).toBe('const X = "(min-width: 70.0625rem)";');
    expect(letraRelativa("const tam = { fontSize: 13 };", false)).toBe("const tam = { fontSize: 13 };");
  });
  it("ninguna hoja de estilo se queda con letra en px, y `html` no fija la suya", () => {
    const hojas = readdirSync(join(WEB, "src/client"), { recursive: true, encoding: "utf8" }).filter((f) => f.endsWith(".css"));
    expect(hojas.length).toBeGreaterThan(40);
    for (const f of hojas) {
      const css = letraRelativa(readFileSync(join(WEB, "src/client", f), "utf8").replace(/\/\*[\s\S]*?\*\//g, ""), true);
      expect(css.match(/(?<![-\w])font(-size)?:[^;{}]*\dpx/g), f).toBeNull();
      expect(css, f).not.toMatch(/(^|[},]\s*)html[^{}]*\{[^}]*font(-size)?:/);
    }
    expect(readFileSync(join(WEB, "vite.config.ts"), "utf8")).toContain("letraDelNavegador()");
  });
});

describe("lo que faltaba en Personalización (AJU-18, AJU-41)", () => {
  it("se lee lo del iPhone y, sin nada guardado, lo de fábrica de la app", () => {
    const p = con({ averageLineMode: "2", voiceLanguage: "en", showWidgetHints: "false" });
    expect([p.promedio, p.idiomaDeVoz, p.ayudas]).toEqual([2, "en", false]);
    const f = con({ userName: "Ana" });
    expect([f.promedio, f.idiomaDeVoz, f.ayudas]).toEqual([1, "system", true]);
    expect(con({ averageLineMode: "9", voiceLanguage: "es-PE" })).toMatchObject({ promedio: 1, idiomaDeVoz: "system" });
  });
  it("los idiomas de voz son los de la app", () => {
    const swift = leer("Yala/Services/VoiceTranscriptionService.swift");
    const bloque = swift.slice(swift.indexOf("enum VoiceLanguage"), swift.indexOf("var id", swift.indexOf("enum VoiceLanguage")));
    expect([...bloque.matchAll(/case \w+ = "(\w+)"/g)].map((m) => m[1])).toEqual([...IDIOMAS_DE_VOZ]);
  });
  it("con inglés elegido, se dicta en inglés; con «Idioma de la app», en el de la página", () => {
    fijarPreferencias(con({ voiceLanguage: "en" }));
    expect(idiomaDeVoz()).toBe("en");
    fijarPreferencias(con({ voiceLanguage: "system" }));
    expect(idiomaDeVoz()).toBe("es");
  });
  it("cada cambio va con la clave y el texto de la app, y por su función", async () => {
    const cambios = { ...textoDePreferencia("promedio", 2), ...textoDePreferencia("idiomaDeVoz", "fr"), ...textoDePreferencia("ayudas", false), ...textoDeLaGota("grupos", false) };
    expect(cambios).toEqual({ averageLineMode: "2", voiceLanguage: "fr", showWidgetHints: "false", mascotaEnGrupos: "false" });
    for (const [k, v] of Object.entries(cambios)) expect(preferenciaValida(k, v), k).toBe(true);
    expect(preferenciaValida("voiceLanguage", "xx")).toBe(false);
    expect(preferenciaValida("temaDeLaApp", "rosa")).toBe(false); // el tema del iPhone no se cambia desde aquí
    const llamadas: string[] = [];
    const r = await guardarPreferencias({ cuerpo: { prefs: cambios }, reloj: { siguiente: () => "x" }, rpc: async (fn, a) => (llamadas.push(`${fn}:${String(a.p_key)}`), { ok: true, value: { applied: true } }) });
    expect(r.ok).toBe(true);
    expect(new Set(llamadas.map((l) => l.split(":")[0]))).toEqual(new Set(["web_set_look_pref"]));
  });
  it("sin web9_31 aplicada, lo demás se guarda y eso vuelve como pendiente", async () => {
    const r = await guardarPreferencias<"disabled">({ cuerpo: { prefs: { averageLineMode: "0", decimalPlaces: "1" } }, reloj: { siguiente: () => "x" }, rpc: async (fn) => (fn === "web_set_look_pref" ? { ok: false, error: "disabled" } : { ok: true, value: { applied: true } }) });
    expect(r).toEqual({ ok: true, body: { guardadas: ["decimalPlaces"], aplicadas: ["decimalPlaces"], sin_guardar: ["averageLineMode"] } });
  });
});

describe("la línea de promedio", () => {
  const dias = Array.from({ length: 14 }, (_, i) => `2027-01-${String(4 + i).padStart(2, "0")}`); // lunes 4 a domingo 17
  const o = { agrupacion: "dia" as const, dias, primerDia: 2 };
  it("una: la media de los días con gasto, de lado a lado", () => {
    const v = dias.map((_, i) => (i === 0 ? 10 : i === 7 ? 30 : 0));
    expect(promedioDeBarras(v, { ...o, modo: 1 })).toEqual([{ desde: 0, hasta: 13, valor: 20 }]);
  });
  it("por tramos: una por semana, desde el primer día elegido", () => {
    const v = dias.map((_, i) => (i < 7 ? 10 : 20));
    expect(promedioDeBarras(v, { ...o, modo: 2 })).toEqual([{ desde: 0, hasta: 6, valor: 10 }, { desde: 7, hasta: 13, valor: 20 }]);
    expect(promedioDeBarras(v, { ...o, modo: 2, primerDia: 1 }).map((x) => x.desde)).toEqual([0, 6, 13]);
  });
  it("con menos de seis meses, los tramos son uno; con seis, por trimestre", () => {
    const meses = (n: number) => Array.from({ length: n }, (_, i) => `2026-0${i + 1}-01`);
    expect(promedioDeBarras([1, 2, 3], { modo: 2, agrupacion: "mes", dias: meses(3), primerDia: 2 })).toEqual([{ desde: 0, hasta: 2, valor: 2 }]);
    expect(promedioDeBarras([1, 2, 3, 5, 5, 5], { modo: 2, agrupacion: "mes", dias: meses(6), primerDia: 2 })).toEqual([{ desde: 0, hasta: 2, valor: 2 }, { desde: 3, hasta: 5, valor: 5 }]);
  });
  it("ninguna, o un solo día con gasto: no sale", () => {
    expect(promedioDeBarras([5, 6], { ...o, modo: 0 })).toEqual([]);
    expect(promedioDeBarras([5, 0], { ...o, modo: 1 })).toEqual([]);
  });
  it("la del saldo es una también por tramos y no cuenta los días sin dato", () => {
    expect(promedioDelSaldo([null, 100, 300], 2)).toBe(200);
    expect(promedioDelSaldo([100, 300], 0)).toBeNull();
  });
});

describe("el perfil (AJU-34, AJU-35, AJU-36)", () => {
  const base = { nombre: "Ana", tipo: "simbolo", simbolo: "person.fill", emoji: null, color: null, tarjeta: null } as const;
  it("un nombre de 40 letras se queda en 30, como en la app, y así entra en la base", () => {
    const largo = "a".repeat(40);
    expect(letras(nombreHasta30(largo))).toBe(30);
    expect(textosDelPerfil({ ...base, nombre: largo }, "Usuario").userName).toBe("a".repeat(30));
    expect(preferenciaValida("userName", largo)).toBe(false);
    // Como cuenta la app: una familia es una letra.
    expect(letras(nombreHasta30("👨‍👩‍👧".repeat(31)))).toBe(30);
    expect(leer("Yala/App/Views/Profile/PersonalDetailsView.swift")).toContain("private let maxNameLength = 30");
  });
  it("vacío queda «Usuario», y al volver a abrirlo el campo sale vacío", () => {
    const t = textosDelPerfil({ ...base, nombre: "  " }, TEXTOS.es.nombreDeSerie);
    expect(t.userName).toBe("Usuario");
    expect(edicionDelPerfil(con(t).perfil, "Ana de Google").nombre).toBe("");
    for (const { code } of LANGS) expect(edicionDelPerfil({ ...con(t).perfil, nombre: TEXTOS[code].nombreDeSerie }, null).nombre, code).toBe("");
  });
  it("los 36 símbolos de la app, en su orden", () => {
    const swift = leer("Yala/App/Views/Profile/PerfilPersonalizacion/ProfileStyle.swift");
    const lista = (desde: string) => swift.slice(swift.indexOf(desde), swift.indexOf("]\n", swift.indexOf("[\n", swift.indexOf(desde)))).match(/"[a-z0-9.]+"/g)!.map((x) => x.slice(1, -1));
    expect([...PERFIL_SIMBOLOS]).toEqual([...lista("static let legacySymbols"), ...lista("static let symbols")]);
  });
  it("la foto se queda en este navegador, por persona, y al salir se borra", () => {
    const a = almacen();
    const url = "data:image/jpeg;base64,AAAA";
    guardarFoto(url, a, "ana");
    expect(fotoDelPerfil(a, "ana")).toBe(url);
    expect(fotoDelPerfil(a, "luis")).toBeNull();
    a.setItem("yala.foto.luis", "https://otra.example/foto.jpg");
    expect(fotoDelPerfil(a, "luis")).toBeNull();
    a.setItem("yala-web-tema", "claro");
    borrarFotos(a);
    expect([a.length, a.getItem("yala-web-tema")]).toEqual([1, "claro"]);
  });
  it("si el navegador no deja guardar, vale para esta visita", () => {
    guardarFoto("data:image/jpeg;base64,BBBB", null, "ana");
    expect(fotoDelPerfil(null, "ana")).toBe("data:image/jpeg;base64,BBBB");
    guardarFoto(null, null, "ana");
    expect(fotoDelPerfil(null, "ana")).toBeNull();
  });
});

describe("la Gota (AJU-38)", () => {
  it("apagada en Grupos en el iPhone, aquí tampoco sale en Grupos y sí en lo demás", () => {
    g.localStorage = almacen();
    fijarPreferencias(con({ mascotaEnGrupos: "false" }));
    expect([gotaVisible("grupos"), gotaVisible("vacios"), gotaVisible("presupuestos"), gotaVisible()]).toEqual([false, true, true, true]);
  });
  it("con el general apagado no sale en ningún sitio", () => {
    g.localStorage = almacen();
    fijarPreferencias(con({ mascotaVisible: "false" }));
    expect([gotaVisible("grupos"), gotaVisible()]).toEqual([false, false]);
  });
  it("lo que ya se había ocultado en este navegador sigue oculto, y al coincidir con la cuenta manda la cuenta", () => {
    const a = almacen();
    g.localStorage = a;
    a.setItem("yala-web-gota", "0");
    expect(gotaVisible()).toBe(false);
    guardarGotaVisible(true);
    expect(a.getItem("yala-web-gota")).toBeNull();
    fijarPreferencias(con({ mascotaVisible: "false" }));
    guardarGotaVisible(true); // la base aún no deja guardarlo: vale aquí
    expect([gotaVisible(), a.getItem("yala-web-gota")]).toEqual([true, "1"]);
  });
});

describe("la Gota, con dos personas en el mismo navegador", () => {
  it("lo que Ana apagó aquí no se le esconde a Luis, y Ana lo conserva", () => {
    const a = almacen();
    g.localStorage = a;
    a.setItem("yala-web-gota", "0"); // de antes de que fuera por persona
    fijarPersonaDeLaGota("ana");
    expect([gotaVisible(), a.getItem("yala-web-gota")]).toEqual([false, null]);
    fijarPersonaDeLaGota("luis");
    expect(gotaVisible()).toBe(true);
    fijarPersonaDeLaGota("ana");
    expect(gotaVisible()).toBe(false);
  });
});

describe("los nombres y las notas (AJU-32, AJU-40, AJU-42, AJU-43, AJU-49, AJU-50, AJU-51)", () => {
  const cliente = (f: string) => readFileSync(join(WEB, "src/client/app", f), "utf8");
  it.each(LANGS.map((l) => l.code))("en %s, los de la app", async (l: Lang) => {
    const [t, x] = [await loadLang(l), TEXTOS[l]];
    const app = (k: string) => deLaApp(l, k)?.replace(/\\"/g, '"');
    expect(t.app.sesiones).toBe(app("connectedBrowsers.title"));
    expect(x.registrosFavoritos).toBe(app("settings.lote23chico.favoriteRecords"));
    expect(x.exportarRegistros).toBe(app("l20d.settings.exportRecords"));
    expect(x.temas).toBe(app("settings.theme"));
    expect(x.recomendar).toBe(app("l15.recommend.row"));
    expect(x.variaciones).toBe(app("settings.showVariationsDescription"));
    expect(x.decimales).toBe(app("settings.decimalPlacesDescription"));
  });
  it("cada ajuste dice qué cambia, y la ayuda recomienda Yala", () => {
    const c = cliente("Configurar.tsx");
    for (const k of ["decimales", "formato", "variaciones", "periodo", "primerDia", "iconos", "ayudasNota", "promedioNota", "vozNota"]) expect(c, k).toContain(`nota={tx.${k}}`);
    expect(cliente("ajustes/Listas.tsx")).toContain("<Recomendar />");
  });
  it("«Iconos coloridos» apagado quita el color, como dice su nota", () => {
    expect(estiloDePreferencias({ ...prefs(), iconosDeColor: false })).toContain(".aj-sq,.tic{");
    expect(estiloDePreferencias({ ...prefs(), iconosDeColor: true })).not.toContain(".aj-sq");
  });
  it("ya no manda al iPhone para lo que se hace aquí", () => {
    const todo = JSON.stringify(ES);
    for (const x of ["Elegir en el iPhone", "usa tu iPhone.\",\"soloIgual", "Desarchívalo en tu iPhone", "Créalas en tu iPhone", "Créalos en tu iPhone", "Para filtrar por cuenta o etiqueta"]) expect(todo).not.toContain(x);
    expect(ES.app.configurarNota).toBe("Yala Pro se cambia en tu iPhone.");
  });
  it("en español, «monto» y «moneda»", () => {
    const textos = (n: unknown): string[] => (typeof n === "string" ? [n] : typeof n === "function" ? [String((n as (...a: unknown[]) => unknown)(2, "X"))] : n && typeof n === "object" ? Object.values(n).flatMap(textos) : []);
    for (const x of [...textos(ES), ...textos(COMUN.es), ...textos(COMUN["es-AR"])]) expect(x).not.toMatch(/\b(importes?|divisas?)\b/i);
    expect([ES.app.importe, ES.grp.divisaCampo, ES.grp.apuntarPago]).toEqual(["Monto", "Moneda", "Registrar pago"]);
  });
});
