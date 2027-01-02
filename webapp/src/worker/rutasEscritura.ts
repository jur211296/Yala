/**
 * Las rutas de ESCRITURA directa en la nube personal (`POST /api/…`), en un solo sitio. `app.ts` mira aquí después de sus
 * propios POST, igual que mira en `rutas.ts` para las lecturas.
 *
 * Para añadir una escritura (partes 2 a 5 de la escritura directa): escribe el manejador en su fichero y añade UNA línea a
 * `RUTAS_DE_ESCRITURA`. No hay que tocar `app.ts`: la sesión viva, la cuenta completa (una «solo Grupos» recibe 409
 * `solo_grupos`), el `Origin`, el cuerpo JSON (400 `entrada` si no lo es), la renovación del token de antes de web3_02 y
 * su guardado, los errores y las cabeceras ya están puestos para todas.
 *
 * Un manejador recibe el cuerpo SIN validar: lo valida él (y la base lo vuelve a validar), empaqueta con `empaquetar`,
 * pide su HLC a `reloj` y llama a `rpc`. Devuelve lo que la página debe ver; los errores de la base los traduce
 * `respuestaDeError`.
 *
 * Mientras Dan no aplique `web6_01_escritura_personal.sql`, PostgREST no encuentra las funciones y toda escritura
 * responde 409 `escritura_apagada`: ése es el interruptor.
 */
import type { ToolContext } from "../../../shared-core/src/toolCore";
import type { WebGroupRows } from "./groups";
import type { WebExactExpenseInput, WebWriteResult } from "./groupsWrite";
import type { Env } from "./env";
import type { EscrituraError, EscrituraResult, RelojHlc, WebRpc } from "./escrituraPersonal";
import { APROBAR_BORRADOR, DESCARTAR_BORRADOR, EDITAR_BORRADOR, GUARDAR_DIGITOS } from "./escrituraBandeja";
import { COMPLETAR_DE_GRUPO, ENLAZAR_DE_GRUPO, LLEVAR_A_GRUPO, MONTO_DE_GRUPO, OPCIONES_DE_GRUPO } from "./escrituraBandejaGrupos";
import { TRANSFERIR_BORRADOR } from "./escrituraBandejaTransferencia";
import { DEVOLVER_BORRADOR, ELIMINAR_BORRADOR, ES_ESE_PAGO, SEPARAR_BORRADOR, UNIR_BORRADORES } from "./escrituraBandejaUnion";
import { ARCHIVAR_CUENTA, GUARDAR_CATEGORIA, GUARDAR_CUENTA, GUARDAR_ETIQUETA, GUARDAR_SUBCATEGORIA } from "./escrituraCatalogos";
import { CAMBIAR_MONEDA, CONTENIDO_DE_CUENTA, CORREGIR_SALDO, ELIMINAR_CUENTA, VER_CAMBIO_DE_MONEDA, VER_ELIMINACION } from "./escrituraCuentas";
import { ELIMINAR_CATEGORIA, ELIMINAR_ETIQUETA, VER_ELIMINACION_CATEGORIA, VER_ELIMINACION_ETIQUETA } from "./escrituraEliminarCatalogos";
import { BORRAR_MOVIMIENTO, CREAR_MOVIMIENTO, EDITAR_MOVIMIENTO, VER_DEVOLUCIONES } from "./escrituraMovimientos";
import { MOVER_SIN_CUENTA, VER_SIN_CUENTA } from "./escrituraSinCuenta";
import { BORRAR_VARIOS, DESHACER_VARIOS, EDITAR_VARIOS, VER_VARIOS } from "./escrituraVarios";
import { PARTIR, VER_PARTIR } from "./partirTuParte";
import { RECURRENTE_DESDE_REGISTRO, VER_RECURRENTE, VINCULAR_A_PAGO } from "./recurrente";
import { CONFIRMAR_IMPORTACION, PREVISUALIZAR_IMPORTACION } from "./importar";
import { ANALIZAR_CONCILIACION, APLICAR_CONCILIACION, USAR_CONCILIACION } from "./conciliador";
import { ASOCIAR_PAGO, DESHACER_PAGO, PAGAR, SALTAR_FECHA, SOLTAR_PAGO } from "./escrituraPagos";
import { APUNTAR_EN_GRUPO } from "./escrituraPagosDeGrupo";
import { SUBIR_FOTO } from "./logoDePago";
import { GUARDAR_DIVISAS } from "./escrituraDivisas";
import { RUTAS_DEL_FLUJO } from "./escrituraFlujo";
import { ADELANTAR_CUOTAS, CERRAR_CUOTAS, GUARDAR_CUOTAS } from "./escrituraCuotas";
import { DEVOLVER_SALDO_EN_CUOTAS, GUARDAR_SALDO_EN_CUOTAS } from "./escrituraSaldoEnCuotas";
import { BORRAR_PRESTAMO, GUARDAR_PRESTAMO, TERMINAR_PRESTAMO } from "./escrituraPrestamos";
import { RUTAS_DE_TARJETAS } from "./escrituraTarjetas";
import { BORRAR_VENTA, COBRAR_VENTA, GUARDAR_VENTA } from "./escrituraVentas";
import { BORRAR_FAVORITO, GUARDAR_FAVORITO, LISTAR_FAVORITOS } from "./escrituraFavoritos";
import { GUARDAR_PERMISO_IA } from "./escrituraPermisoIA";
import { DINERO_DE_PERSONA } from "./escrituraPrestamosPersona";
import { guardarPreferencias } from "./lecturas/preferencias";
import { BORRAR_ALERTA, GUARDAR_ALERTA, LISTAR_ALERTAS } from "./escrituraAlertas";
import { ACTIVAR_CORREO, ESTADO_CORREO, GUARDAR_REGLAS, type ClienteCorreo } from "./correoBanco";
import { LISTAR_IA, QUITAR_IA, type ClienteConexiones } from "./iaConectadas";
import { CONSERVAR } from "./limitesDelPlan";
import { ACTIVAR_ALTA, COMPLETAR_ALTA } from "./onboarding";
import { REGISTRAR_INTERES, SALIO_DE_META, TASA_DE_CUENTA, USAR_META } from "./escrituraMetas";
import {
  BORRAR_META,
  BORRAR_PAGO,
  BORRAR_PRESUPUESTO,
  GUARDAR_ALERTAS_DE_PRESUPUESTO,
  GUARDAR_FAVORITOS_DE_PRESUPUESTO,
  GUARDAR_META,
  GUARDAR_PAGO,
  GUARDAR_PRESUPUESTO,
} from "./escrituraPlanificacion";

