/**
 * El alta desde la web (paridad 9/9, YAL-590): quien nunca usó Yala en el iPhone crea aquí su cuenta. Una pregunta por
 * pantalla, sobre la misma tarjeta de la entrada, como el onboarding de la app (`onboarding.*`):
 *
 *   0 · Bienvenida  → «Crear mi cuenta» activa la nube (`/api/onboarding/activar`)
 *   1 · Tu moneda principal (con buscador)
 *   2 · Tu primera cuenta: tipo, nombre y saldo inicial; «Agregar cuenta» suma hasta cuatro, las del plan gratis
 *   3 · Categorías para empezar: las de siempre (recomendado) o ninguna
 *   4 · Lista → «Subir estado de cuenta» abre la guía que trae el último mes del banco (`importar/UltimoMes.tsx`, YAL-865), y
 *       «Empezar a usar Yala» recarga y entra al Panel
 *
 * Terminar (`/api/onboarding/completar`) va en el paso 3, todo de una vez. Si la persona sale a medias, la próxima entrada
 * la devuelve aquí (el Worker lo sabe por `web_onboarding_state`). Quien ya tenía la cuenta completa no ve nada de esto.
 */
import { useMemo, useState, type FormEvent } from "react";
import { ArrowLeft, Check, Plus, Search, Trash2 } from "lucide-react";
import { lang } from "../i18n";
import { tApuntar } from "../i18n/areas/apuntar";
import { tCuentaYala } from "../i18n/areas/cuenta-yala";
import { tOnboarding } from "../i18n/areas/onboarding";
import { DIVISAS, divisaSugerida, leerSaldo, nombreDivisa, TIPOS_DEL_ALTA } from "./alta";
import { tUltimoMes } from "../i18n/areas/ultimo-mes";
import { ApiError, activarAlta, completarAlta, getJson, postJson, type Cuenta, type CuentaDelAlta, type Panel } from "./api";
import { UltimoMes } from "./importar/UltimoMes";
import { LIMITE_CUENTAS } from "./planGratis";
import "./onboarding.css";

const t = tOnboarding;

const PASOS = 3;

function zona(): string {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
  } catch {
    return "UTC";
  }
}

interface CuentaEnEdicion {
  nombre: string;
  tipo: string;
  saldo: string;
}

/** El texto de un error de la API, para quien se da de alta. */
function mensaje(err: unknown): string {
  if (err instanceof ApiError) {
    const e = err.body.error;
    if (e === "cuenta_en_reversa") return t.congelada;
    if (e === "conflicto") return t.ocupada;
    if (e === "escritura_apagada") return t.noDisponible;
    if (err.body.campo === "nombre_repetido") return t.nombreRepetido;
  }
  return t.error;
}

/** `deGrupos`: viene de una cuenta solo de Grupos (YAL-859), que hasta el primer paso puede volver a ella en vez de salir. */
export function Onboarding({ deGrupos = false }: { deGrupos?: boolean }) {
  const [paso, setPaso] = useState(0);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [divisa, setDivisa] = useState(divisaSugerida);
  const [cuentas, setCuentas] = useState<CuentaEnEdicion[]>([{ nombre: "", tipo: "General", saldo: "" }]);

  async function activar() {
    setOcupado(true);
    setError(null);
    try {
      await activarAlta();
      setPaso(1);
    } catch (err) {
      setError(mensaje(err));
    } finally {
      setOcupado(false);
    }
  }

  async function volverAGrupos() {
    setOcupado(true);
    setError(null);
    try {
      await postJson("/api/cuenta/seguir-en-grupos", {});
      window.location.replace("/");
    } catch {
      setError(tApuntar.noGuardado.otro);
      setOcupado(false);
    }
  }

  async function terminar(categorias: boolean) {
    const listas: CuentaDelAlta[] = cuentas.map((c) => ({ nombre: c.nombre.trim(), tipo: c.tipo, saldo: leerSaldo(c.saldo) ?? 0 }));
    setOcupado(true);
    setError(null);
    try {
      await completarAlta({ divisa, cuentas: listas, categorias, idioma: lang(), zona: zona() });
      setPaso(4);
    } catch (err) {
      setError(mensaje(err));
      // Un nombre repetido se corrige en el paso de las cuentas.
      if (err instanceof ApiError && err.body.campo === "nombre_repetido") setPaso(2);
    } finally {
      setOcupado(false);
    }
  }

  return (
    <div className="ob" aria-busy={ocupado}>
      {paso >= 1 && paso <= PASOS ? (
        <div className="ob-cabeza">
          <button type="button" className="ob-atras" onClick={() => (setError(null), setPaso(paso - 1 || 1))} disabled={paso === 1 || ocupado} aria-label={t.atras}>
            <ArrowLeft aria-hidden="true" />
          </button>
          <ol className="ob-pasos" aria-label={t.paso.replace("{n}", String(paso)).replace("{t}", String(PASOS))}>
            {Array.from({ length: PASOS }, (_, i) => (
              <li key={i} className={i < paso ? "hecho" : ""} aria-current={i + 1 === paso ? "step" : undefined} />
            ))}
          </ol>
          <span className="ob-atras" aria-hidden="true" />
        </div>
      ) : null}

      {paso === 0 ? <Bienvenida ocupado={ocupado} onCrear={activar} /> : null}
      {paso === 1 ? <PasoDivisa divisa={divisa} onElegir={setDivisa} onSeguir={() => setPaso(2)} /> : null}
      {paso === 2 ? (
        <PasoCuentas
          cuentas={cuentas}
          divisa={divisa}
          onCambiar={setCuentas}
          onSeguir={() => {
            setError(null);
            setPaso(3);
          }}
        />
      ) : null}
      {paso === 3 ? <PasoCategorias ocupado={ocupado} onElegir={terminar} /> : null}
      {paso === 4 ? <Lista divisa={divisa} /> : null}

      {error ? (
        <p className="e-aviso" role="alert">
          {error}
        </p>
      ) : null}
      {paso === 0 && deGrupos ? (
        <button type="button" className="ob-enlace" disabled={ocupado} onClick={() => void volverAGrupos()}>
          {tCuentaYala.ahoraNo}
        </button>
      ) : null}
      {paso === 0 && !deGrupos ? (
        <form method="post" action="/auth/logout">
          <button type="submit" className="ob-enlace">
            {t.salir}
          </button>
        </form>
      ) : null}
    </div>
  );
}

