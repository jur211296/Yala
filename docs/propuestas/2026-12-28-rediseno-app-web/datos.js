// Datos de muestra: una cuenta inventada, coherente entre pantallas. Hoy es lunes 28 de diciembre de 2026.
const HOY = 28, TC = 3.38;
const CAT = {
  Alimentación: ["comida", "#F59E0B"], Hogar: ["casa", "#6366F1"], Transporte: ["auto", "#0EA5E9"], Compras: ["ropa", "#D946EF"], Salud: ["salud", "#14B8A6"],
  Mascotas: ["mascota", "#F97316"], Ocio: ["cine", "#A855F7"], Suscripciones: ["tv", "#EC4899"], Ingresos: ["sueldo", "#22C55E"],
};
const ICO_SUB = { Supermercado: "super", Café: "cafe", Gasolina: "gas", Regalos: "regalo", Internet: "wifi", Servicios: "luz", Restaurantes: "comida" };
const CUENTAS = [
  { id: "bcp", n: "BCP Soles", tipo: "Cuenta de ahorros", s: 4812.4, d: "S/", ico: "banco", c: "#6063F1" },
  { id: "usd", n: "Ahorros USD", tipo: "Ahorro en dólares", s: 2206, d: "$", ico: "billete", c: "#16A34A" },
  { id: "visa", n: "Visa BBVA", tipo: "Tarjeta de crédito", s: -1240.5, d: "S/", ico: "tarjeta", c: "#DB2777" },
  { id: "efe", n: "Efectivo", tipo: "Billetera", s: 180, d: "S/", ico: "billete", c: "#D97706" },
];
let uid = 0;
const tx = (dia, n, cat, sub, cta, nec, imp, ia) => ({ id: ++uid, dia, n, cat, sub, cta, nec, imp, ia });
const TX = [
  tx(28, "Tostao", "Alimentación", "Café", "bcp", "Opcional", -9.5),
  tx(27, "Wong", "Alimentación", "Supermercado", "visa", "Esencial", -164.3),
  tx(27, "Cineplanet", "Ocio", "Cine", "visa", "Opcional", -42),
  tx(26, "Uber", "Transporte", "Taxis y apps", "visa", "Prioritaria", -18.5, 1),
  tx(26, "Tambo", "Alimentación", "Café", "efe", "Opcional", -14.2),
  tx(24, "Plaza Vea", "Alimentación", "Supermercado", "visa", "Esencial", -286.4),
  tx(24, "Regalos de Navidad", "Compras", "Regalos", "bcp", "Opcional", -180),
  tx(23, "Pardos Chicken", "Alimentación", "Restaurantes", "visa", "Opcional", -78, 1),
  tx(22, "Inkafarma", "Salud", "Farmacia", "bcp", "Esencial", -42.9),
  tx(21, "Repsol", "Transporte", "Gasolina", "visa", "Prioritaria", -120),
  tx(20, "Netflix", "Suscripciones", "Streaming", "bcp", "Opcional", -44.9),
  tx(19, "Metro", "Alimentación", "Supermercado", "visa", "Esencial", -98.7),
  tx(19, "Starbucks", "Alimentación", "Café", "visa", "Opcional", -16.5),
  tx(18, "Uber", "Transporte", "Taxis y apps", "visa", "Prioritaria", -22),
  tx(16, "Veterinaria San Borja", "Mascotas", "Veterinario", "bcp", "Esencial", -95),
  tx(15, "Gratificación", "Ingresos", "Bonos", "bcp", "", 2500),
  tx(15, "Luz del Sur", "Hogar", "Servicios", "bcp", "Esencial", -86.3),
  tx(14, "Isolina", "Alimentación", "Restaurantes", "visa", "Opcional", -112),
  tx(12, "Wong", "Alimentación", "Supermercado", "visa", "Esencial", -142.6),
  tx(11, "Starbucks", "Alimentación", "Café", "visa", "Opcional", -16.5),
  tx(10, "Movistar", "Hogar", "Internet", "bcp", "Esencial", -99),
  tx(8, "Uber", "Transporte", "Taxis y apps", "visa", "Prioritaria", -15.5),
  tx(6, "Plaza Vea", "Alimentación", "Supermercado", "visa", "Esencial", -121.8),
  tx(5, "Café de Lima", "Alimentación", "Café", "bcp", "Opcional", -12),
  tx(3, "Alquiler", "Hogar", "Alquiler", "bcp", "Esencial", -1500),
  tx(1, "Sueldo", "Ingresos", "Sueldo", "bcp", "", 5200),
];
// Noviembre: el acumulado por día (hasta el 28 van S/ 3,412) y lo de cada categoría a esa misma altura.
const NOV = [0, 38, 1538, 1560, 1702, 1702, 1734, 1801, 1801, 1940, 1962, 2071, 2071, 2114, 2240, 2325, 2341, 2341, 2468, 2490, 2622, 2622, 2701, 2846, 2860, 3018, 3174, 3412, 3440, 3560];
const NOV_CAT = { Hogar: 1690, Alimentación: 968, Transporte: 232, Mascotas: 139, Ocio: 130, Compras: 120, Salud: 88, Suscripciones: 45 };
const REP = { Hogar: [1702, 1690], Alimentación: [905, 1064], Transporte: [251, 246], Compras: [64, 136], Mascotas: [0, 139], Ocio: [96, 152], Salud: [197, 88], Suscripciones: [45, 45] };
const MESES = [["jul", 7700, 3120], ["ago", 5200, 3390], ["set", 5200, 2980], ["oct", 5200, 3260], ["nov", 5200, 3560]];
const PRES = [
  { id: "super", n: "Supermercado", ico: "super", c: "#F59E0B", tope: 800, f: (t) => t.sub === "Supermercado" },
  { id: "salir", n: "Restaurantes y café", ico: "comida", c: "#F59E0B", tope: 320, f: (t) => t.sub === "Restaurantes" || t.sub === "Café" },
  { id: "transp", n: "Transporte", ico: "auto", c: "#0EA5E9", tope: 250, f: (t) => t.cat === "Transporte" },
  { id: "sus", n: "Suscripciones", ico: "tv", c: "#EC4899", tope: 80, f: (t) => t.cat === "Suscripciones" },
];
const PAGOS = [
  { m: 12, d: 29, n: "Spotify", ico: "audifonos", c: "#EC4899", imp: 23.9, r: "Cada mes" },
  { m: 12, d: 30, n: "Gimnasio", ico: "salud", c: "#14B8A6", imp: 129, r: "Cada mes" },
  { m: 1, d: 3, n: "Alquiler", ico: "casa", c: "#6366F1", imp: 1500, r: "Cada mes" },
  { m: 1, d: 5, n: "Laptop · cuota 4 de 12", ico: "laptop", c: "#0EA5E9", imp: 234.34, r: "Visa BBVA" },
];
const PAGADOS = [[3, "Alquiler", 1500], [10, "Movistar", 99], [15, "Luz del Sur", 86.3], [20, "Netflix", 44.9]];
const CUOTAS = [
  { n: "Laptop Lenovo", ico: "laptop", c: "#0EA5E9", van: 3, de: 12, mes: 234.34, total: 2400, nota: "Incluye S/ 412.08 de interés" },
  { n: "Sillón", ico: "casa", c: "#6366F1", van: 2, de: 6, mes: 200, total: 1200, nota: "Sin intereses" },
];
const VENTAS = [{ n: "Bicicleta a Diego", ico: "persona", c: "#14B8A6", van: 1, de: 3, mes: 300, total: 900, nota: "La próxima cuota es el 10 de enero" }];
const METAS = [
  { n: "Viaje a Japón", ico: "avion", c: "#0E9F8A", va: 3600, de: 9000, pie: "Con S/ 600 al mes llegas en septiembre de 2027.", mes: 600 },
  { n: "Fondo de emergencia", ico: "escudo", c: "#6366F1", va: 5400, de: 6000, pie: "Te faltan S/ 600. Con S/ 300 al mes llegas en febrero.", mes: 300 },
];
const GRUPOS = [
  { id: "cusco", n: "Viaje a Cusco", ico: "avion", c: "#0E9F8A", gente: ["Tú", "Luis", "Sofía"], saldos: [["Sofía", 590], ["Luis", 446]],
    gastos: [["Hotel en San Blas", "Pagaste tú", 1260, "10 dic", 840], ["Entradas a Machu Picchu", "Pagaste tú", 456, "11 dic", 304], ["Cena en Cicciolina", "Pagó Luis", 234, "11 dic", -78], ["Taxi al aeropuerto", "Pagó Sofía", 90, "13 dic", -30]] },
  { id: "depa", n: "Depa Barranco", ico: "casa", c: "#6366F1", gente: ["Tú", "Marta"], saldos: [["Marta", -126.5]],
    gastos: [["Compra de la semana", "Pagó Marta", 253, "26 dic", -126.5]] },
  { id: "cumple", n: "Cumpleaños de Diego", ico: "regalo", c: "#D946EF", gente: ["Tú", "Diego", "Luis", "Marta"], saldos: [],
    gastos: [["Torta y globos", "Pagaste tú", 160, "5 dic", 120]] },
];
const BORR = () => [
  { id: "b1", n: "Rappi", cat: "Alimentación", sub: "Restaurantes", cta: "visa", nec: "Opcional", imp: -38.9, dia: 28, de: "Correo del banco", ico: "correo" },
  { id: "b2", n: "Uber", cat: null, sub: null, cta: "visa", nec: "", imp: -18.9, dia: 27, de: "Apple Pay", ico: "tarjeta", sug: [["Transporte", "Taxis y apps", "Prioritaria"], ["Alimentación", "Restaurantes", "Opcional"]] },
  { id: "b3", n: "Librería Crisol", cat: null, sub: null, cta: "bcp", nec: "", imp: -64, dia: 26, de: "Foto del recibo", ico: "camara", sug: [["Compras", "Libros", "Opcional"], ["Compras", "Regalos", "Opcional"]] },
];
