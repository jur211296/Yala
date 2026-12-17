import { describe, expect, it } from "vitest";
import { quitarPrefijoPasarela } from "../../src/mail/read";

// Card YAL-363: «IZI* Beik Cafe» salió sin limpiar aunque el prompt pide quitar los prefijos de pasarela. El gateway los
// quita de forma determinista al armar `merchantName`. La misma tabla corre en la app (`YalaTests/PrefijoPasarela/`).

describe("quitarPrefijoPasarela", () => {
  it("el caso real: «IZI* Beik Cafe» → «Beik Cafe», con y sin espacio, en minúsculas", () => {
    expect(quitarPrefijoPasarela("IZI* Beik Cafe")).toBe("Beik Cafe");
    expect(quitarPrefijoPasarela("IZI*Beik Cafe")).toBe("Beik Cafe");
    expect(quitarPrefijoPasarela("izi* beik cafe")).toBe("beik cafe");
    expect(quitarPrefijoPasarela("  IZI *  Beik Cafe ")).toBe("Beik Cafe");
  });

  it.each([
    ["DP*Starbucks Coffee", "Starbucks Coffee"],
    ["MP*BENINO", "BENINO"],
    ["MPOS*Bodega Juanita", "Bodega Juanita"],
    ["PAYPAL *SPOTIFY", "SPOTIFY"],
    ["SQ *BLUE BOTTLE", "BLUE BOTTLE"],
    ["DLC*UBER RIDES", "UBER RIDES"],
    ["TSP*Cineplanet", "Cineplanet"],
    ["PAY*Netflix", "Netflix"],
    ["PAGO*Luz del Sur", "Luz del Sur"],
    ["TST* La Lucha", "La Lucha"],
    ["WPY*Hotel Lima", "Hotel Lima"],
    ["POS WONG SAN ISIDRO", "WONG SAN ISIDRO"],
    ["PAYPAL *SQ *CAFE", "CAFE"],
  ])("quita el prefijo de %s", (entrada, salida) => {
    expect(quitarPrefijoPasarela(entrada)).toBe(salida);
  });

  it.each([
    "Pago Efectivo",
    "Mercado Pago",
    "Payless",
    "PAYPAL",
    "Paypal Holdings",
    "Pos Hostal",
    "POS",
    "UBER *TRIP",
    "RAPPI*RESTAURANTES",
    "IZI*",
    "IZI* 1234",
    "Spotify",
    "Beik Cafe",
  ])("no toca %s", (nombre) => {
    expect(quitarPrefijoPasarela(nombre)).toBe(nombre);
  });
});