function Bienvenida({ ocupado, onCrear }: { ocupado: boolean; onCrear: () => void }) {
  return (
    <>
      <h1 className="e-titulo">{t.bienvenida}</h1>
      <p className="e-sub">{t.bienvenidaSub}</p>
      <p className="ob-nota">{t.privacidad}</p>
      <button type="button" className="e-btn fuerte" onClick={onCrear} disabled={ocupado}>
        {ocupado ? t.creando : t.crear}
      </button>
    </>
  );
}

function PasoDivisa({ divisa, onElegir, onSeguir }: { divisa: string; onElegir: (d: string) => void; onSeguir: () => void }) {
  const [buscar, setBuscar] = useState("");
  const lista = useMemo(() => {
    const q = buscar.trim().toLocaleLowerCase(lang());
    const todas = DIVISAS.map((c) => ({ codigo: c, nombre: nombreDivisa(c) }));
    const filtradas = q ? todas.filter((d) => d.codigo.toLowerCase().includes(q) || d.nombre.toLocaleLowerCase(lang()).includes(q)) : todas;
    // La elegida, arriba: se ve sin buscarla.
    return [...filtradas.filter((d) => d.codigo === divisa), ...filtradas.filter((d) => d.codigo !== divisa)];
  }, [buscar, divisa]);
  return (
    <>
      <h1 className="e-titulo">{t.divisaTitulo}</h1>
      <p className="e-sub">{t.divisaSub}</p>
      <label className="ob-buscar">
        <Search aria-hidden="true" />
        <input type="search" value={buscar} onChange={(e) => setBuscar(e.target.value)} placeholder={t.buscar} aria-label={t.buscar} />
      </label>
      <ul className="ob-lista" role="listbox" aria-label={t.divisaTitulo}>
        {lista.map((d) => (
          <li key={d.codigo}>
            <button type="button" role="option" aria-selected={d.codigo === divisa} className="ob-opcion" onClick={() => onElegir(d.codigo)}>
              <span className="ob-codigo">{d.codigo}</span>
              <span className="ob-nombre">{d.nombre}</span>
              {d.codigo === divisa ? <Check className="ob-check" aria-hidden="true" /> : null}
            </button>
          </li>
        ))}
        {lista.length === 0 ? <li className="ob-vacio">{t.sinResultados}</li> : null}
      </ul>
      <button type="button" className="e-btn fuerte" onClick={onSeguir}>
        {t.siguiente}
      </button>
    </>
  );
}

