/** Qué monedas salen arriba al elegir la de una cuenta, y cuándo se ofrece verla en el Panel (`SecondaryCurrencySuggestionLogic`; CTA-46). */
const MAX_SECUNDARIAS = 2;

/** Tu moneda principal, las secundarias y la elegida, sin repetir (`AsistenteCuentaLogica.opcionesDeMoneda`). */
export function tusMonedas(principal: string | null, secundarias: readonly string[], elegida?: string): string[] {
  return [...new Set([principal, ...secundarias, elegida].map((c) => (c ?? "").trim().toUpperCase()).filter(Boolean))];
}

export type Sugerencia = { nueva: string; principal: string; actuales: string[] };

/** `null`: es la principal o ya la ves. Con dos puestas, se ofrece cambiar una. */
export function sugerirSecundaria(nueva: string, principal: string | null, secundarias: readonly string[]): Sugerencia | null {
  if (!principal || nueva === principal || secundarias.includes(nueva)) return null;
  return { nueva, principal, actuales: secundarias.length < MAX_SECUNDARIAS ? [] : secundarias.slice(0, MAX_SECUNDARIAS) };
}
