/**
 * El logo de un pago en su formulario (PAGO-25): una fila que dice cuál lleva y, abierta, tu foto, el automático, ninguno y los
 * comercios y bancos con su buscador, como el selector del iPhone. La foto se sube al elegirla; se guarda con el pago.
 */
import { useDeferredValue, useEffect, useId, useRef, useState } from "react";
import { Ban, Camera, Check, ChevronDown, Search, Sparkles } from "lucide-react";
import { tPagoForm as tl } from "../../i18n/areas/pagos-formulario";
import { subirFotoDePago } from "../api";
import { textoDeFallo } from "../formulario";
import { buscarComercios, comercioPorNombre, logoDeComercio, SIN_LOGO } from "./comercios";
import { fotoDeLogo } from "./foto";
import { CirculoDeFoto, CirculoDeLogo, LogoDePago, urlDeFoto, useBanco } from "./LogoDePago";

/** Las que se pintan de una vez: con más, se afina la búsqueda. */
const FILAS = 60;

export interface LogoElegido {
  logo: string | null;
  foto: string | null;
}

export function SelectorLogo({ nombre, valor, onChange }: { nombre: string; valor: LogoElegido; onChange: (v: LogoElegido) => void }) {
  const [abierto, setAbierto] = useState(false);
  const [q, setQ] = useState("");
  const buscado = useDeferredValue(q);
  const [subiendo, setSubiendo] = useState(false);
  const [error, setError] = useState<string | null>(null);
  /** La recién elegida se ve del propio navegador: no espera a la nube. */
  const [local, setLocal] = useState<{ ref: string; src: string } | null>(null);
  const archivo = useRef<HTMLInputElement>(null);
  const boton = useRef<HTMLButtonElement>(null);
  const buscador = useRef<HTMLInputElement>(null);
  const banco = useBanco();
  const id = useId();
  useEffect(() => {
    if (abierto) buscador.current?.focus();
  }, [abierto]);

  const auto = banco ? comercioPorNombre(banco, nombre) : null;
  const elegido = valor.logo && valor.logo !== SIN_LOGO ? banco?.porId.get(valor.logo) : undefined;
  const texto = valor.foto ? tl.tuFoto : valor.logo === SIN_LOGO ? tl.sinLogo : elegido ? elegido.name : auto ? tl.automaticoDe(auto.name) : tl.automatico;
  const src = valor.foto ? (local?.ref === valor.foto ? local.src : urlDeFoto(valor.foto)) : null;
  const nada = (
    <span className="circ chico logo-n" aria-hidden="true">
      <Ban size={16} aria-hidden={true} focusable={false} />
    </span>
  );
  const chispa = (
    <span className="circ chico logo-n" aria-hidden="true">
      <Sparkles size={16} aria-hidden={true} focusable={false} />
    </span>
  );
  const elegir = (logo: string | null) => {
    onChange({ logo, foto: null });
    setAbierto(false);
    setQ("");
    boton.current?.focus();
  };
  const subir = async (f: File | undefined) => {
    if (!f || subiendo) return;
    setError(null);
    setSubiendo(true);
    try {
      const datos = await fotoDeLogo(f);
      if (!datos) return setError(tl.fotoIlegible);
      const r = await subirFotoDePago(datos);
      setLocal({ ref: r.foto, src: `data:image/jpeg;base64,${datos}` });
      onChange({ logo: SIN_LOGO, foto: r.foto });
    } catch (err) {
      setError(textoDeFallo(err, { foto: tl.fotoIlegible }));
    } finally {
      setSubiendo(false);
    }
  };
  const encontrados = banco ? buscarComercios(banco, buscado) : [];

  return (
    <div className="fm-campo fm-col logo-sel">
      <button ref={boton} type="button" className="logo-fila" aria-expanded={abierto} aria-controls={`${id}-p`} onClick={() => setAbierto((x) => !x)}>
        <span>{tl.logo}</span>
        <span className="logo-val">
          {src ? <CirculoDeFoto src={src} clase="chico">{nada}</CirculoDeFoto> : <LogoDePago nombre={nombre} logo={valor.logo} clase="chico">{valor.logo === SIN_LOGO ? nada : chispa}</LogoDePago>}
          <b>{texto}</b>
          <ChevronDown size={18} aria-hidden={true} focusable={false} />
        </span>
      </button>
      {abierto ? (
        <div
          id={`${id}-p`}
          className="logo-panel"
          onKeyDown={(e) => {
            if (e.key !== "Escape") return;
            e.stopPropagation();
            setAbierto(false);
            boton.current?.focus();
          }}
        >
          <input ref={archivo} type="file" accept="image/*" hidden onChange={(e) => { void subir(e.target.files?.[0]); e.target.value = ""; }} />
          <button type="button" className="logo-op" disabled={subiendo} aria-busy={subiendo} onClick={() => archivo.current?.click()}>
            {src ? (
              <CirculoDeFoto src={src} clase="chico">{nada}</CirculoDeFoto>
            ) : (
              <span className="circ chico logo-n" aria-hidden="true">
                <Camera size={16} aria-hidden={true} focusable={false} />
              </span>
            )}
            <span>
              {src ? `${tl.tuFoto} · ${tl.cambiar}` : tl.usarFoto}
              <small>{tl.fotoNota}</small>
            </span>
            {src ? <Check size={18} aria-hidden={true} focusable={false} /> : null}
          </button>
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <button type="button" className="logo-op" aria-pressed={!valor.foto && valor.logo === null} onClick={() => elegir(null)}>
            {auto ? <CirculoDeLogo logo={logoDeComercio(auto)} clase="chico" /> : chispa}
            <span>{auto ? tl.automaticoDe(auto.name) : tl.automatico}</span>
            {!valor.foto && valor.logo === null ? <Check size={18} aria-hidden={true} focusable={false} /> : null}
          </button>
          <button type="button" className="logo-op" aria-pressed={!valor.foto && valor.logo === SIN_LOGO} onClick={() => elegir(SIN_LOGO)}>
            {nada}
            <span>{tl.sinLogo}</span>
            {!valor.foto && valor.logo === SIN_LOGO ? <Check size={18} aria-hidden={true} focusable={false} /> : null}
          </button>
          <label className="logo-buscar">
            <Search size={17} aria-hidden={true} focusable={false} />
            <input ref={buscador} type="search" value={q} placeholder={tl.buscar} aria-label={tl.buscar} autoComplete="off" onChange={(e) => setQ(e.target.value)} onKeyDown={(e) => e.key === "Enter" && e.preventDefault()} />
          </label>
          <div className="logo-lista">
            {banco && encontrados.length === 0 ? <p className="fm-vacio">{tl.sinComercios}</p> : null}
            {encontrados.slice(0, FILAS).map((c) => (
              <button key={c.id} type="button" className="logo-op" aria-pressed={valor.logo === c.id} onClick={() => elegir(c.id)}>
                <CirculoDeLogo logo={logoDeComercio(c)} clase="chico" />
                <span>{c.name}</span>
                {valor.logo === c.id ? <Check size={18} aria-hidden={true} focusable={false} /> : null}
              </button>
            ))}
          </div>
        </div>
      ) : null}
    </div>
  );
}
