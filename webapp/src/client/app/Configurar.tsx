/**
 * Ajustes (antes «Configurar») en la beta: la cuenta, las sesiones web (cerrar las demás), ocultar montos al abrir, el
 * tema (Como el sistema, Claro, Oscuro o Liquid Glass; lote 1 de «Yala web como la app»), el idioma (los 16 de la app,
 * lote 2b) y salir. Divisas, avisos y Pro se cambian en el iPhone; las cuentas, en Cuentas.
 *
 * Lote 17 de la auditoría del 16-dic-2026 (`ajustes/Listas.tsx`): «Organización» arriba, como en la app (Yala Pro,
 * Categorías y Etiquetas, Exportar datos), y «¿Necesitas ayuda?» y «Legal» antes de salir. Desde la escritura directa
 * (parte 4) las categorías, subcategorías y etiquetas se crean, editan, ocultan y ordenan en su hoja, directo en la nube.
 *
 * Lote 5 de «Yala web como la app» (decisión D8): se llama «Ajustes», como en la app, y su dirección sigue siendo
 * `/configurar`. Arriba el avatar grande con el nombre y el correo; debajo, grupos de filas con el cuadrito de color e
 * ícono de los Ajustes de iOS, en una columna de 700 px (el ancho legible de la app).
 *
 * Paridad 3/9: bajo «Organización», «Favoritos» abre su hoja (`Favoritos.tsx`) para crearlos, editarlos, ordenarlos,
 * borrarlos o registrar uno en un toque, como Ajustes → Favoritos en la app. Es una capa (`favoritos`): Atrás la cierra.
 */
import { useCallback, useEffect, useState, type ReactNode } from "react";
import { ArrowDownRight, CalendarDays, CalendarRange, ChevronRight, Cloud, Coins, EyeOff, Globe, Hash, Languages, LogOut, Mail, Monitor, Palette, Sparkles, Star, TrendingUp, UserRound } from "lucide-react";
import { chosenLang, LANGS, setChosenLang, texts, type Lang } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { aplicarTema, guardarTema, temaElegido, TEMAS, type Tema } from "../tema";
import { getJson, postJson, type Sesion } from "./api";
import { ago } from "./format";
import { Avatar, readHidePref, writeHidePref, type Me } from "./Shell";
import { Ayuda, Organizacion } from "./ajustes/Listas";
import { aspectoTarjeta, prefs } from "./preferencias";
import { SeccionMonedas } from "./Divisas";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { tRegistros as tr } from "../i18n/areas/registros";
import { tFavoritos } from "../i18n/areas/apuntar";
import { HojaFavoritos } from "./Favoritos";
import { useCategorias } from "./categorias";
import { capaDe, nav, usePaso } from "./navegacion";
import type { TipoPeriodo } from "../../worker/lecturas/periodos";

const t = texts();
const tc = deArea(TEXTOS);

/** El cuadrito de color con su ícono, como las filas de Ajustes de la app. */
function Cuadro({ color, children }: { color: string; children: ReactNode }) {
  return (
    <span className="aj-sq" style={{ background: color }} aria-hidden="true">
      {children}
    </span>
  );
}
const I = { "aria-hidden": true, focusable: false } as const;

/** El nombre de cada período, como en el selector de Registros. */
const PERIODO_NOMBRE: Partial<Record<TipoPeriodo, string>> = {
  semana: tr.semana, "7dias": tr.d7, "30dias": tr.d30, mes: tr.mes, pasado: tr.pasado, anio: tr.anio, anio_pasado: tr.anioPasado, todo: tr.todo,
};

/** Una fila de solo lectura de «Personalización»: lo que eligió en la app. */
function Fila({ color, icono, titulo, valor }: { color: string; icono: ReactNode; titulo: string; valor: string }) {
  return (
    <div className="aj-fila">
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">{titulo}</span>
      <span className="aj-v">{valor}</span>
    </div>
  );
}

const TEMA_NOMBRE: Record<Tema, string> = { sistema: t.app.temaValor, claro: t.app.temaClaro, oscuro: t.app.temaOscuro, liquid: t.app.temaLiquid };

function sessionTitle(s: Sesion): string {
  return t.app.en(s.navegador || t.app.navegador, s.sistema);
}

function sessionLine(s: Sesion): string {
  return [s.ciudad, ago(s.ultimoUso), s.equipoCompartido ? t.app.equipoCompartidoCorto : null].filter(Boolean).join(" · ");
}

