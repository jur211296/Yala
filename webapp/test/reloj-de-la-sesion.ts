/**
 * El vencimiento de la sesión falsa se mide con el reloj que la emite, no con el de la máquina (YAL-844). `jose` compara
 * `exp` con la fecha real; las pruebas viven en un reloj fijo, así que el día en que el real lo alcanzaba todo daba 401.
 *
 * Las claves de `FakeSupabase` llevan su reloj (`jwks.reloj`): con ellas, el verificador de producción —el mismo,
 * con su firma, su emisor y su vencimiento— pregunta la hora a ese reloj. Con otras claves, `jose` tal cual.
 */
import { vi } from "vitest";

vi.mock("jose", async (original) => {
  const jose = await original<typeof import("jose")>();
  const jwtVerify = (raw: string, claves: unknown, opciones: object = {}) => {
    const reloj = (claves as { reloj?: () => number }).reloj;
    return jose.jwtVerify(raw, claves as never, reloj ? { ...opciones, currentDate: new Date(reloj() * 1000) } : opciones);
  };
  return { ...jose, jwtVerify };
});
