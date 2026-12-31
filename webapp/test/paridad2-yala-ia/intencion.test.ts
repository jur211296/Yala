/** BAN-08 y BAN-41: lo que la página entiende de una frase, sin red. */
import { TEXTOS } from "../../src/client/i18n/areas/yala-ia";
import { describe, expect, it } from "vitest";
import { descripcionDelGasto, intencionDe, monedaDicha, montoDicho, numeroEscrito, type Catalogo } from "../../src/client/app/yala-ia/intencion";

const sub = (id: string, nombre: string) => ({ id, nombre, oculta: false });
const CAT: Catalogo = {
  idioma: "es-419",
  divisa: "PEN",
  divisas: ["PEN"],
  categorias: [
    { id: "ali", nombre: "Alimentación", es_ingreso: false, oculta: false, subcategorias: [sub("rest", "Restaurantes"), sub("sup", "Supermercados")] },
    { id: "tra", nombre: "Transporte", es_ingreso: false, oculta: false, subcategorias: [sub("taxi", "Taxis y apps"), sub("gas", "Combustible")] },
    { id: "mas", nombre: "Mascotas", es_ingreso: false, oculta: false, subcategorias: [sub("vet", "Veterinario")] },
    { id: "ing", nombre: "Ingresos", es_ingreso: true, oculta: false, subcategorias: [sub("sue", "Sueldo")] },
  ],
  grupos: [
    { id: "g1", nombre: "Viaje a Cusco", archivado: false, personas: [{ nombre: "Ana Pérez" }] },
    { id: "g2", nombre: "Casa", archivado: false, personas: [{ nombre: "Luis" }] },
  ],
};
const de = (t: string) => intencionDe(t, CAT);

describe("anotar o preguntar", () => {
  it.each(["Almuerzo 25", "Taxi 18 y café 9", "hoy gasté 50 en mercado", "registra 30 soles de gasolina", "compré pan por 12", "anota 100 USD de salario", "log 25 dollars for coffee", "I spent 50 on groceries today", "S/ 18.50 taxi", "café 9", "hoy gasté 50 en mercado y 30 en gasolina", "Mittagessen 12,50 €", "j'ai payé 20 euros au restaurant"])("«%s» es para anotar", (t) => {
    expect(de(t)).toEqual({ tipo: "registrar" });
  });

  it.each(["¿En qué gasté más?", "cuánto gasté en mercado este mes", "cómo voy con mis presupuestos", "puedo gastar 500 en unas zapatillas", "me alcanza para un viaje de 3000 el próximo mes", "can I afford a 200 dollar dinner", "how much did I spend on food?", "¿Gasté más de 500 en taxis?"])("«%s» es una pregunta", (t) => {
    expect(de(t)).toEqual({ tipo: "preguntar" });
  });

  it("un monto sin verbo se pregunta, como en el iPhone", () => expect(de("50 soles en mercado")).toEqual({ tipo: "ambiguo" }));

  it.each(["gasté demasiado en restaurantes", "tengo poca plata", "gastos de los últimos 30 días", "viaje 2025", "top 5 gastos", "compara enero y febrero", "gasté 200 más que el mes pasado", "dame 3 consejos", "Hola"])("«%s» lo decide el modelo", (t) => {
    expect(de(t)).toEqual({ tipo: "duda" });
  });
});