export function Configurar({ me, onToast, refresco }: { me: Me; onToast: (msg: string) => void; refresco: number }) {
  const [sesiones, setSesiones] = useState<Sesion[] | null>(null);
  const [error, setError] = useState<"carga" | "cierre" | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [hideOnOpen, setHideOnOpen] = useState(readHidePref);
  const [idioma, setIdioma] = useState<Lang | "">(chosenLang() ?? "");
  const [tema, setTema] = useState<Tema>(temaElegido);
  const hojaFavoritos = capaDe(usePaso(), "favoritos");
  const categorias = useCategorias();

  const load = useCallback(() => {
    setError(null);
    getJson<{ sesiones: Sesion[] }>("/api/sesiones").then((r) => setSesiones(r.sesiones), () => setError("carga"));
  }, []);
  useEffect(load, [load, refresco]);

  const close = async (id: string | null) => {
    setBusy(id ?? "todas");
    setError(null);
    try {
      if (id) await postJson("/api/sesiones/cerrar", { id });
      else await postJson("/api/sesiones/cerrar-otras", {});
      onToast(t.app.cerradaToast);
      load();
    } catch {
      setError("cierre");
    } finally {
      setBusy(null);
    }
  };

  const others = (sesiones ?? []).filter((s) => !s.esta);
  const mine = (sesiones ?? []).find((s) => s.esta);
  // Sin nombre de Apple o Google, el servidor manda el correo como nombre: se enseña una sola vez, como correo.
  const nombre = me.nombre && me.nombre !== me.correo ? me.nombre : null;
  /** Lo que la persona configuró en la app: solo se lee (lote 11). */
  const p = prefs();
  const tarjeta = aspectoTarjeta(p.perfil);

  return (
    <div className="ajustes">
      {p.guardadas ? (
        // La tarjeta de perfil de la app: su plantilla (sin los dibujos) o «Tu color», con el texto que se lee encima.
        <section className="aj-perfil" aria-label={t.app.tuCuenta} style={{ background: tarjeta.fondo, color: tarjeta.texto, borderRadius: 22, padding: "22px 16px 18px" }}>
          <Avatar nombre={me.nombre} grande />
          {nombre ? <b>{nombre}</b> : null}
          {me.correo ? <span style={{ color: "inherit", opacity: 0.8 }}>{me.correo}</span> : null}
        </section>
      ) : (
        <section className="aj-perfil" aria-label={t.app.tuCuenta}>
          <Avatar nombre={me.nombre} grande />
          {nombre ? <b>{nombre}</b> : null}
          {me.correo ? <span>{me.correo}</span> : null}
        </section>
      )}

      <Organizacion soloGrupos={me.soloGrupos === true} refresco={refresco} />
      {me.soloGrupos ? null : (
        <div className="aj-grupo aj-fav">
          <button className="aj-fila aj-ir" type="button" onClick={() => nav().abrir({ tipo: "favoritos" })}>
            <Cuadro color="#FFCC00">
              <Star {...I} />
            </Cuadro>
            <span className="aj-t">{tFavoritos.titulo}</span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
        </div>
      )}
      {hojaFavoritos && !me.soloGrupos ? <HojaFavoritos desde="ajustes" categorias={categorias} onClose={() => nav().cerrar()} /> : null}

      <section aria-labelledby="aj-cuenta">
        <h2 className="aj-h" id="aj-cuenta">
          {t.app.tuCuenta}
        </h2>
        <div className="aj-grupo">
          {nombre ? (
            <div className="aj-fila">
              <Cuadro color="#0A84FF">
                <UserRound {...I} />
              </Cuadro>
              <span className="aj-t">{t.app.nombre}</span>
              <span className="aj-v">{nombre}</span>
            </div>
          ) : null}
          {me.correo ? (
            <div className="aj-fila">
              <Cuadro color="#0A84FF">
                <Mail {...I} />
              </Cuadro>
              <span className="aj-t">{t.app.correo}</span>
              <span className="aj-v">{me.correo}</span>
            </div>
          ) : null}
          <div className="aj-fila">
            <Cuadro color="#32ADE6">
              <Cloud {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.datos}</span>
            <span className="aj-v">{t.app.datosValor}</span>
          </div>
        </div>
        {me.equipoCompartido ? <p className="note-y">{t.equipoCompartido}</p> : null}
      </section>

      <section aria-labelledby="aj-sesiones" aria-busy={sesiones === null}>
        <h2 className="aj-h" id="aj-sesiones">
          {t.app.sesiones}
        </h2>
        <div className="aj-grupo">
          {error === "cierre" ? (
            <p className="err aj-fila" role="alert">
              {tc.noSeCerro}
            </p>
          ) : null}
          {error === "carga" ? (
            <div className="aj-fila" role="alert">
              <span className="aj-t err">{t.app.noCargo}</span>
              <button className="btn-s" type="button" onClick={load}>
                {t.app.reintentar}
              </button>
            </div>
          ) : null}
          {sesiones === null && !error ? (
            <div className="aj-fila">
              <div className="skel" />
            </div>
          ) : null}
          {mine ? (
            <div className="aj-fila">
              <Cuadro color="#30D158">
                <Monitor {...I} />
              </Cuadro>
              <span className="aj-t">
                <b>
                  {t.app.estaSesion} · {sessionTitle(mine)}
                </b>
                <span>{sessionLine(mine)}</span>
              </span>
            </div>
          ) : null}
          {others.map((s) => (
            <div className="aj-fila" key={s.id}>
              <Cuadro color="#8E8E93">
                <Globe {...I} />
              </Cuadro>
              <span className="aj-t">
                <b>{sessionTitle(s)}</b>
                <span>{sessionLine(s)}</span>
              </span>
              <button className="danger" type="button" disabled={busy !== null} onClick={() => void close(s.id)}>
                {t.app.cerrarSesion}
              </button>
            </div>
          ))}
          {sesiones && others.length === 0 ? <p className="aj-fila empty">{t.app.soloEsta}</p> : null}
          {others.length > 1 ? (
            <div className="aj-fila">
              <button className="danger aj-todo" type="button" disabled={busy !== null} onClick={() => void close(null)}>
                {t.app.cerrarLasDemas}
              </button>
            </div>
          ) : null}
        </div>
        <p className="aj-pie">{t.app.sesionesNota}</p>
      </section>

      {me.soloGrupos ? null : (
        <section aria-labelledby="aj-app">
          <h2 className="aj-h" id="aj-app">
            {tp.seccion}
          </h2>
          <div className="aj-grupo">
            <Fila color="#5856D6" icono={<Hash {...I} />} titulo={tp.decimales} valor={[tp.sinDecimales, tp.unDecimal, tp.dosDecimales][p.decimales]!} />
            <Fila color="#34C759" icono={<Coins {...I} />} titulo={tp.formato} valor={p.formato === "codigo" ? tp.codigo : tp.simbolo} />
            <Fila color="#FF9500" icono={<TrendingUp {...I} />} titulo={tp.variaciones} valor={p.variaciones ? tp.si : tp.no} />
            <Fila color="#FF3B30" icono={<CalendarDays {...I} />} titulo={tp.periodo} valor={PERIODO_NOMBRE[p.periodo ?? "mes"] ?? tr.mes} />
            <Fila color="#FF2D55" icono={<CalendarRange {...I} />} titulo={tp.primerDia} valor={p.primerDia === 1 ? tp.domingo : tp.lunes} />
            <Fila color="#AF52DE" icono={<ArrowDownRight {...I} />} titulo={tp.soloGastos} valor={p.soloGastos ? tp.si : tp.no} />
            <Fila color="#FFCC00" icono={<Sparkles {...I} />} titulo={tp.iconos} valor={p.iconosDeColor ? tp.si : tp.no} />
          </div>
          <p className="aj-pie">{tp.nota}</p>
        </section>
      )}
      {/* «Moneda y tipo de cambio»: las secundarias pasaron aquí desde Personalización, como en la app. */}
      {me.soloGrupos ? null : <SeccionMonedas />}

      <section aria-labelledby="aj-web">
        <h2 className="aj-h" id="aj-web">
          {t.app.enEstaWeb}
        </h2>
        <div className="aj-grupo">
          <label className="aj-fila">
            <Cuadro color="#5E5CE6">
              <EyeOff {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.ocultarAlAbrir}</span>
            <input
              className="sw"
              type="checkbox"
              role="switch"
              checked={hideOnOpen}
              onChange={(e) => {
                setHideOnOpen(e.target.checked);
                writeHidePref(e.target.checked);
              }}
            />
          </label>
          <label className="aj-fila">
            <Cuadro color="#BF5AF2">
              <Palette {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.tema}</span>
            <select
              value={tema}
              onChange={(e) => {
                const v = e.target.value as Tema;
                setTema(v);
                guardarTema(v);
                aplicarTema(v);
              }}
            >
              {TEMAS.map((k) => (
                <option key={k} value={k}>
                  {TEMA_NOMBRE[k]}
                </option>
              ))}
            </select>
          </label>
          <label className="aj-fila">
            <Cuadro color="#FF9F0A">
              <Languages {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.idioma}</span>
            <select
              value={idioma}
              onChange={(e) => {
                const v = e.target.value as Lang | "";
                setIdioma(v);
                setChosenLang(v || null);
                window.location.reload();
              }}
            >
              <option value="">{t.app.idiomaAuto}</option>
              {LANGS.map((l) => (
                <option key={l.code} value={l.code} lang={l.code}>
                  {l.name}
                </option>
              ))}
            </select>
          </label>
        </div>
        <p className="aj-pie">{t.app.configurarNota}</p>
      </section>

      <Ayuda />

      <form method="post" action="/auth/logout" className="aj-grupo">
        <button className="aj-fila aj-salir" type="submit">
          <Cuadro color="#FF453A">
            <LogOut {...I} />
          </Cuadro>
          <span className="aj-t">{t.app.salirDeYala}</span>
        </button>
      </form>
    </div>
  );
}
