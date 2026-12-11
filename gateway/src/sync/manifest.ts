/**
 * capability_manifest.json — SSOT del capability-set de sync (§e.1/§d.4bis). Se COPIA a la raíz del
 * gateway en `npm run sync:manifest` (pretest/pretypecheck/predeploy) desde `../capability_manifest.json`
 * (raíz del repo Yala) para que tsc, vitest y el bundler de wrangler lo resuelvan dentro del proyecto.
 *
 * Este módulo deriva del manifest todo lo que el Worker necesita SIN hardcodear entidades/columnas/grupos:
 * - qué entidades son syncables (las 16 de dominio);
 * - el mapeo columna → unidad de coherencia (group_key) o unidad singleton (la propia columna);
 * - las columnas de cada grupo (para el invariante de emisión + el nesting por unidad que consume el RPC);
 * - la proyección (poda) del pull al capability-set del cliente (E2E-C2), grupo-entero-o-nada.
 */
import manifestJson from "../../capability_manifest.json";

interface ColumnSpec {
  pg_type: string;
  format: string;
  scale?: number;
  safe?: boolean;
  group_key?: string;
  /** manifest_version que estrenó la columna (ausente = 1). Ver `resolveCapabilitySet`. */
  since?: number;
}
interface EntitySpec {
  table: string;
  sync_id_source: string;
  /**
   * manifest_version que estrenó la TABLA (ausente = 1). Metas 2.4 (`savings_goals`, v17) es la primera: un cliente de
   * nivel menor no la recibe en el pull ni la hashea en el Merkle. Ver `entitiesUpTo`.
   */
  since?: number;
  columns: Record<string, ColumnSpec>;
}
interface Manifest {
  manifest_version: number;
  canon_version: string;
  server_only_columns: string[];
  identity_columns: string[];
  coherence_groups: Record<string, { entity: string; columns: string[] }>;
  entities: Record<string, EntitySpec>;
}

export const manifest = manifestJson as unknown as Manifest;

/**
 * Versión del manifest de ESTE Worker. Se anuncia en `/sync/pull` y `/sync/merkle` (`manifest_version`): el
 * cliente iOS declara la menor entre la suya y esta (`SyncCapability.swift`), así que nunca escribe ni hashea una
 * columna que el Worker no conoce, publique quien publique primero.
 */
export const MANIFEST_VERSION: number = manifest.manifest_version;

/** Las 16 tablas de dominio syncables (keys del manifest). Debe casar con la whitelist del RPC. */
export const SYNCABLE_ENTITIES: readonly string[] = Object.keys(manifest.entities);

export function isSyncableEntity(entity: string): boolean {
  return Object.prototype.hasOwnProperty.call(manifest.entities, entity);
}

function entitySpec(entity: string): EntitySpec | null {
  return manifest.entities[entity] ?? null;
}

/** ¿Es `col` una columna de DOMINIO conocida de `entity`? (excluye server-only / identity). */
export function isDomainColumn(entity: string, col: string): boolean {
  const spec = entitySpec(entity);
  return !!spec && Object.prototype.hasOwnProperty.call(spec.columns, col);
}

/**
 * Unidad de resolución de una columna (§d.4bis): su `group_key` si pertenece a un grupo de
 * coherencia, o su propio nombre si es una unidad singleton field-level. `null` si no es de dominio.
 */
export function unitOfColumn(entity: string, col: string): string | null {
  const spec = entitySpec(entity);
  const c = spec?.columns[col];
  if (!c) return null;
  return c.group_key ?? col;
}

/** Mapa group_key → columnas del grupo, SOLO para esta entidad (el group_key es por (entidad,columna)). */
export function groupsOfEntity(entity: string): Record<string, string[]> {
  const spec = entitySpec(entity);
  if (!spec) return {};
  const out: Record<string, string[]> = {};
  for (const [col, c] of Object.entries(spec.columns)) {
    if (c.group_key) (out[c.group_key] ??= []).push(col);
  }
  return out;
}

