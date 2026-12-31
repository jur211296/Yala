import "./dona.css";

/** La dona en SVG: un arco por trozo, con una raya de separación. Es un adorno: las cifras van siempre escritas al lado. */
export function Dona({ trozos, lado = 128 }: { trozos: readonly { color: string; porcentaje: number }[]; lado?: number }) {
  const r = 52;
  const c = 2 * Math.PI * r;
  const suma = trozos.reduce((n, x) => n + Math.max(0, x.porcentaje), 0) || 1;
  const raya = trozos.length > 1 ? 1.5 : 0;
  let acc = 0;
  return (
    <svg className="gest-dona" viewBox="0 0 128 128" width={lado} height={lado} aria-hidden={true} focusable={false}>
      <circle cx={64} cy={64} r={r} className="gest-dona-fondo" />
      {trozos.map((x, i) => {
        const largo = (Math.max(0, x.porcentaje) / suma) * c;
        const el = (
          <circle
            key={i}
            cx={64}
            cy={64}
            r={r}
            style={{ stroke: x.color }}
            strokeDasharray={`${Math.max(0, largo - raya)} ${c}`}
            strokeDashoffset={-acc}
            transform="rotate(-90 64 64)"
          />
        );
        acc += largo;
        return el;
      })}
    </svg>
  );
}
