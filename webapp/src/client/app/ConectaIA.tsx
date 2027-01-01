/**
 * «Apunta desde tu IA» en la Bandeja vacía (`ConectaTuIAInboxCard` de la app): la tarjeta y, en una hoja, los pasos para conectar
 * Claude, ChatGPT o Grok con la dirección del conector. Sale mientras ninguna IA haya apuntado nada. Las conexiones hechas se ven y se
 * quitan en Ajustes › «Tu IA» (`ajustes/TuIA.tsx`), que usa los mismos pasos.
 */
import { useState } from "react";
import { Check, Copy, Sparkles, X } from "lucide-react";
import { texts } from "../i18n";
import { tConectaIA as tx } from "../i18n/areas/conecta-ia";
import { direccionDelConector } from "./bandejaMotor";
import { NOMBRES_DE_IA, type CualIA } from "./ajustes/iaVistas";
import { Hoja } from "./Hoja";

export type { CualIA };
const t = texts();
export const IAS = Object.entries(NOMBRES_DE_IA) as [CualIA, string][];

export function ConectaIA() {
  const [abierta, setAbierta] = useState(false);
  return (
    <section className="cd band-ia" aria-labelledby="band-ia-h">
      <Sparkles aria-hidden={true} focusable={false} />
      <div>
        <h2 id="band-ia-h">{tx.tarjeta}</h2>
        <p>{tx.tarjetaTexto}</p>
      </div>
      <button className="btn-s" type="button" onClick={() => setAbierta(true)}>
        {tx.conectar}
      </button>
      {abierta ? <HojaConecta onCerrar={() => setAbierta(false)} /> : null}
    </section>
  );
}

/** Los pasos de una IA, con la dirección para copiarla en el segundo. */
export function PasosDeIA({ ia }: { ia: CualIA }) {
  const [copiada, setCopiada] = useState(false);
  const direccion = direccionDelConector(window.location.hostname);
  const copiar = async () => {
    try {
      await navigator.clipboard.writeText(direccion);
      setCopiada(true);
    } catch {
      // Sin permiso para copiar: la dirección está a la vista y se puede seleccionar.
      setCopiada(false);
    }
  };
  return (
    <>
      {ia === "chatgpt" ? <p className="bd-pista">{tx.notaChatGPT}</p> : null}
      <ol className="band-ia-pasos">
        {tx.pasos[ia].map((paso, i) => (
          <li key={paso}>
            {paso}
            {i === 1 ? (
              <span className="band-ia-dir">
                <code>{direccion}</code>
                <button className="btn-s" type="button" onClick={() => void copiar()} aria-label={copiada ? tx.copiada : tx.copiarPista}>
                  {copiada ? <Check aria-hidden={true} focusable={false} /> : <Copy aria-hidden={true} focusable={false} />}
                  {copiada ? tx.copiada : tx.copiar}
                </button>
              </span>
            ) : null}
          </li>
        ))}
      </ol>
    </>
  );
}

function HojaConecta({ onCerrar }: { onCerrar: () => void }) {
  const [ia, setIa] = useState<CualIA>("claude");
  return (
    <Hoja className="band-ia-hoja" etiquetadaPor="conecta-t" onClose={onCerrar}>
      <div className="det-h">
        <h2 id="conecta-t">{tx.titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="bd-pista">{tx.texto}</p>
      <span className="seg seg3" role="group" aria-label={tx.como}>
        {IAS.map(([id, nombre]) => (
          <button key={id} type="button" aria-pressed={ia === id} onClick={() => setIa(id)}>
            {nombre}
          </button>
        ))}
      </span>
      <PasosDeIA ia={ia} />
      <p className="bd-pista">{tx.pie}</p>
    </Hoja>
  );
}