/** Todas las unidades válidas de `entity`: los group_keys + cada columna singleton. */
export function validUnits(entity: string): Set<string> {
  const spec = entitySpec(entity);
  const units = new Set<string>();
  if (!spec) return units;
  for (const [col, c] of Object.entries(spec.columns)) units.add(c.group_key ?? col);
  return units;
}

export interface ShapeError {
  type: "unknown_entity" | "unknown_column" | "unknown_unit" | "coherence_group_partial" | "non_finite_number";
  detail: string;
  group?: string;
}

/**
 * ¿Es `value` un número NO finito escrito en una columna `decimal_fixed`? (ticket `gateway-push-accepts-non-finite-numbers`,
 * lote L23). Postgres guarda `'NaN'::numeric` sin quejarse, y después el re-serializador del Merkle no puede hashear esa
 * fila (`decimalFixedFromString` lanza `malformedNumericText`): la verificación de integridad de la cuenta o del grupo se
 * cae entera. Ninguna app lo emite (`Canonc1Codec` rechaza los no finitos); lo mete un cliente que no pase por el códec. Se
 * rechaza el texto (`NaN`, `Infinity`, `-Infinity`, `inf`, sin distinguir mayúsculas) y el número JS no finito.
 */
export function isNonFiniteDecimal(value: unknown): boolean {
  if (typeof value === "number") return !Number.isFinite(value);
  if (typeof value === "string") return /^[+-]?(nan|inf|infinity)$/i.test(value.trim());
  return false;
}

/**
 * Valida la forma de un delta de UPSERT contra el manifest (payload PARCIAL ok) y el INVARIANTE DE
 * EMISIÓN (§d.4bis, G5): un delta que toca CUALQUIER columna de un grupo DEBE traer TODAS las columnas
 * del grupo + su unit en `field_hlcs`. Devuelve el primer error, o null si la forma es válida.
 *
 * Reglas verificadas:
 *  1. `entity` es syncable.
 *  2. cada columna de `fields` es de dominio de `entity`.
 *  3. cada unidad de `field_hlcs` es válida (group_key o columna singleton) para `entity`.
 *  4. cada columna de `fields` tiene su unidad presente en `field_hlcs`.
 *  5. cada grupo TOCADO (unidad de grupo en field_hlcs, o alguna columna del grupo en fields) trae
 *     el grupo ENTERO en `fields` — si no, `coherence_group_partial` (→ 422 + canario).
 *
 * NOTA (DIFERIDOS #25 opción 1, owner 2026-07-08): una columna `uuid[]` VACÍA dentro de un grupo de
 * coherencia viaja como `[]` EXPLÍCITO (la regla O8 "vacío→omitir" del canon c1 quedó acotada a
 * columnas singleton). `[]` presente como key ES la forma válida — la presencia se valida con
 * `col in fields`, así que NADIE debe "optimizar" quitando keys con arrays vacíos del payload:
 * eso reintroduciría el rechazo 422 que condenaba a los budgets sin filtros a no sincronizar jamás.
 *
 * Para el RE-SERIALIZADOR del Merkle (I8f, §d.7 Canal 1): al proyectar una fila Postgres al canon c1,
 * una `uuid[]` AGRUPADA con `NULL` (fila histórica pre-#25) o `'{}'` (post-#25) se re-serializa IGUAL:
 * `[]` explícito — ambas significan "sin filtro". Divergir aquí rompe la byte-paridad del leaf con el
 * cliente. La membresía de grupo se deriva de `group_key` de ESTE manifest (mismo SSOT que el cliente);
 * los vectores con `groupedColumns` de `golden_vectors.json` fijan el contrato cross-lenguaje.
 */