/** Lo que recibe una ruta de escritura: siempre de la persona de la sesión, con la cuenta completa. */
export interface PeticionDeEscritura {
  /** El cuerpo JSON, sin validar. */
  cuerpo: unknown;
  /** El id de la persona. */
  sub: string;
  nowMs: number;
  env: Env;
  /** El reloj de esta sesión: un HLC c1 nuevo por cada `siguiente()`. */
  reloj: RelojHlc;
  /** Llama a una de las funciones de web6_01, web7_01, web7_03, web7_04 o web7_05 con el token de la sesión (renovado una vez si hace falta). */
  rpc: (fn: WebRpc, args: Record<string, unknown>) => Promise<EscrituraResult>;
  /** El lector de la nube, por si la ruta necesita leer antes de escribir. */
  lector: ToolContext;
  /**
   * El correo del banco (paridad 8/9): la entrada `WebMailSettings` del gateway con el token de la sesión. Sin el binding
   * `GATEWAY_WEB_MAIL`, `undefined`: las rutas del correo lo dicen y las reglas de captura siguen.
   */
  correo?: ClienteCorreo;
  /** Las IA conectadas (YAL-884): la entrada `WebConnections` del conector. Sin el binding `MCP_CONNECTIONS`, `undefined`. */
  conexiones?: ClienteConexiones;
  /** Un grupo tuyo, ya descifrado por el gateway, o `null` si no es tuyo. Sin el binding `GATEWAY_GROUPS`, `undefined`. */
  grupo?: (id: string) => Promise<WebGroupRows | null>;
  /**
   * Solo en las rutas del alta (`RUTAS_DE_ALTA`, paridad 9/9): con qué entró la persona y el dispositivo con el que la
   * web activa la cuenta (`web:<id de la sesión>`).
   */
  alta?: { proveedor: string; dispositivo: string };
  /** Escribe un gasto con reparto exacto en un grupo de la persona, por el gateway. Sin su entrada, `undefined`. */
  gastoDeGrupo?: (gasto: WebExactExpenseInput) => Promise<WebWriteResult>;
  /** Sube una foto a la carpeta de la persona en `scheduled-payment-logos` (`logoDePago.ts`). */
  subirFoto?: (ref: string, bytes: Uint8Array<ArrayBuffer>) => Promise<EscrituraResult>;
}