describe("crear", () => {
  it("«Crea un presupuesto de 600 para comida al mes»: monto, período y toda la categoría", () => {
    expect(de("Crea un presupuesto de 600 para comida al mes")).toEqual({ tipo: "crear", que: "presupuesto", dicho: { monto: 600, periodo: "monthly", subcategorias: ["rest", "sup"], nombre: "Alimentación" } });
  });
  it("una subcategoría dicha por su nombre entra sola", () => {
    expect(de("quiero un presupuesto semanal de 80 dólares para combustible")).toEqual({ tipo: "crear", que: "presupuesto", dicho: { divisa: "USD", monto: 80, periodo: "weekly", subcategorias: ["gas"], nombre: "Combustible" } });
  });
  it("pagos planificados: nombre, monto, frecuencia y día", () => {
    expect(de("Recuérdame pagar el alquiler de 1,200 soles el 5 de cada mes")).toEqual({ tipo: "crear", que: "pago", dicho: { divisa: "PEN", monto: 1200, frecuencia: "monthly", dia: 5, nombre: "Alquiler" } });
    expect(de("pago gimnasio 90 cada 2 semanas")).toMatchObject({ que: "pago", dicho: { frecuencia: "weekly", cada: 2, monto: 90, nombre: "Gimnasio" } });
  });
  it("cuentas, y no la de la luz ni un registro en una cuenta", () => {
    expect(de("Crea una cuenta de ahorros en dólares llamada Viajes con 500")).toEqual({ tipo: "crear", que: "cuenta", dicho: { divisa: "USD", tipoDeCuenta: "Cuenta de ahorros", nombre: "Viajes", monto: 500 } });
    expect(de("nueva tarjeta con límite de 5000")).toEqual({ tipo: "crear", que: "cuenta", dicho: { tipoDeCuenta: "Tarjeta de crédito" } });
    expect(de("Agrega 20 soles a la cuenta BCP")).toEqual({ tipo: "registrar" });
  });
  it("categorías y subcategorías", () => {
    expect(de("Crea la categoría Plantas con macetas y abono")).toMatchObject({ que: "categoria", dicho: { nombre: "Plantas", nombres: ["Macetas", "Abono"], esSubcategoria: false } });
    expect(de("agrega una subcategoría Juguetes en Mascotas")).toMatchObject({ que: "categoria", dicho: { esSubcategoria: true, categoria: "mas", nombre: "Juguetes" } });
  });
  it("favoritos", () => {
    expect(de("Crea un favorito de gasto llamado Café de la mañana de 9 soles")).toMatchObject({ que: "favorito", dicho: { tipoDeFavorito: "gasto", monto: 9 } });
  });
  it("grupos: crear uno, un gasto de grupo y una deuda de antes", () => {
    expect(de("nuevo grupo para el viaje a Cusco")).toMatchObject({ que: "grupo", dicho: { nombre: "Viaje a Cusco" } });
    expect(de("pagué 120 de la cena con Ana")).toEqual({ tipo: "crear", que: "gasto_de_grupo", dicho: { monto: 120, grupo: "g1", nombre: "Cena", personas: ["@me", "Ana"] } });
    expect(de("gasto de grupo de 60 en Casa por la luz")).toMatchObject({ que: "gasto_de_grupo", dicho: { monto: 60, grupo: "g2" } });
    expect(de("Luis me debía 50 de antes")).toMatchObject({ que: "deuda_de_antes", dicho: { monto: 50 } });
  });
  it("mirar lo que ya hay no es crear", () => {
    expect(de("quiero ver mis presupuestos")).toEqual({ tipo: "duda" });
    expect(de("¿cuánto me queda del presupuesto de comida?")).toEqual({ tipo: "preguntar" });
  });
});

describe("las piezas", () => {
  it("números, montos y monedas", () => {
    expect(["1,200.50", "1.200,50", "1,200", "12,5"].map(numeroEscrito)).toEqual([1200.5, 1200.5, 1200, 12.5]);
    expect(montoDicho("2 mil en 3 cuotas")).toBe(2000);
    expect(montoDicho("cada 2 semanas")).toBeNull();
    expect(monedaDicha("30 pesos", "MXN")).toBe("MXN");
    expect(monedaDicha("30 pesos", "PEN")).toBeNull();
    expect(monedaDicha("$30", "PEN")).toBeNull();
  });
  it("qué fue un gasto de grupo", () => {
    expect(descripcionDelGasto("90 del taxi, divídelo entre todos", null)).toBe("Taxi");
    expect(descripcionDelGasto("la cena de 120 con Ana", null)).toBe("Cena");
  });
});

describe("los ejemplos de «Cómo pedirle cosas» hacen lo que prometen", () => {
  const catalogo = (idioma: string) => ({ idioma, divisa: "PEN", divisas: ["PEN"], categorias: [], grupos: [] });
  const lee = (texto: string, idioma = "es") => intencionDe(texto, catalogo(idioma));

  it("en los 16 idiomas: lo de anotar no abre un formulario, lo de preguntar no registra, y lo de crear no es un registro", () => {
    for (const [idioma, t] of Object.entries(TEXTOS)) {
      for (const e of t.anotarBien) expect(["registrar", "duda"], `${idioma}: ${e.texto}`).toContain(lee(e.texto, idioma).tipo);
      for (const e of t.preguntarBien) expect(["preguntar", "duda"], `${idioma}: ${e.texto}`).toContain(lee(e.texto, idioma).tipo);
      for (const e of t.crearBien) expect(["crear", "duda"], `${idioma}: ${e.texto}`).toContain(lee(e.texto, idioma).tipo);
    }
  });

  it("«cada día 1» es una vez al mes, y «cada día» sigue siendo diario", () => {
    expect(lee("Recuérdame pagar el alquiler de 1500 cada día 1")).toMatchObject({ que: "pago", dicho: { frecuencia: "monthly", dia: 1, monto: 1500, nombre: "Alquiler" } });
    expect(lee("Recuérdame pagar 5 del estacionamiento cada día")).toMatchObject({ que: "pago", dicho: { frecuencia: "daily", monto: 5 } });
  });

  it("en japonés y chino, «3万» son 30 000", () => {
    expect(lee("食費の予算を月3万円で作って", "ja")).toMatchObject({ que: "presupuesto", dicho: { monto: 30_000 } });
    expect(lee("毎月1日に家賃8万円を払うようリマインドして", "ja")).toMatchObject({ que: "pago", dicho: { monto: 80_000, dia: 1, frecuencia: "monthly" } });
  });

  it("un recordatorio de pago en alemán", () => {
    expect(lee("Erinnere mich, die Miete von 1500 an jedem 1. zu zahlen", "de")).toMatchObject({ que: "pago", dicho: { monto: 1500, dia: 1 } });
  });
});
