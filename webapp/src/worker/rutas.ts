/**
 * Las rutas de LECTURA de la web (`GET /api/*`), en un solo sitio. `app.ts` mira aquí después de las suyas.
 *
 * Para añadir una lectura: escribe el cálculo en `lecturas/<área>.ts` y añade UNA línea al final de `RUTAS`. No hay que
 * tocar `app.ts`: la sesión, el límite de peticiones, el 401, el 409 de «solo Grupos», los errores y las cabeceras ya
 * están puestos para todas. Lo que escribe (`POST`) y Grupos, que va por el gateway, siguen en `app.ts`.
 *
 * `completa`: solo para cuentas con la nube completa; una cuenta «solo Grupos» recibe 409 `solo_grupos`.
 * `viva`: cualquier cuenta con la sesión abierta.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { categorias, pagos, panel, presupuestos } from "./data";
import { queuedWebDrafts } from "./drafts";
import type { Env } from "./env";
import { archivados, contarArchivados, contarPendientes, limiteDe, pendientes as leerPendientes, TOPE_ARCHIVADOS } from "./lecturas/bandeja";
import { repetidosDeGrupo } from "./lecturas/bandejaRepetidos";
import { cifraDeCuentas } from "./lecturas/cifraGrande";
import { cuentas, detalleDeCuenta } from "./lecturas/cuentas";
import { cuentaEditable } from "./escrituraCatalogos";
import { tasaDelDia } from "./escrituraMovimientos";
import { planificacionEditable } from "./escrituraPlanificacion";
import { catalogos } from "./lecturas/catalogos";
import { comparativa } from "./lecturas/comparativa";
import { cuotas, soloVentas } from "./lecturas/cuotas";
import { cambio } from "./lecturas/cambio";
import { divisas, serieDivisas } from "./lecturas/divisas";
import { disponibleParaMetas, metas } from "./lecturas/metas";
import { candidatosDePago, detalleDePago, pagosDelMes } from "./lecturas/pagos";
import { pagosRepetidos } from "./lecturas/repetidos";
import { limitesDelPlan } from "./limitesDelPlan";
import { ofertaVigente, plan } from "./lecturas/plan";
import { estadisticas } from "./lecturas/estadisticas";
import { saludFinanciera } from "./lecturas/saludFinanciera";
import { mejorasDeSalud } from "./lecturas/saludMejoras";
import { flujo } from "./lecturas/sankey";
import { flujoDeCaja } from "./lecturas/flujo";
import { lineaDelFlujo } from "./lecturas/flujoLinea";
import { calculo as calculoDeLinea, opciones as opcionesDelFlujo, propuesta as propuestaDelFlujo } from "./lecturas/flujoPlan";
import type { LectorDePrestamos } from "./lecturas/flujoPrestamos";
import { permisosDeIA } from "./lecturas/permisosIA";
import { preferencias } from "./lecturas/preferencias";
import { gastoDelMes } from "./lecturas/panel";
import { detalleDePresupuesto } from "./lecturas/presupuestos";
import { gastadoDelPeriodo, propuestasDePresupuesto } from "./lecturas/presupuestosAsistente";
import { tendencias } from "./lecturas/tendencias";
import { historiaDeTendencias } from "./lecturas/historiaDeTendencias";
import { proyeccion } from "./lecturas/proyeccion";
import { opcionesRegistros, registros, repetidos, resumenRegistros, seleccionables, ultimosRegistros } from "./lecturas/registros";

/** Lo que una ruta de lectura recibe: siempre de la persona de la sesión. */
export interface Lectura {
  /** El lector de la nube, con el token de solo lectura. */
  lector: ToolContext;
  /** Los parámetros de la dirección, sin validar. Uno malo se contesta con `InvalidInputError` (400). */
  q: URLSearchParams;
  env: Env;
  /** El id de la persona. */
  sub: string;
  nowMs: number;
  /** Los préstamos con personas, por el gateway de Grupos. Sin su binding, `undefined`. */
  prestamos?: LectorDePrestamos;
}

export interface RutaDeLectura {
  alcance: "completa" | "viva";
  leer: (l: Lectura) => Promise<unknown>;
}

const completa = (leer: RutaDeLectura["leer"]): RutaDeLectura => ({ alcance: "completa", leer });


/**
 * Lo pendiente en la Bandeja del iPhone y lo enviado que aún no recogió. `total`: cuántos pendientes hay, aunque la lista
 * traiga menos (`?limite=`), y `hayMas`, si faltan por leer. `archivados`: cuántos, para el número de su filtro.
 */
async function bandejaConTope({ lector, env, sub, nowMs, q }: Lectura) {
  const limite = limiteDe(q);
  const [{ pendientes, preguntas, conGrupos, sePuedeDevolver, conNumero }, enviados, archivados] = await Promise.all([
    leerPendientes(lector, limite),
    queuedWebDrafts(env, sub, nowMs),
    contarArchivados(lector),
  ]);
  // Solo se cuentan si la tanda salió llena. Sin poder contar, lo prudente es decir que puede haber más.
  const llena = pendientes.length >= limite;
  const contados = llena ? await contarPendientes(lector) : pendientes.length;
  const hayMas = llena && (contados === null || contados > pendientes.length);
  return { pendientes, preguntas, conGrupos, sePuedeDevolver, conNumero, enviados, hayMas, limite, total: Math.max(contados ?? 0, pendientes.length), archivados };
}