export type RespuestaDeEscritura = { ok: true; status?: number; body: unknown } | { ok: false; error: EscrituraError; campo?: string };

export interface RutaDeEscritura {
  /** El cuerpo más grande que acepta, en bytes. Sin él, el de siempre (`MAX_JSON_BYTES`). */
  maxBytes?: number;
  escribir: (p: PeticionDeEscritura) => Promise<RespuestaDeEscritura>;
}

export type MapaDeEscritura = ReadonlyMap<string, RutaDeEscritura>;

/**
 * Las rutas, por dirección exacta: aquí entran las de registros, Bandeja, cuentas, categorías, presupuestos, metas y
 * pagos programados. Parte 2: crear, editar y borrar registros (`escrituraMovimientos.ts`). Parte 3: aprobar, editar y
 * descartar borradores de la Bandeja (`escrituraBandeja.ts`). Parte 4: crear, editar, archivar y ordenar cuentas,
 * categorías, subcategorías y etiquetas (`escrituraCatalogos.ts`). Parte 5: crear, editar y borrar presupuestos (grupo
 * `budget` entero), metas de ahorro (con «Agregar» y «Retirar») y pagos planificados (grupo `split` entero)
 * (`escrituraPlanificacion.ts`). Paridad 1: importar un archivo CSV o Excel, previsualizar y confirmar por lotes
 * (`importar.ts`). Paridad 2: conciliar una cuenta con su estado de cuenta, analizar y aplicar (`conciliador.ts`).
 * Paridad 3: listar, crear, editar, ordenar y borrar favoritos (`escrituraFavoritos.ts`, funciones de web7_01).
 * YAL-849: ver, editar, deshacer y borrar varios registros a la vez, por las de web9_09 (`escrituraVarios.ts`).
 * YAL-929: qué devoluciones tienen unos gastos, antes de eliminarlos o de cambiarles la categoría (`escrituraMovimientos.ts`, web9_35).
 * YAL-850: partir tu parte de un gasto de grupo, por las de web9_10 (`partirTuParte.ts`), y hacer recurrente un registro o
 * vincularlo a un pago que ya existe (`recurrente.ts`).
 * YAL-851: pagar, saltar o soltar una fecha de un pago planificado (`escrituraPagos.ts`), y usar el dinero de una meta, decir de
 * cuál salió, la TREA de una cuenta y su interés (`escrituraMetas.ts`).
 * Paridad 6: crear y editar una compra en cuotas y quitarle las cuotas (`escrituraCuotas.ts`); y adelantar cuotas
 * (YAL-606), por `web_adelantar_cuotas` de web8_02. YAL-916: pasar a cuotas un gasto ya guardado, con sus intereses, y una
 * parte del saldo inicial de una tarjeta, por la de web9_34 (`escrituraSaldoEnCuotas.ts`). YAL-855: vender en cuotas, cobrar y borrar la venta, por las de web9_14
 * (`escrituraVentas.ts`).
 * YAL-857: el dinero de un préstamo con una persona, en tu cuenta, por la de web9_16 (`escrituraPrestamosPersona.ts`).
 * Paridad 7: guardar preferencias sincronizadas de la lista blanca (Panel, Personalización, tarjeta de perfil) por
 * `web_apply_pref` de web7_03 (`lecturas/preferencias.ts`, junto a su lectura).
 * YAL-859: cambiar la moneda principal, por `web_apply_pref`, y las secundarias, por la de web9_18 (`escrituraDivisas.ts`).
 * YAL-863: el plan del flujo de caja, por las de web9_19 (`escrituraFlujo.ts`).
 * YAL-870: el interruptor general de las alertas de presupuesto, por la de web9_22, y cuáles son favoritos y en qué orden
 * (`escrituraPlanificacion.ts`).
 * YAL-861: dar o quitar el permiso de Yala IA y elegir su tono, por la de web9_20 (`escrituraPermisoIA.ts`).
 * Paridad 8: el correo del banco (ver y activar la dirección, la confirmación de Gmail) por la entrada `WebMailSettings`
 * del gateway, las reglas de captura de cada cuenta por `web_upsert_account` (`correoBanco.ts`), y las alertas y
 * recordatorios por las funciones de web7_04 (`escrituraAlertas.ts`).
 * YAL-847: corregir el saldo de una cuenta, eliminarla y cambiar su moneda, por las funciones de web9_07
 * (`escrituraCuentas.ts`). YAL-848: eliminar categorías, subcategorías y etiquetas, por las de web9_08
 * (`escrituraEliminarCatalogos.ts`). YAL-860: al terminar Pro, qué cuentas y presupuestos se quedan (`limitesDelPlan.ts`).
 * YAL-872: apuntar en su grupo un pago que compartes (`escrituraPagosDeGrupo.ts`) y la foto propia de un pago (`logoDePago.ts`).
 * YAL-869: el orden de las cuentas, cuáles suman en «Tu dinero hoy», el diseño de una tarjeta y sus otras divisas (`escrituraTarjetas.ts`).
 * YAL-893: los registros que se quedaron sin cuenta, por las de web9_30 (`escrituraSinCuenta.ts`).
 * Las que terminan en `/ver` y `/api/cuentas/contenido` solo leen, por una función cerrada.
 */