export function validateUpsertShape(
  entity: string,
  fields: Record<string, unknown>,
  fieldHlcs: Record<string, string>,
): ShapeError | null {
  if (!isSyncableEntity(entity)) {
    return { type: "unknown_entity", detail: entity };
  }
  const units = validUnits(entity);
  const groups = groupsOfEntity(entity);

  for (const col of Object.keys(fields)) {
    if (!isDomainColumn(entity, col)) {
      return { type: "unknown_column", detail: `${entity}.${col}` };
    }
  }
  for (const unit of Object.keys(fieldHlcs)) {
    if (!units.has(unit)) {
      return { type: "unknown_unit", detail: `${entity}:${unit}` };
    }
  }
  for (const col of Object.keys(fields)) {
    const unit = unitOfColumn(entity, col)!;
    if (!(unit in fieldHlcs)) {
      return { type: "unknown_unit", detail: `${entity}.${col} sin field_hlcs['${unit}']` };
    }
  }
  // El VALOR, no solo la forma: un no finito en dinero o en una tasa (lote L23). Va antes del invariante de grupo para que
  // el motivo sea éste aunque el grupo también venga partido.
  for (const [col, value] of Object.entries(fields)) {
    if (manifest.entities[entity].columns[col].format === "decimal_fixed" && isNonFiniteDecimal(value)) {
      return { type: "non_finite_number", detail: `${entity}.${col}` };
    }
  }

  // Invariante de emisión: identificar grupos tocados y exigirlos completos.
  const touchedGroups = new Set<string>();
  for (const g of Object.keys(groups)) {
    if (g in fieldHlcs) touchedGroups.add(g);
  }
  for (const col of Object.keys(fields)) {
    const c = manifest.entities[entity].columns[col];
    if (c.group_key) touchedGroups.add(c.group_key);
  }
  for (const g of touchedGroups) {
    if (!(g in fieldHlcs)) {
      return { type: "coherence_group_partial", detail: `${entity}:${g} sin field_hlcs`, group: g };
    }
    for (const col of groups[g]) {
      if (!(col in fields)) {
        return { type: "coherence_group_partial", detail: `${entity}:${g} falta '${col}'`, group: g };
      }
    }
  }
  return null;
}

/**
 * Re-agrupa un `fields` PLANO por unidad para el RPC: `{unit: {col: val}}` (§d.4bis). El RPC gatea por
 * las keys de `field_hlcs` y escribe `p_fields[unit]` de la unidad ganadora — nunca conoce la membresía.
 */
export function nestFieldsByUnit(entity: string, fields: Record<string, unknown>): Record<string, Record<string, unknown>> {
  const nested: Record<string, Record<string, unknown>> = {};
  for (const [col, val] of Object.entries(fields)) {
    const unit = unitOfColumn(entity, col);
    if (unit === null) continue; // ya validado; defensivo
    (nested[unit] ??= {})[col] = val;
  }
  return nested;
}

/**
 * capability-set del cliente (E2E-C2). v1 iOS = set COMPLETO del manifest. Un cliente que declare una
 * versión/known-set más restringida hace que el pull PODE columnas fuera del set — grupo ENTERO o nada
 * (la membresía de grupo es congelada: si no conoces todas sus columnas, se poda el grupo completo +
 * su field_hlcs[unit], para no reintroducir el "número mal convertido").
 */
export interface CapabilitySet {
  /** Columnas conocidas por entidad; null/ausente = set completo del manifest (v1). */
  columns?: Record<string, Set<string>>;
  /** Entidades que existen para el cliente; ausente = todas. Lo que no está aquí no baja ni se hashea. */
  entities?: Set<string>;
}

/**
 * Resuelve el capability-set desde el header/query del cliente. "full" / ausente → completo. `vN` → las columnas
 * con `since <= N` (las de antes de `since` cuentan como 1): un cliente que declara una versión anterior no recibe,
 * no escribe y no hashea las columnas posteriores. Medido el 2026-10-18: todo iOS hasta 2.1 manda `v1` y hasta
 * entonces `v1` era el set COMPLETO, así que añadir una columna sin esto le divergía el Merkle de esa tabla entera
 * (el canon serializa el NULL como `key:null` y su hoja no la lleva). `vN` mayor o igual que este Worker → completo.
 */