const RUTAS = new Map<string, RutaDeLectura>([
  ["/api/panel", completa((l) => panel(l.lector))],
  ["/api/registros", completa((l) => registros(l.lector, l.q))],
  ["/api/categorias", completa((l) => categorias(l.lector))],
  ["/api/bandeja", completa(bandejaConTope)],
  ["/api/estadisticas", completa((l) => estadisticas(l.lector, l.q))],
  ["/api/pagos", completa((l) => pagos(l.lector))],
  ["/api/pagos/mes", completa((l) => pagosDelMes(l.lector, l.q))],
  ["/api/pagos/repetidos", completa((l) => pagosRepetidos(l.lector))],
  ["/api/pagos/detalle", completa((l) => detalleDePago(l.lector, l.q))],
  ["/api/pagos/candidatos", completa((l) => candidatosDePago(l.lector, l.q))],
  ["/api/presupuestos", completa((l) => presupuestos(l.lector, l.q))],
  ["/api/presupuestos/detalle", completa((l) => detalleDePresupuesto(l.lector, l.q))],
  ["/api/presupuestos/gastado", completa((l) => gastadoDelPeriodo(l.lector, l.q))],
  ["/api/presupuestos/para-ti", completa((l) => propuestasDePresupuesto(l))],
  ["/api/registros/resumen", completa((l) => resumenRegistros(l.lector, l.q))],
  ["/api/registros/seleccion", completa((l) => seleccionables(l.lector, l.q))],
  ["/api/registros/repetidos", completa((l) => repetidos(l.lector, l.q))],
  ["/api/registros/filtros", completa((l) => opcionesRegistros(l.lector))],
  ["/api/cuotas", completa((l) => cuotas(l.lector))],
  // Para «Por cobrar · ventas» de Planificados: sin las compras ni los préstamos.
  ["/api/ventas", completa(async (l) => ({ ventas: await soloVentas(l.lector) }))],
  ["/api/metas", completa((l) => metas(l.lector))],
  ["/api/metas/disponible", completa((l) => disponibleParaMetas(l.lector))],
  ["/api/cuentas", completa((l) => cuentas(l.lector, l.q))],
  // PANEL-14: «Tu saldo» y «Tu dinero» de hoy o al cierre de un período, para Estadísticas y Registros.
  ["/api/cuentas/cifra", completa((l) => cifraDeCuentas(l.lector, l.q))],
  ["/api/cuentas/detalle", completa((l) => detalleDeCuenta(l.lector, l.q))],
  ["/api/cuentas/editable", completa((l) => cuentaEditable(l.lector, l.q))],
  ["/api/planificacion/editable", completa((l) => planificacionEditable(l.lector, l.q))],
  ["/api/preferencias", completa((l) => preferencias(l.lector))],
  ["/api/ia/permisos", completa((l) => permisosDeIA(l.lector))],
  ["/api/estadisticas/tendencias", completa((l) => tendencias(l.lector, l.q))],
  ["/api/estadisticas/tendencias/historia", completa((l) => historiaDeTendencias(l.lector, l.q))],
  ["/api/estadisticas/proyeccion", completa((l) => proyeccion(l.lector, l.q, l.prestamos))],
  ["/api/estadisticas/flujo", completa((l) => flujo(l.lector, l.q))],
  ["/api/bandeja/repetidos", completa((l) => repetidosDeGrupo(l.lector))],
  ["/api/bandeja/archivados", completa((l) => archivados(l.lector, limiteDe(l.q, TOPE_ARCHIVADOS)))],
  ["/api/panel/ultimos", completa((l) => ultimosRegistros(l.lector, l.q))],
  ["/api/panel/gasto-del-mes", completa((l) => gastoDelMes(l.lector, l.q))],
  ["/api/ajustes/catalogos", completa((l) => catalogos(l.lector))],
  ["/api/reportes/comparativa", completa((l) => comparativa(l.lector, l.q))],
  ["/api/flujo-de-caja", completa((l) => flujoDeCaja(l.lector, l.prestamos))],
  ["/api/flujo-de-caja/propuesta", completa((l) => propuestaDelFlujo(l.lector))],
  ["/api/flujo-de-caja/opciones", completa((l) => opcionesDelFlujo(l.lector))],
  ["/api/flujo-de-caja/calculo", completa((l) => calculoDeLinea(l.lector, l.q))],
  ["/api/flujo-de-caja/linea", completa((l) => lineaDelFlujo(l.lector, l.q))],
  ["/api/salud-financiera", completa((l) => saludFinanciera(l.lector, l.q))],
  ["/api/salud-financiera/mejoras", completa((l) => mejorasDeSalud(l.lector, l.q))],
  ["/api/divisas", completa((l) => divisas(l.lector))],
  ["/api/divisas/serie", completa((l) => serieDivisas(l.lector, l.q))],
  ["/api/divisas/cambio", completa((l) => cambio(l.lector, l.q))],
  ["/api/tasa", completa((l) => tasaDelDia(l.lector, l.q, l.nowMs))],
  // Yala Pro: de la D1, no de la nube; también para una cuenta «solo Grupos».
  ["/api/ajustes/plan", { alcance: "viva", leer: (l) => plan(l.env.DRAFTS_DB, l.sub, l.nowMs) }],
  // YAL-860: las cuentas y los presupuestos que cuentan para el plan gratis, y la oferta de Pro de hoy con su fecha.
  ["/api/plan/limites", completa((l) => limitesDelPlan(l))],
  ["/api/plan/oferta", { alcance: "viva", leer: (l) => ofertaVigente(l) }],
]);

export function rutaDeLectura(path: string): RutaDeLectura | undefined {
  return RUTAS.get(path);
}
