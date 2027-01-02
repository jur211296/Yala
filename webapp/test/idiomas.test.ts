/**
 * Los 16 idiomas de la web (lote 2b).
 *
 * 1. Cada idioma carga y trae TODAS las claves del español, sin textos vacíos.
 * 2. Ninguno usa un nombre de sitio retirado por la decisión 51 de 2.3. Las listas son las de
 *    `YalaTests/DosNombresDeSitioTests.swift` (red 2 en los 16, red 3 con la expresión del español). Si esa prueba
 *    cambia sus listas, cámbialas aquí también.
 * 3. Un idioma que no es español no deja frases en español sin traducir (una palabra suelta puede coincidir; los textos
 *    que no cambian entre idiomas se nombran).
 *    Lo mismo vale para los textos por área (`src/client/i18n/areas/*.ts`, desde el 16-dic-2026): la carpeta se recorre
 *    entera, así que un área nueva no tiene que apuntarse aquí.
 * 4. El navegador elige bien: `es-PE` → es, `pt` → pt-BR, `en-AU` → en-GB, `zh-TW` → zh-Hans, `ko` → nada.
 */
import { readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { LANGS, loadLang, matchLang, type Lang, type Texts } from "../src/client/i18n";
import { ES } from "../src/client/i18n/es";

/** Todos los textos de un diccionario, con las funciones llamadas con valores de muestra. */
function strings(node: unknown, path = ""): [string, string][] {
  if (typeof node === "string") return [[path, node]];
  if (typeof node === "function") {
    const fn = node as (...a: unknown[]) => unknown;
    const out: [string, string][] = [];
    for (const args of [[1, "X"], [2, "X"], [7, "X"], ["X", "Y"]]) {
      let v: unknown;
      try {
        v = fn(...args);
      } catch {
        continue;
      }
      if (typeof v === "string") out.push([`${path}(${args.join(",")})`, v]);
    }
    return out;
  }
  if (node && typeof node === "object") {
    return Object.entries(node as Record<string, unknown>).flatMap(([k, v]) => strings(v, path ? `${path}.${k}` : k));
  }
  return [];
}

function keys(node: unknown, path = ""): string[] {
  if (node && typeof node === "object" && typeof node !== "function") {
    return Object.entries(node as Record<string, unknown>).flatMap(([k, v]) => keys(v, path ? `${path}.${k}` : k));
  }
  return [path];
}

const RETIRED: Record<string, string[]> = {
  es: ["iCloud privado", "Tu cuenta en la nube", "Activar la nube", "Migrar a la nube"],
  en: ["Private iCloud", "Your cloud account", "Turn on the cloud", "Move to the cloud"],
  de: ["Privates iCloud", "Dein Cloud-Konto", "Cloud aktivieren", "In die Cloud wechseln"],
  fr: ["iCloud privé", "Ton compte cloud", "Activer le cloud", "Passer au cloud"],
  it: ["iCloud privato", "Il tuo account nel cloud", "Attiva il cloud", "Passa al cloud"],
  ja: ["プライベート iCloud", "クラウドアカウント", "クラウドを有効化", "クラウドへ移行"],
  nl: ["Privé-iCloud", "Je cloud-account", "Cloud inschakelen", "Overstappen naar de cloud"],
  pl: ["Prywatny iCloud", "Twoje konto w chmurze", "Włącz chmurę", "Przenieś do chmury"],
  "pt-BR": ["iCloud privado", "Sua conta na nuvem", "Ativar a nuvem", "Migrar para a nuvem"],
  "pt-PT": ["iCloud privado", "A tua conta na nuvem", "Ativar a nuvem", "Migrar para a nuvem"],
  "zh-Hans": ["私有 iCloud", "你的云端账户", "启用云端", "迁移到云端"],
};

function retiredListOf(l: Lang): string[] {
  if (l.startsWith("es")) return RETIRED.es!;
  if (l.startsWith("en")) return RETIRED.en!;
  if (l === "pt") return RETIRED["pt-BR"]!;
  return RETIRED[l]!;
}

/** La red 3 de `DosNombresDeSitioTests`, tal cual. */
const SPANISH_FORBIDDEN =
  /iCloud privado|modo privado|modo nube|nube de Yala|cuenta (en|de) la nube|cuenta Yala en la nube|\bmigr(ar|aría)\b|activar la nube|(sigue|sigues|seguir|seguirás) (usando )?(en )?la nube|desvincular tu cuenta/i;

/**
 * Textos que pueden quedar iguales que en español en cualquier idioma: nombres propios, siglas, símbolos y los textos
 * de prueba. Se comparan por su ruta.
 */
const SAME_AS_SPANISH = new Set([
  // Iguales en portugués en la app (`devolucion.buscador.para.*`, `devolucion.filtros.*` y `search.resultsCount`); `rangoX`, también en italiano (YAL-930).
  "paraMonto",
  "paraNombre",
  "verUno",
  "verVarios",
  "desdeX",
  "rangoX",
  "menorX",
  "resultados",
  // Igual en portugués en la app: `saludDetalle.budgets.seeAll` (YAL-893).
  "bVerTodos",
  // Igual en portugués en la app: `setup.deck.step.record` (YAL-882).
  "pasoRegistro",
  // Igual en portugués en la app: `scheduled.editor.logo.autoNamed` (YAL-872).
  "automaticoDe",
  // Iguales en portugués en la app: `budgets.period.typeLabel`, `presupuestosIA.ajustes.inteligentes`, `settings.budgetsFavoritesReorder`
  // y `presupuestosIA.paraTi.ajustarN` (YAL-870).
  "tipoDePeriodo",
  // Iguales en la app: `cardDesign.color.swatch` en inglés y portugués (YAL-869).
  "diseno.colorN",
  // Iguales en portugués (`cardDesign.chip` y `cardDesign.lastFour.title`; YAL-869).
  "diseno.chip",
  "diseno.ultimos4",
  // «Oro rosa» es igual en italiano (`cardDesign.template.roseGold`; YAL-869).
  "diseno.plantilla.roseGold",
  // Iguales en portugués de Portugal: `metas.detail.delete` («Eliminar meta») y su aviso (YAL-871).
  "form.borrar",
  "form.borrada",
  "inteligentes.titulo",
  "favoritos.orden",
  "paraTi.ajustar",
  // «gratis» se dice igual en alemán, italiano y neerlandés («Qué incluye Yala Pro»).
  "filaDeTabla",
  // La marca, igual en los idiomas que dicen «IA».
  "gIA",
  // «A mano» se escribe igual en italiano.
  "aMano",
  // «Usar S/ 650» es igual en portugués (`presupuestosIA.tarjeta.usar` de pt-BR y pt-PT).
  "usarMonto",
  // Iguales en portugués en la app: `records.duplicates.menuTitle`, `records.l8b.duplicates.groups` y `.groupSize`, y
  // `groups.detail.openGroup`, `records.l8b.bulk.title` y `.apply` (YAL-849).
  "identificar",
  "enGrupos",
  "iguales",
  "abrirGrupo",
  // «Total en %@» es igual en francés (`flujoDetalleLinea.others.total`).
  "otros.total",
  // «Solo %@» es igual en italiano (`flujoCambiarLimite.scope.only`).
  "calculo.soloMes",
  // Iguales en portugués (`flujoDetalleLinea.others.scheduled` y `metas.cashflow.line`).
  "otros.programado",
  "metas.para",
  "editarN",
  "aplicar",
  "app.beta",
  "app.ia",
  "app.origen.applePay",
  "app.origen.siri",
  "app.origen.web",
  "app.descripcionPh",
  "app.panel",
  // Los temas de la app: «Liquid Glass» no se traduce y «Rosa», «Teal», «Indigo» coinciden en varios idiomas (YAL-883).
  "liquid",
  "rosa",
  "teal",
  "indigo",
  // «Navegadores conectados», igual en portugués en la app (`connectedBrowsers.title`; YAL-883).
  "app.sesiones",
  // Iguales en portugués en la app: `settings.lote23chico.favoriteRecords` y `l20d.settings.exportRecords` (YAL-883).
  "registrosFavoritos",
  "exportarRegistros",
  // «1 gratis» es la insignia de la app (`conciliador.entry.badge.gift`) también en alemán, italiano y neerlandés (YAL-602).
  "regaloTag",
  // «Saldo inicial» es igual en portugués (YAL-596).
  "form.saldoInicial",
  "saldoInicial",
  // Iguales en portugués de Portugal en la app (`group.delete` y el saldo inicial de un grupo; YAL-878).
  "eliminarGrupo",
  "grupoEliminado",
  "saldoGuardado",
  "saldoEliminado",
  // «Editar perfil» es igual en portugués (`profile.edit` de la app en pt-BR y pt-PT).
  "editarPerfil",
  // En portugués, iguales en la app: `bandejaUnir.planned.*.estimate` y `scheduled.view.record` (YAL-821).
  "estimado",
  "antesEstimado",
  "verRegistro",
  // Iguales en portugués en la app (`bankEmail.copyCode` y `notifications.lunchTime.name` de pt-BR y pt-PT; paridad 8/9).
  "correo.copiarCodigo",
  "alertas.tipo.lunchTime",
  // «Saldo inicial» es igual en portugués (`account.initialBalance` de pt-BR y pt-PT; paridad 9/9).
  "saldo",
  // «Mostrar a Yala IA» es igual en portugués (`mascotavacios.ajustes.mostrar` de pt-BR y pt-PT).
  "mostrarGota",
  // «Por etiqueta» es igual en portugués: la app dice «Etiquetas» en pt-BR y pt-PT.
  "porEtiqueta",
  // «Una parte» es igual en italiano (`groups.saldar23.scopePart` de la app).
  "unaParte",
  // «Ajuste de saldo», «Saldo de partida» y «registros» son iguales en portugués (`account.adjustmentNote`, `account.balanceEdit.initialChange` y
  // `account.removal.recordCount` de pt-BR; YAL-847).
  "corregir.notaDelAjuste",
  "corregir.partidaCambio",
  "eliminar.registros",
  // «Eliminar etiqueta» es igual en portugués de Portugal (`tag.delete` de pt-PT; YAL-848).
  "eliminar.etiqueta.titulo",
  // «Duplicar registro» es igual en portugués de Brasil (YAL-850).
  "duplicarTitulo",
  // «Próximo: …», «Saltaste …» y «Saltar …» son iguales en portugués (`scheduled.l10.next.header`, `.detail.monthSkipped` y
  // `.action.skipNamedMonth` de pt-PT; YAL-851).
  "proximo",
  "mesSaltado",
  "saltarMes",
  // «Últimos 6 meses», «Registros de …» y «… · próximo: …» son iguales en portugués, y «Gastaste … de …», en el de Portugal (`flujoDetalleLinea.history.title`,
  // `.records.title`, `.pay.next` y `.closed.expense`; YAL-862).
  "seisMeses",
  "registros",
  "pago.proximo",
  "cerrado.gasto",
  // Una marca con su monto es igual en todos (`comoPedir24.anotar.good.4.text`; YAL-861).
  "anotarBien.3.texto",
  // «Exportar 7 registros» es igual en portugués de Brasil (`l20d.export.exportCount`; YAL-865).
  "exportarN",
  // «Excel o CSV» es igual en italiano (`importar24.choose.table`; YAL-865).
  "tabla",
  // «Foto 2» es igual en portugués, italiano y neerlandés (YAL-867).
  "fotoN",
  // Portugués, con las palabras de la app («Marcar todos», «Incluir X», «Foto 2 de 4», «Página 1 de…»).
  "paginaN",
  "marcarTodos",
  "incluir",
  "leyendoFoto",
  // «Para guardar, falta X» y «Guardar X» son iguales en portugués de Portugal.
  "paraGuardarFalta",
  "guardarCon",
  "guardarMarcados",
  // «3 semanas» y «3 meses» son iguales en portugués (`stats.trends.insight.durationWeeks` y `durationMonths`; YAL-874).
  "semanas",
  "meses",
  // «Por grupo» es igual en portugués (`compartido.detail.stats.byGroup`; YAL-880).
  "porGrupo",
  // «Restante: S/ 10.00» es igual en portugués (`groups.expense.remainingAmount`; YAL-902).
  "restante",
  // «Compra completa», «Ajustar …» y «Ajuste de saldo» son iguales en portugués (`conciliadorTarjeta.purchases.whole`,
  // `conciliador.done.adjust` y `account.adjustmentNote`; YAL-868).
  "compraCompleta",
  "ajustar",
  "ajusteRegistro",
  // «Avisos inteligentes» es igual en portugués (`presupuestosIA.ajustes.inteligentes`) y «Claude, ChatGPT o Grok», en italiano (YAL-884).
  "inteligentes",
  "cuales",
]);

const ALL: Lang[] = LANGS.map((l) => l.code);

/** Las frases que un idioma dejó iguales que el español. Una palabra suelta puede coincidir de verdad («Nota», «Saldo»). */
function sinTraducir(tx: unknown, base: unknown): [string, string][] {
  const es = new Map(strings(base));
  return strings(tx).filter(([k, v]) => !SAME_AS_SPANISH.has(k.replace(/\(.*\)$/, "")) && es.get(k) === v && /[a-záéíóúñ]{4,}/i.test(v) && /\s/.test(v.trim()));
}

/** Los textos retirados que usa un diccionario (decisión 51). */
function retirados(l: Lang, tx: unknown): [string, string][] {
  const old = retiredListOf(l).map((s) => s.toLocaleLowerCase());
  return strings(tx).filter(([, v]) => old.some((o) => v.toLocaleLowerCase().includes(o)) || (l.startsWith("es") && SPANISH_FORBIDDEN.test(v)));
}

const CARPETA = new URL("../src/client/i18n/areas/", import.meta.url);
const AREAS = readdirSync(CARPETA).filter((f) => f.endsWith(".ts"));
async function area(f: string): Promise<Record<Lang, unknown>> {
  const m = (await import(/* @vite-ignore */ new URL(f, CARPETA).href)) as { TEXTOS?: Record<Lang, unknown> };
  if (!m.TEXTOS) throw new Error(`${f}: un área exporta sus 16 idiomas como TEXTOS`);
  return m.TEXTOS;
}

describe("los 16 idiomas de Yala web", () => {
  it("son los 16 de la app", () => {
    expect(ALL.sort()).toEqual(["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR", "pt-PT", "zh-Hans"]);
  });

  it.each(ALL)("%s trae todas las claves del español y ningún texto vacío", async (l) => {
    const tx: Texts = await loadLang(l);
    expect(keys(tx).sort()).toEqual(keys(ES).sort());
    const empty = strings(tx).filter(([, v]) => v.trim() === "");
    expect(empty).toEqual([]);
  });

  it.each(ALL)("%s no usa los nombres de sitio retirados por la decisión 51", async (l) => {
    const tx = await loadLang(l);
    expect(retirados(l, tx)).toEqual([]);
  });

  it.each(ALL.filter((l) => !l.startsWith("es")))("%s no deja textos en español sin traducir", async (l) => {
    const tx = await loadLang(l);
    expect(sinTraducir(tx, ES)).toEqual([]);
  });

  it("el navegador elige el idioma como iOS", () => {
    expect(matchLang("es-PE")).toBe("es");
    expect(matchLang("es-419")).toBe("es-419");
    expect(matchLang("es-AR")).toBe("es-AR");
    expect(matchLang("es-ES")).toBe("es-ES");
    expect(matchLang("es-MX")).toBe("es");
    expect(matchLang("en-US")).toBe("en");
    expect(matchLang("en-AU")).toBe("en-GB");
    expect(matchLang("en_GB")).toBe("en-GB");
    expect(matchLang("pt")).toBe("pt-BR");
    expect(matchLang("pt-PT")).toBe("pt-PT");
    expect(matchLang("zh-TW")).toBe("zh-Hans");
    expect(matchLang("zh-Hans-CN")).toBe("zh-Hans");
    expect(matchLang("de-AT")).toBe("de");
    expect(matchLang("ko-KR")).toBeNull();
  });

  it("las variantes cambian de verdad algo de su base", async () => {
    const [es, ar, esp, en, gb] = await Promise.all([loadLang("es"), loadLang("es-AR"), loadLang("es-ES"), loadLang("en"), loadLang("en-GB")]);
    const diff = (a: Texts, b: Texts) => {
      const mb = new Map(strings(b));
      return strings(a).filter(([k, v]) => mb.get(k) !== v).length;
    };
    expect(diff(ar, es)).toBeGreaterThan(10);
    expect(diff(esp, es)).toBeGreaterThan(5);
    expect(diff(gb, en)).toBeGreaterThan(0);
  });
});

describe("los textos por área", () => {
  it("hay al menos el común", () => {
    expect(AREAS).toContain("comun.ts");
  });

  it.each(AREAS)("%s: los 16 idiomas, con las mismas claves, sin vacíos, sin nombres retirados y sin español suelto", async (f) => {
    const textos = await area(f);
    expect(Object.keys(textos).sort()).toEqual([...ALL].sort());
    for (const l of ALL) {
      expect(keys(textos[l]).sort(), l).toEqual(keys(textos.es).sort());
      expect(strings(textos[l]).filter(([, v]) => v.trim() === ""), l).toEqual([]);
      expect(retirados(l, textos[l]), l).toEqual([]);
      if (!l.startsWith("es")) expect(sinTraducir(textos[l], textos.es), l).toEqual([]);
    }
  });
});
