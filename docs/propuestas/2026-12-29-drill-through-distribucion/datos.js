// Datos de muestra: los de la siembra «realista» de Yala Dev, los mismos de las capturas. No son de ninguna persona.
const CATS = {
 "Finanzas": {
  "color": "#6366F1",
  "icono": "banknote.fill",
  "ingreso": false,
  "subs": {
   "Seguros": {
    "i": "shield.fill",
    "n": "esencial"
   }
  }
 },
 "Alimentación": {
  "color": "#22C55E",
  "icono": "cart.fill",
  "ingreso": false,
  "subs": {
   "Delivery": {
    "i": "takeoutbag.and.cup.and.straw.fill",
    "n": "opcional"
   },
   "Restaurantes": {
    "i": "fork.knife",
    "n": "opcional"
   },
   "Supermercados y tiendas": {
    "i": "basket.fill",
    "n": "esencial"
   }
  }
 },
 "Personal": {
  "color": "#A855F7",
  "icono": "person.fill",
  "ingreso": false,
  "subs": {
   "Fitness y actividad física": {
    "i": "figure.run",
    "n": "prioritaria"
   },
   "Salud y atención médica": {
    "i": "stethoscope",
    "n": "esencial"
   },
   "Telefonía y comunicaciones": {
    "i": "phone.fill",
    "n": "esencial"
   },
   "Belleza y estética": {
    "i": "comb.fill",
    "n": "prioritaria"
   },
   "Suscripciones de utilidad": {
    "i": "app.badge.fill",
    "n": "prioritaria"
   }
  }
 },
 "Compras": {
  "color": "#F59E0B",
  "icono": "bag.fill",
  "ingreso": false,
  "subs": {
   "Regalos y detalles": {
    "i": "gift.fill",
    "n": "opcional"
   },
   "Ropa y calzado": {
    "i": "tshirt.fill",
    "n": "prioritaria"
   },
   "Cuidado personal y belleza": {
    "i": "sparkles",
    "n": "prioritaria"
   },
   "Tecnología y accesorios": {
    "i": "laptopcomputer",
    "n": "prioritaria"
   },
   "Otros": {
    "i": "ellipsis.circle.fill",
    "n": "opcional"
   }
  }
 },
 "Entretenimiento": {
  "color": "#FF0080",
  "icono": "sparkles",
  "ingreso": false,
  "subs": {
   "Streaming y plataformas": {
    "i": "play.tv.fill",
    "n": "prioritaria"
   },
   "Viajes y vacaciones": {
    "i": "airplane",
    "n": "opcional"
   },
   "Hobbies y gaming": {
    "i": "gamecontroller.fill",
    "n": "opcional"
   },
   "Deportes y recreación": {
    "i": "sportscourt.fill",
    "n": "opcional"
   },
   "Bares y salidas sociales": {
    "i": "wineglass.fill",
    "n": "opcional"
   },
   "Espectáculos y eventos": {
    "i": "ticket.fill",
    "n": "opcional"
   }
  }
 },
 "Vehículo": {
  "color": "#64748B",
  "icono": "car.side.fill",
  "ingreso": false,
  "subs": {
   "Combustible": {
    "i": "fuelpump.fill",
    "n": "esencial"
   }
  }
 },
 "Ingresos": {
  "color": "#14B8A6",
  "icono": "arrow.down.circle.fill",
  "ingreso": true,
  "subs": {
   "Salario": {
    "i": "briefcase.fill",
    "n": "sin"
   },
   "Facturación y freelance": {
    "i": "doc.text.fill",
    "n": "sin"
   }
  }
 },
 "Mascotas y animales": {
  "color": "#84CC16",
  "icono": "pawprint.fill",
  "ingreso": false,
  "subs": {
   "Accesorios y juguetes": {
    "i": "tennisball.fill",
    "n": "opcional"
   },
   "Salud veterinaria": {
    "i": "cross.vial.fill",
    "n": "esencial"
   },
   "Servicios y cuidados": {
    "i": "scissors",
    "n": "prioritaria"
   }
  }
 },
 "Hogar": {
  "color": "#475569",
  "icono": "house.fill",
  "ingreso": false,
  "subs": {
   "Servicios del hogar": {
    "i": "bolt.fill",
    "n": "esencial"
   },
   "Alquiler o hipoteca": {
    "i": "key.fill",
    "n": "esencial"
   }
  }
 },
 "Transporte": {
  "color": "#0EA5E9",
  "icono": "car.fill",
  "ingreso": false,
  "subs": {
   "Transporte público": {
    "i": "bus.fill",
    "n": "esencial"
   },
   "Taxis y apps": {
    "i": "car.fill",
    "n": "prioritaria"
   }
  }
 }
};
const ETIQUETAS = {"Trabajo": "#0A84FF", "Vacaciones": "#FF9F0A", "Compartido": "#30D158", "Fijo": "#5E5CE6", "Urgente": "#FF375F"};
// [fecha, importe, categoría, subcategoría, descripción, cuenta, etiquetas]
const TX = [
["2026-12-31", -15.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-30", -125.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-12-30", -16.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal"],
["2026-12-29", -8.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Compartido"]],
["2026-12-29", -118.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-12-28", -21.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-28", -180.0, "Finanzas", "Seguros", "Seguro mensual", "Cuenta Principal", ["Fijo"]],
["2026-12-27", -362.0, "Entretenimiento", "Viajes y vacaciones", "Vuelo", "Cuenta Principal", ["Vacaciones"]],
["2026-12-27", -113.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal"],
["2026-12-27", -29.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-12-27", -87.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal", ["Fijo"]],
["2026-12-27", -177.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal", ["Trabajo"]],
["2026-12-26", -130.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-12-26", -19.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-12-26", -28.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-12-26", -107.0, "Alimentación", "Restaurantes", "Cena", "Cuenta Principal"],
["2026-12-25", -99.0, "Mascotas y animales", "Salud veterinaria", null, "Cuenta Principal"],
["2026-12-25", -129.0, "Compras", "Regalos y detalles", null, "Cuenta Principal"],
["2026-12-25", -26.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-25", -177.0, "Alimentación", "Supermercados y tiendas", "Despensa", "Cuenta Principal", ["Trabajo"]],
["2026-12-25", -90.0, "Hogar", "Servicios del hogar", "Internet fibra", "Cuenta Principal", ["Fijo"]],
["2026-12-24", -107.0, "Compras", "Tecnología y accesorios", null, "Cuenta Principal"],
["2026-12-24", -19.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal"],
["2026-12-24", -107.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-12-23", -68.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal"],
["2026-12-23", -9.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Trabajo", "Vacaciones"]],
["2026-12-22", -31.0, "Entretenimiento", "Deportes y recreación", null, "Cuenta Principal"],
["2026-12-22", -15.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Fijo"]],
["2026-12-22", -178.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal", ["Compartido"]],
["2026-12-22", -10.0, "Personal", "Suscripciones de utilidad", "iCloud+", "Cuenta Principal"],
["2026-12-21", -6.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-20", 2945.2, "Ingresos", "Facturación y freelance", "Proyecto freelance", "Ahorros USD", ["Trabajo"]],
["2026-12-20", -62.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal"],
["2026-12-20", -171.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-12-20", -105.0, "Hogar", "Servicios del hogar", "Luz y agua", "Cuenta Principal", ["Fijo"]],
["2026-12-20", -45.0, "Entretenimiento", "Streaming y plataformas", "Netflix", "Cuenta Principal"],
["2026-12-19", -487.0, "Entretenimiento", "Viajes y vacaciones", "Hotel", "Cuenta Principal", ["Vacaciones"]],
["2026-12-19", -29.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-19", -43.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal", ["Trabajo", "Urgente"]],
["2026-12-19", -89.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-12-18", -135.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal"],
["2026-12-18", -27.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-12-18", -40.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal"],
["2026-12-18", -145.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-12-18", -18.0, "Entretenimiento", "Streaming y plataformas", "Spotify", "Cuenta Principal"],
["2026-12-17", -7.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Compartido"]],
["2026-12-17", -33.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-12-16", -13.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-15", -64.0, "Entretenimiento", "Hobbies y gaming", null, "Cuenta Principal"],
["2026-12-15", -7.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-12-15", -167.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal", ["Vacaciones"]],
["2026-12-15", -60.0, "Personal", "Telefonía y comunicaciones", "Plan celular", "Cuenta Principal", ["Fijo"]],
["2026-12-14", -22.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-13", -32.0, "Compras", "Tecnología y accesorios", null, "Cuenta Principal"],
["2026-12-13", -117.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-12-13", -22.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-12-13", -55.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-12-13", -190.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal"],
["2026-12-12", -129.0, "Compras", "Regalos y detalles", null, "Cuenta Principal"],
["2026-12-12", -110.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-12-12", -5.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-11", -61.0, "Vehículo", "Combustible", "Gasolina", "Cuenta Principal"],
["2026-12-11", -21.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal"],
["2026-12-11", -57.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-12-11", -63.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-12-10", -15.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-10", -30.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal", ["Compartido", "Fijo", "Trabajo"]],
["2026-12-09", -22.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-09", -20.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal", ["Vacaciones"]],
["2026-12-09", -34.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-12-08", -179.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-12-08", -9.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal"],
["2026-12-08", -135.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-12-07", -106.0, "Compras", "Ropa y calzado", null, "Cuenta Principal"],
["2026-12-07", -16.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal", ["Trabajo"]],
["2026-12-07", -31.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal"],
["2026-12-06", -93.0, "Mascotas y animales", "Accesorios y juguetes", null, "Cuenta Principal"],
["2026-12-06", -132.0, "Entretenimiento", "Deportes y recreación", null, "Cuenta Principal"],
["2026-12-06", -60.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-12-06", -112.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-12-06", -185.0, "Alimentación", "Supermercados y tiendas", "Despensa", "Cuenta Principal"],
["2026-12-05", -410.0, "Entretenimiento", "Viajes y vacaciones", "Vuelo", "Cuenta Principal", ["Vacaciones"]],
["2026-12-05", -108.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-12-05", -7.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-05", -34.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal"],
["2026-12-05", -62.0, "Alimentación", "Restaurantes", "Brunch", "Cuenta Principal"],
["2026-12-05", -2200.0, "Hogar", "Alquiler o hipoteca", "Alquiler", "Cuenta Principal", ["Fijo"]],
["2026-12-04", -115.0, "Mascotas y animales", "Salud veterinaria", null, "Cuenta Principal", ["Compartido"]],
["2026-12-04", -62.0, "Personal", "Salud y atención médica", null, "Cuenta Principal", ["Vacaciones"]],
["2026-12-04", -30.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-12-04", -41.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-12-04", -198.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-12-03", -28.0, "Entretenimiento", "Hobbies y gaming", null, "Cuenta Principal"],
["2026-12-03", -22.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal", ["Compartido"]],
["2026-12-03", -47.0, "Alimentación", "Delivery", "Pedido a domicilio", "Cuenta Principal"],
["2026-12-03", -150.0, "Personal", "Fitness y actividad física", "Gimnasio mensual", "Cuenta Principal"],
["2026-12-02", -64.0, "Entretenimiento", "Hobbies y gaming", null, "Cuenta Principal"],
["2026-12-02", -11.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal", ["Trabajo"]],
["2026-12-01", -21.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Compartido"]],
["2026-12-01", -32.0, "Alimentación", "Delivery", "Pedido a domicilio", "Cuenta Principal"],
["2026-12-01", -56.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-12-01", 8500.0, "Ingresos", "Salario", "Sueldo mensual", "Cuenta Principal", ["Trabajo"]],
["2026-11-30", -14.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-29", -67.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-11-28", -79.0, "Vehículo", "Combustible", "Gasolina", "Cuenta Principal"],
["2026-11-28", -128.0, "Entretenimiento", "Deportes y recreación", null, "Cuenta Principal"],
["2026-11-28", -22.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-11-28", -49.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal"],
["2026-11-28", -113.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal", ["Trabajo"]],
["2026-11-28", -180.0, "Finanzas", "Seguros", "Seguro mensual", "Cuenta Principal", ["Fijo"]],
["2026-11-27", -199.0, "Compras", "Ropa y calzado", null, "Cuenta Principal"],
["2026-11-27", -9.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Trabajo"]],
["2026-11-27", -44.0, "Alimentación", "Restaurantes", "Brunch", "Cuenta Principal"],
["2026-11-27", -52.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-11-26", -24.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal", ["Urgente"]],
["2026-11-26", -26.0, "Alimentación", "Delivery", "Pedido a domicilio", "Cuenta Principal", ["Compartido"]],
["2026-11-25", -19.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-25", -38.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-11-25", -125.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal", ["Vacaciones"]],
["2026-11-25", -90.0, "Hogar", "Servicios del hogar", "Internet fibra", "Cuenta Principal", ["Fijo"]],
["2026-11-24", -9.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-24", -145.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal", ["Compartido"]],
["2026-11-23", -60.0, "Compras", "Tecnología y accesorios", null, "Cuenta Principal"],
["2026-11-23", -16.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-11-22", -120.0, "Personal", "Belleza y estética", null, "Cuenta Principal", ["Urgente"]],
["2026-11-22", -91.0, "Compras", "Regalos y detalles", null, "Cuenta Principal", ["Trabajo"]],
["2026-11-22", -45.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-11-22", -72.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal"],
["2026-11-22", -10.0, "Personal", "Suscripciones de utilidad", "iCloud+", "Cuenta Principal"],
["2026-11-21", -48.0, "Entretenimiento", "Hobbies y gaming", null, "Cuenta Principal"],
["2026-11-21", -20.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-11-21", -64.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-11-20", -152.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-11-20", -15.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-11-20", -47.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-11-20", -122.0, "Alimentación", "Supermercados y tiendas", "Despensa", "Cuenta Principal"],
["2026-11-20", -150.0, "Hogar", "Servicios del hogar", "Agua", "Cuenta Principal", ["Fijo"]],
["2026-11-20", -45.0, "Entretenimiento", "Streaming y plataformas", "Netflix", "Cuenta Principal"],
["2026-11-19", -69.0, "Vehículo", "Combustible", "Gasolinera", "Cuenta Principal"],
["2026-11-19", -23.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-18", -219.0, "Personal", "Salud y atención médica", null, "Cuenta Principal"],
["2026-11-18", -14.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-18", -18.0, "Entretenimiento", "Streaming y plataformas", "Spotify", "Cuenta Principal"],
["2026-11-17", -21.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-11-17", -145.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-11-16", -14.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-15", -69.0, "Personal", "Salud y atención médica", null, "Cuenta Principal"],
["2026-11-15", -178.0, "Compras", "Cuidado personal y belleza", null, "Cuenta Principal"],
["2026-11-15", -87.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-11-15", -116.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-11-15", -160.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-11-15", -60.0, "Personal", "Telefonía y comunicaciones", "Plan celular", "Cuenta Principal", ["Fijo"]],
["2026-11-14", -5.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal", ["Fijo"]],
["2026-11-14", -60.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal", ["Vacaciones"]],
["2026-11-13", -17.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Trabajo"]],
["2026-11-13", -124.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal"],
["2026-11-12", 2749.1, "Ingresos", "Facturación y freelance", "Proyecto extra", "Ahorros USD", ["Trabajo"]],
["2026-11-12", -56.0, "Mascotas y animales", "Accesorios y juguetes", null, "Cuenta Principal"],
["2026-11-12", -22.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-11", -100.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-11-11", -25.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-11", -114.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal"],
["2026-11-10", -13.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Trabajo"]],
["2026-11-10", -174.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal", ["Fijo"]],
["2026-11-09", -62.0, "Compras", "Cuidado personal y belleza", null, "Cuenta Principal"],
["2026-11-09", -17.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-09", -48.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-11-08", -188.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-11-08", -84.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal", ["Compartido"]],
["2026-11-08", -69.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-11-08", -102.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-11-07", -42.0, "Compras", "Regalos y detalles", null, "Cuenta Principal"],
["2026-11-07", -24.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-11-07", -27.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-11-07", -50.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-11-06", -69.0, "Vehículo", "Combustible", "Gasolina", "Cuenta Principal"],
["2026-11-06", -13.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-11-06", -74.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal", ["Vacaciones"]],
["2026-11-05", -12.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Fijo"]],
["2026-11-05", -2200.0, "Hogar", "Alquiler o hipoteca", "Alquiler", "Cuenta Principal", ["Fijo"]],
["2026-11-04", -24.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-04", -146.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-11-03", -8.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-11-03", -78.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-11-03", -150.0, "Personal", "Fitness y actividad física", "Gimnasio mensual", "Cuenta Principal"],
["2026-11-02", -134.0, "Compras", "Tecnología y accesorios", null, "Cuenta Principal"],
["2026-11-02", -29.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal", ["Compartido"]],
["2026-11-02", -39.0, "Alimentación", "Delivery", "Pedido a domicilio", "Cuenta Principal"],
["2026-11-01", -129.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal"],
["2026-11-01", -66.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-11-01", -92.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-11-01", 8500.0, "Ingresos", "Salario", "Sueldo mensual", "Cuenta Principal", ["Trabajo"]],
["2026-10-31", -6.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal", ["Compartido"]],
["2026-10-30", -12.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-10-30", -116.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-10-29", -19.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-29", -38.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal"],
["2026-10-28", -50.0, "Compras", "Ropa y calzado", null, "Cuenta Principal"],
["2026-10-28", -28.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Trabajo"]],
["2026-10-28", -180.0, "Finanzas", "Seguros", "Seguro mensual", "Cuenta Principal", ["Fijo"]],
["2026-10-27", -10.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal", ["Urgente"]],
["2026-10-27", -53.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal", ["Compartido"]],
["2026-10-26", -12.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-25", -84.0, "Entretenimiento", "Bares y salidas sociales", null, "Cuenta Principal"],
["2026-10-25", -66.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal", ["Fijo"]],
["2026-10-25", -122.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-10-25", -90.0, "Hogar", "Servicios del hogar", "Internet fibra", "Cuenta Principal", ["Fijo"]],
["2026-10-24", -30.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal", ["Trabajo"]],
["2026-10-24", -102.0, "Alimentación", "Restaurantes", "Brunch", "Cuenta Principal", ["Fijo"]],
["2026-10-23", -58.0, "Vehículo", "Combustible", "Combustible", "Cuenta Principal"],
["2026-10-23", -112.0, "Mascotas y animales", "Servicios y cuidados", null, "Cuenta Principal"],
["2026-10-23", -96.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-10-23", -26.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-23", -153.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-10-22", -111.0, "Compras", "Tecnología y accesorios", null, "Cuenta Principal"],
["2026-10-22", -14.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Vacaciones"]],
["2026-10-22", -10.0, "Personal", "Suscripciones de utilidad", "iCloud+", "Cuenta Principal"],
["2026-10-21", -162.0, "Compras", "Regalos y detalles", null, "Cuenta Principal"],
["2026-10-21", -19.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-21", -186.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-10-20", -60.0, "Entretenimiento", "Deportes y recreación", null, "Cuenta Principal"],
["2026-10-20", -21.0, "Transporte", "Taxis y apps", "Taxi", "Cuenta Principal"],
["2026-10-20", -55.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal"],
["2026-10-20", -51.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-10-20", -170.0, "Hogar", "Servicios del hogar", "Agua", "Cuenta Principal", ["Fijo"]],
["2026-10-20", -45.0, "Entretenimiento", "Streaming y plataformas", "Netflix", "Cuenta Principal"],
["2026-10-19", -15.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-18", -81.0, "Vehículo", "Combustible", "Combustible", "Cuenta Principal"],
["2026-10-18", -79.0, "Entretenimiento", "Deportes y recreación", null, "Cuenta Principal"],
["2026-10-18", -58.0, "Alimentación", "Delivery", "Delivery app", "Cuenta Principal", ["Compartido"]],
["2026-10-18", -150.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal", ["Fijo"]],
["2026-10-18", -18.0, "Entretenimiento", "Streaming y plataformas", "Spotify", "Cuenta Principal"],
["2026-10-17", -78.0, "Compras", "Tecnología y accesorios", null, "Cuenta Principal"],
["2026-10-17", -140.0, "Entretenimiento", "Deportes y recreación", null, "Cuenta Principal"],
["2026-10-17", -21.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-17", -64.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal", ["Vacaciones"]],
["2026-10-16", -6.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-16", -68.0, "Alimentación", "Restaurantes", "Comida con amigos", "Cuenta Principal"],
["2026-10-16", -161.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-10-15", -18.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-15", -60.0, "Personal", "Telefonía y comunicaciones", "Plan celular", "Cuenta Principal", ["Fijo"]],
["2026-10-14", -43.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal"],
["2026-10-14", -14.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-13", -37.0, "Personal", "Belleza y estética", null, "Cuenta Principal"],
["2026-10-13", -8.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-13", -55.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-10-12", -24.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-11", 1180.3, "Ingresos", "Facturación y freelance", "Proyecto freelance", "Ahorros USD", ["Trabajo"]],
["2026-10-11", -103.0, "Vehículo", "Combustible", "Combustible", "Cuenta Principal", ["Compartido"]],
["2026-10-11", -83.0, "Mascotas y animales", "Salud veterinaria", null, "Cuenta Principal"],
["2026-10-11", -203.0, "Personal", "Salud y atención médica", null, "Cuenta Principal"],
["2026-10-11", -35.0, "Entretenimiento", "Hobbies y gaming", null, "Cuenta Principal", ["Trabajo"]],
["2026-10-11", -80.0, "Alimentación", "Restaurantes", "Almuerzo", "Cuenta Principal"],
["2026-10-11", -137.0, "Alimentación", "Supermercados y tiendas", "Supermercado", "Cuenta Principal"],
["2026-10-10", -148.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-10-10", -6.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-09", -16.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-09", -197.0, "Alimentación", "Supermercados y tiendas", "Mercado", "Cuenta Principal"],
["2026-10-08", 2615.9, "Ingresos", "Facturación y freelance", "Proyecto freelance", "Ahorros USD", ["Trabajo"]],
["2026-10-08", -9.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-08", -25.0, "Alimentación", "Delivery", "Pedido a domicilio", "Cuenta Principal"],
["2026-10-07", -16.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal", ["Compartido"]],
["2026-10-07", -157.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal"],
["2026-10-06", -105.0, "Compras", "Otros", null, "Cuenta Principal"],
["2026-10-06", -15.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal", ["Urgente"]],
["2026-10-06", -26.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-10-06", -76.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal"],
["2026-10-05", -71.0, "Compras", "Ropa y calzado", null, "Cuenta Principal"],
["2026-10-05", -25.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-05", -2200.0, "Hogar", "Alquiler o hipoteca", "Alquiler", "Cuenta Principal", ["Fijo"]],
["2026-10-04", -106.0, "Alimentación", "Restaurantes", "Cena", "Cuenta Principal"],
["2026-10-04", -172.0, "Alimentación", "Supermercados y tiendas", "Frutas y verduras", "Cuenta Principal"],
["2026-10-03", -99.0, "Vehículo", "Combustible", "Gasolinera", "Cuenta Principal"],
["2026-10-03", -76.0, "Entretenimiento", "Espectáculos y eventos", null, "Cuenta Principal", ["Trabajo", "Fijo"]],
["2026-10-03", -11.0, "Transporte", "Taxis y apps", "Bolt", "Cuenta Principal"],
["2026-10-03", -113.0, "Alimentación", "Restaurantes", "Brunch", "Cuenta Principal"],
["2026-10-03", -150.0, "Personal", "Fitness y actividad física", "Gimnasio mensual", "Cuenta Principal"],
["2026-10-02", -83.0, "Vehículo", "Combustible", "Gasolinera", "Cuenta Principal"],
["2026-10-02", -29.0, "Transporte", "Taxis y apps", "Uber", "Cuenta Principal"],
["2026-10-02", -139.0, "Alimentación", "Supermercados y tiendas", "Compras semana", "Cuenta Principal", ["Compartido"]],
["2026-10-01", -90.0, "Vehículo", "Combustible", "Gasolina", "Cuenta Principal"],
["2026-10-01", -15.0, "Transporte", "Transporte público", "Bus", "Cuenta Principal"],
["2026-10-01", -55.0, "Alimentación", "Delivery", "Delivery comida", "Cuenta Principal"],
["2026-10-01", -106.0, "Alimentación", "Restaurantes", "Cena", "Cuenta Principal"],
["2026-10-01", 8500.0, "Ingresos", "Salario", "Sueldo mensual", "Cuenta Principal", ["Trabajo"]]
];