export function resolveCapabilitySet(raw: string | null): CapabilitySet {
  if (!raw || raw === "full") return {}; // set completo
  const version = /^v(\d+)$/.exec(raw);
  if (version) {
    const level = Math.max(1, Number(version[1]));
    if (level >= MANIFEST_VERSION) return {};
    return { columns: columnsUpTo(level), entities: entitiesUpTo(level) };
  }
  // Formato explícito (futuro multi-cliente): JSON {entity: [col,...]}. Best-effort; inválido → completo.
  try {
    const parsed = JSON.parse(raw) as Record<string, string[]>;
    const columns: Record<string, Set<string>> = {};
    for (const [e, cols] of Object.entries(parsed)) columns[e] = new Set(cols);
    return { columns };
  } catch {
    return {};
  }
}

/** Entidades que existen en la versión `level` del manifest (`since` de la entidad ausente = 1). */
export function entitiesUpTo(level: number): Set<string> {
  return new Set(
    Object.entries(manifest.entities)
      .filter(([, spec]) => (spec.since ?? 1) <= level)
      .map(([entity]) => entity),
  );
}

/**
 * Las entidades que el pull y el Merkle recorren para este cliente, en el orden de `SYNCABLE_ENTITIES`. Una tabla posterior
 * a su versión no existe para él: si el Merkle la hasheara, su raíz divergiría de la de todo teléfono de nivel menor.
 */
export function entitiesFor(cap: CapabilitySet): readonly string[] {
  const known = cap.entities;
  return known ? SYNCABLE_ENTITIES.filter((entity) => known.has(entity)) : SYNCABLE_ENTITIES;
}

/** Columnas de cada entidad que existen en la versión `level` del manifest (`since` ausente = 1). */
export function columnsUpTo(level: number): Record<string, Set<string>> {
  const columns: Record<string, Set<string>> = {};
  for (const [entity, spec] of Object.entries(manifest.entities)) {
    columns[entity] = new Set(
      Object.entries(spec.columns)
        .filter(([, c]) => (c.since ?? 1) <= level)
        .map(([col]) => col),
    );
  }
  return columns;
}

/**
 * Proyecta (poda) una fila del backend al capability-set del cliente: devuelve `fields` (columnas de
 * dominio conocidas) + `field_hlcs` (unidades correspondientes). Grupo entero o nada.
 */
export function projectRowToDelta(
  entity: string,
  row: Record<string, unknown>,
  storedFieldHlcs: Record<string, string>,
  cap: CapabilitySet,
): { fields: Record<string, unknown>; field_hlcs: Record<string, string> } {
  const spec = manifest.entities[entity];
  const known = cap.columns?.[entity]; // undefined = conoce todo
  const groups = groupsOfEntity(entity);

  // Grupos que el cliente NO conoce por completo → podar el grupo entero.
  const droppedGroups = new Set<string>();
  if (known) {
    for (const [g, cols] of Object.entries(groups)) {
      if (!cols.every((c) => known.has(c))) droppedGroups.add(g);
    }
  }

  const fields: Record<string, unknown> = {};
  const field_hlcs: Record<string, string> = {};
  for (const [col, spc] of Object.entries(spec.columns)) {
    if (known && !known.has(col)) continue; // columna fuera del set
    const unit = spc.group_key ?? col;
    if (droppedGroups.has(unit)) continue; // grupo incompleto → nada
    if (col in row) fields[col] = row[col];
    if (unit in storedFieldHlcs) field_hlcs[unit] = storedFieldHlcs[unit];
  }
  return { fields, field_hlcs };
}