export const RUTAS_DE_ESCRITURA: MapaDeEscritura = new Map<string, RutaDeEscritura>([
  ["/api/movimientos/crear", CREAR_MOVIMIENTO],
  ["/api/movimientos/editar", EDITAR_MOVIMIENTO],
  ["/api/movimientos/borrar", BORRAR_MOVIMIENTO],
  ["/api/movimientos/devoluciones/ver", VER_DEVOLUCIONES],
  ["/api/movimientos/varios/ver", VER_VARIOS],
  ["/api/movimientos/varios/editar", EDITAR_VARIOS],
  ["/api/movimientos/varios/deshacer", DESHACER_VARIOS],
  ["/api/movimientos/varios/borrar", BORRAR_VARIOS],
  ["/api/movimientos/sin-cuenta/ver", VER_SIN_CUENTA],
  ["/api/movimientos/sin-cuenta/mover", MOVER_SIN_CUENTA],
  ["/api/movimientos/partir/ver", VER_PARTIR],
  ["/api/movimientos/partir", PARTIR],
  ["/api/movimientos/recurrente/ver", VER_RECURRENTE],
  ["/api/movimientos/recurrente", RECURRENTE_DESDE_REGISTRO],
  ["/api/movimientos/vincular", VINCULAR_A_PAGO],
  ["/api/bandeja/aprobar", APROBAR_BORRADOR],
  ["/api/bandeja/editar", EDITAR_BORRADOR],
  ["/api/bandeja/descartar", DESCARTAR_BORRADOR],
  ["/api/bandeja/digitos", GUARDAR_DIGITOS],
  ["/api/bandeja/devolver", DEVOLVER_BORRADOR],
  ["/api/bandeja/eliminar", ELIMINAR_BORRADOR],
  ["/api/bandeja/unir", UNIR_BORRADORES],
  ["/api/bandeja/es-pago", ES_ESE_PAGO],
  ["/api/bandeja/separar", SEPARAR_BORRADOR],
  ["/api/bandeja/grupo", OPCIONES_DE_GRUPO],
  ["/api/bandeja/grupo/completar", COMPLETAR_DE_GRUPO],
  ["/api/bandeja/grupo/enlazar", ENLAZAR_DE_GRUPO],
  ["/api/bandeja/grupo/monto", MONTO_DE_GRUPO],
  ["/api/bandeja/a-grupo", LLEVAR_A_GRUPO],
  ["/api/bandeja/transferir", TRANSFERIR_BORRADOR],
  ["/api/cuentas/guardar", GUARDAR_CUENTA],
  ["/api/cuentas/archivar", ARCHIVAR_CUENTA],
  ["/api/cuentas/contenido", CONTENIDO_DE_CUENTA],
  ["/api/cuentas/saldo", CORREGIR_SALDO],
  ["/api/cuentas/eliminar/ver", VER_ELIMINACION],
  ["/api/cuentas/eliminar", ELIMINAR_CUENTA],
  ["/api/cuentas/moneda/ver", VER_CAMBIO_DE_MONEDA],
  ["/api/cuentas/moneda", CAMBIAR_MONEDA],
  ...RUTAS_DE_TARJETAS,
  ["/api/categorias/guardar", GUARDAR_CATEGORIA],
  ["/api/subcategorias/guardar", GUARDAR_SUBCATEGORIA],
  ["/api/etiquetas/guardar", GUARDAR_ETIQUETA],
  ["/api/categorias/eliminar/ver", VER_ELIMINACION_CATEGORIA],
  ["/api/categorias/eliminar", ELIMINAR_CATEGORIA],
  ["/api/etiquetas/eliminar/ver", VER_ELIMINACION_ETIQUETA],
  ["/api/etiquetas/eliminar", ELIMINAR_ETIQUETA],
  ["/api/presupuestos/guardar", GUARDAR_PRESUPUESTO],
  ["/api/presupuestos/borrar", BORRAR_PRESUPUESTO],
  ["/api/presupuestos/alertas", GUARDAR_ALERTAS_DE_PRESUPUESTO],
  ["/api/presupuestos/favoritos", GUARDAR_FAVORITOS_DE_PRESUPUESTO],
  ["/api/plan/conservar", CONSERVAR],
  ["/api/metas/guardar", GUARDAR_META],
  ["/api/metas/borrar", BORRAR_META],
  ["/api/metas/usar", USAR_META],
  ["/api/metas/salio", SALIO_DE_META],
  ["/api/metas/tasa", TASA_DE_CUENTA],
  ["/api/metas/interes", REGISTRAR_INTERES],
  ["/api/pagos/guardar", GUARDAR_PAGO],
  ["/api/pagos/borrar", BORRAR_PAGO],
  ["/api/pagos/pagar", PAGAR],
  ["/api/pagos/pagar/deshacer", DESHACER_PAGO],
  ["/api/pagos/asociar", ASOCIAR_PAGO],
  ["/api/pagos/soltar", SOLTAR_PAGO],
  ["/api/pagos/saltar", SALTAR_FECHA],
  ["/api/pagos/apuntar-en-grupo", APUNTAR_EN_GRUPO],
  ["/api/pagos/foto", SUBIR_FOTO],
  ["/api/importar/previsualizar", PREVISUALIZAR_IMPORTACION],
  ["/api/importar/confirmar", CONFIRMAR_IMPORTACION],
  ["/api/conciliador/analizar", ANALIZAR_CONCILIACION],
  ["/api/conciliador/aplicar", APLICAR_CONCILIACION],
  ["/api/conciliador/usar", USAR_CONCILIACION],
  ["/api/favoritos/listar", LISTAR_FAVORITOS],
  ["/api/favoritos/guardar", GUARDAR_FAVORITO],
  ["/api/favoritos/borrar", BORRAR_FAVORITO],
  ["/api/cuotas/guardar", GUARDAR_CUOTAS],
  ["/api/cuotas/cerrar", CERRAR_CUOTAS],
  ["/api/cuotas/adelantar", ADELANTAR_CUOTAS],
  ["/api/cuotas/saldo/guardar", GUARDAR_SALDO_EN_CUOTAS],
  ["/api/cuotas/saldo/devolver", DEVOLVER_SALDO_EN_CUOTAS],
  ["/api/ventas/guardar", GUARDAR_VENTA],
  ["/api/ventas/cobrar", COBRAR_VENTA],
  ["/api/ventas/borrar", BORRAR_VENTA],
  ["/api/prestamos/guardar", GUARDAR_PRESTAMO],
  ["/api/prestamos/terminar", TERMINAR_PRESTAMO],
  ["/api/prestamos/borrar", BORRAR_PRESTAMO],
  ["/api/personas/cuenta", DINERO_DE_PERSONA],
  ["/api/preferencias/guardar", { escribir: (p) => guardarPreferencias(p) }],
  ["/api/divisas/guardar", GUARDAR_DIVISAS],
  ...RUTAS_DEL_FLUJO,
  ["/api/ia/permisos/guardar", GUARDAR_PERMISO_IA],
  ["/api/correo/estado", ESTADO_CORREO],
  ["/api/correo/activar", ACTIVAR_CORREO],
  ["/api/correo/reglas", GUARDAR_REGLAS],
  ["/api/ia-conectadas/listar", LISTAR_IA],
  ["/api/ia-conectadas/quitar", QUITAR_IA],
  ["/api/alertas/listar", LISTAR_ALERTAS],
  ["/api/alertas/guardar", GUARDAR_ALERTA],
  ["/api/alertas/borrar", BORRAR_ALERTA],
]);

/**
 * Paridad 9/9: el alta desde la web (`onboarding.ts`). No van en `RUTAS_DE_ESCRITURA` porque piden lo contrario que las
 * demás: una sesión CON la marca de alta, que aún no ve nada personal. `app.ts` las corre con la misma maquinaria.
 */
export const RUTAS_DE_ALTA: MapaDeEscritura = new Map<string, RutaDeEscritura>([
  ["/api/onboarding/activar", ACTIVAR_ALTA],
  ["/api/onboarding/completar", COMPLETAR_ALTA],
]);

export function rutaDeEscritura(path: string, rutas: MapaDeEscritura = RUTAS_DE_ESCRITURA): RutaDeEscritura | undefined {
  return rutas.get(path);
}
