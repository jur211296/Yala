/** Una IA conectada, como la cuenta el conector (`PublicConnection`). */
export interface IAConectada {
  id: string;
  /** «Claude», «ChatGPT», «Grok», «Cursor»; `null` si el conector no la reconoce. */
  ia: string | null;
  /** El dominio al que vuelve el acceso. */
  vuelta: string | null;
  /** Está en la computadora de la persona (Claude Code, Claude Desktop). */
  local: boolean;
  /** Segundos Unix. */
  conectadaEl: number;
}