function PasoCuentas({
  cuentas,
  divisa,
  onCambiar,
  onSeguir,
}: {
  cuentas: CuentaEnEdicion[];
  divisa: string;
  onCambiar: (c: CuentaEnEdicion[]) => void;
  onSeguir: () => void;
}) {
  const cambiar = (i: number, cambio: Partial<CuentaEnEdicion>) => onCambiar(cuentas.map((c, j) => (j === i ? { ...c, ...cambio } : c)));
  const nombres = cuentas.map((c) => c.nombre.trim().toLocaleLowerCase(lang()));
  const repetido = nombres.some((n, i) => n !== "" && nombres.indexOf(n) !== i);
  const valido = cuentas.every((c) => c.nombre.trim() !== "" && leerSaldo(c.saldo) !== null) && !repetido;
  function enviar(e: FormEvent) {
    e.preventDefault();
    if (valido) onSeguir();
  }
  return (
    <form className="ob-form" onSubmit={enviar} noValidate>
      <h1 className="e-titulo">{t.cuentaTitulo}</h1>
      <p className="e-sub">{t.cuentaSub}</p>
      {cuentas.map((c, i) => {
        const saldoMalo = leerSaldo(c.saldo) === null;
        return (
          <fieldset key={i} className="ob-cuenta">
            {cuentas.length > 1 ? (
              <button type="button" className="ob-quitar" aria-label={`${t.quitar} · ${c.nombre || t.cuentaTitulo}`} onClick={() => onCambiar(cuentas.filter((_, j) => j !== i))}>
                <Trash2 aria-hidden="true" />
              </button>
            ) : null}
            <span className="ob-etiqueta">{t.tipo}</span>
            <div className="ob-tipos" role="radiogroup" aria-label={t.tipo}>
              {TIPOS_DEL_ALTA.map((tipo) => (
                <button key={tipo.valor} type="button" role="radio" aria-checked={c.tipo === tipo.valor} className="ob-tipo" onClick={() => cambiar(i, { tipo: tipo.valor })}>
                  {tipo.nombre}
                </button>
              ))}
            </div>
            <label className="ob-campo">
              <span className="ob-etiqueta">{t.nombre}</span>
              <input value={c.nombre} maxLength={120} placeholder={t.nombreEjemplo} onChange={(e) => cambiar(i, { nombre: e.target.value })} autoFocus={i === cuentas.length - 1} />
            </label>
            <label className="ob-campo">
              <span className="ob-etiqueta">
                {t.saldo} · {divisa}
              </span>
              <input inputMode="decimal" value={c.saldo} placeholder="0" aria-invalid={saldoMalo} onChange={(e) => cambiar(i, { saldo: e.target.value })} />
            </label>
          </fieldset>
        );
      })}
      <p className="ob-nota">{t.saldoNota}</p>
      {repetido ? (
        <p className="e-aviso" role="alert">
          {t.nombreRepetido}
        </p>
      ) : null}
      {cuentas.length < LIMITE_CUENTAS ? (
        <button type="button" className="ob-enlace ob-agregar" onClick={() => onCambiar([...cuentas, { nombre: "", tipo: "General", saldo: "" }])}>
          <Plus aria-hidden="true" />
          {t.agregarCuenta}
        </button>
      ) : null}
      <button type="submit" className="e-btn fuerte" disabled={!valido}>
        {t.siguiente}
      </button>
    </form>
  );
}

function PasoCategorias({ ocupado, onElegir }: { ocupado: boolean; onElegir: (categorias: boolean) => void }) {
  return (
    <>
      <h1 className="e-titulo">{t.categoriasTitulo}</h1>
      <p className="e-sub">{t.categoriasSub}</p>
      <p className="ob-nota">{t.categoriasInfo}</p>
      <button type="button" className="e-btn fuerte ob-recomendado" onClick={() => onElegir(true)} disabled={ocupado}>
        {ocupado ? t.preparando : t.categoriasSi}
        {!ocupado ? <span className="ob-chip">{t.recomendado}</span> : null}
      </button>
      <button type="button" className="e-btn" onClick={() => onElegir(false)} disabled={ocupado}>
        {t.categoriasNo}
      </button>
    </>
  );
}

const alPanel = () => window.location.replace("/");

/** El alta terminó: las cuentas ya existen, y la guía puede traer el último mes a una de ellas. */
function Lista({ divisa }: { divisa: string }) {
  const [cuentas, setCuentas] = useState<Cuenta[] | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const abrirGuia = () => {
    setOcupado(true);
    // Si no llegan, la guía ofrece crear una.
    getJson<Pick<Panel, "cuentas">>("/api/panel")
      .then((p) => setCuentas(p.cuentas.cuentas), () => setCuentas([]))
      .finally(() => setOcupado(false));
  };
  return (
    <>
      <span className="ob-listo" aria-hidden="true">
        <Check />
      </span>
      <h1 className="e-titulo">{t.listo}</h1>
      <p className="e-sub">{t.listoSub}</p>
      <p className="ob-nota">{tUltimoMes.elegirSub}</p>
      <button type="button" className="e-btn fuerte" onClick={abrirGuia} disabled={ocupado}>
        {tUltimoMes.subir}
      </button>
      <button type="button" className="e-btn" onClick={alPanel}>
        {t.empezar}
      </button>
      {cuentas ? <UltimoMes cuentas={cuentas} principal={divisa} onSalir={alPanel} onHecho={alPanel} alTerminar={tUltimoMes.irAlPanel} /> : null}
    </>
  );
}
