//
//  CambioDeDivisaAvance.swift
//  Yala
//
//  Cuentas 2.4 · cambiar la divisa de una cuenta con mucho historial (punto 7 de las maquetas, recomendación B1 «tapa»;
//  ticket `account-currency-conversion-overlay-has-no-ceiling`). El estado de la pantalla que tapa el formulario mientras
//  se convierte: en qué paso va, cuánto lleva, cuánto falta, y cómo terminó.
//
//  Lógica pura: sin vistas ni modelos, para fijarla con tests. La escribe `AccountFormViewModel` y la pinta
//  `CambioDeDivisaPantalla`.
//

import Foundation

struct CambioDeDivisaAvance: Equatable {

    /// Lo que la persona ve, de principio a fin.
    enum Fase: Equatable {
        /// Faltan tasas y no hay conexión: no se empezó y no se tocó nada.
        case sinConexion(dias: Int)
        /// Bajando tasas: `hechos` de `total` días.
        case tasas(hechos: Int, total: Int)
        /// Calculando los importes nuevos, sin escribir: `hechos` de `total` registros.
        case registros(hechos: Int, total: Int)
        /// Escribiendo y guardando. Ya no se puede cancelar (es un instante).
        case guardando
        /// Terminó y quedó guardado.
        case terminada(Resumen)
        /// La persona canceló: no se guardó nada.
        case cancelada
    }

    /// Lo que se cuenta al terminar.
    struct Resumen: Equatable {
        let registros: Int
        let aproximados: Int
        let planes: Int
        let borradores: Int
    }

    let nombreCuenta: String
    let desde: String
    let hacia: String
    /// Días de tasas que faltaban al empezar. 0 = no hay paso de tasas.
    let diasDeTasas: Int
    /// Registros a convertir, para la línea del paso antes de empezarlo.
    let registros: Int
    let empezo: Date
    var fase: Fase

    init(
        nombreCuenta: String, desde: String, hacia: String, diasDeTasas: Int, registros: Int,
        empezo: Date = .now, fase: Fase
    ) {
        self.nombreCuenta = nombreCuenta
        self.desde = desde
        self.hacia = hacia
        self.diasDeTasas = diasDeTasas
        self.registros = registros
        self.empezo = empezo
        self.fase = fase
    }

    // MARK: - Estado

    /// Está convirtiendo: la pantalla enseña el avance y no deja cerrar el formulario.
    var enCurso: Bool {
        switch fase {
        case .tasas, .registros, .guardando: true
        case .sinConexion, .terminada, .cancelada: false
        }
    }

    /// «Cancelar» solo mientras no se escribe nada.
    var sePuedeCancelar: Bool {
        switch fase {
        case .tasas, .registros: true
        default: false
        }
    }

    // MARK: - Pasos

    enum Paso: Equatable { case tasas, registros, guardar }
    enum EstadoPaso: Equatable { case pendiente, enCurso, hecho }

    /// Los pasos que se enseñan: sin tasas que bajar, el primero no sale.
    var pasos: [Paso] { diasDeTasas > 0 ? [.tasas, .registros, .guardar] : [.registros, .guardar] }

    func estado(de paso: Paso) -> EstadoPaso {
        let orden: [Paso] = [.tasas, .registros, .guardar]
        let actual: Int
        switch fase {
        case .tasas: actual = 0
        case .registros: actual = 1
        case .guardando: actual = 2
        case .terminada: return .hecho
        case .sinConexion, .cancelada: return .pendiente
        }
        guard let indice = orden.firstIndex(of: paso) else { return .pendiente }
        if indice < actual { return .hecho }
        return indice == actual ? .enCurso : .pendiente
    }

    // MARK: - Cuánto lleva

    /// Peso de cada paso en la barra. Las tasas son la red y casi todo el tiempo; sin ellas, los registros.
    static let pesoTasas = 0.75
    static let pesoGuardar = 0.05

    /// De 0 a 1, para la barra y el porcentaje. Nunca retrocede dentro de una conversión.
    var fraccion: Double {
        let pesoTasas = diasDeTasas > 0 ? Self.pesoTasas : 0
        let pesoRegistros = 1 - pesoTasas - Self.pesoGuardar
        switch fase {
        case .sinConexion, .cancelada: return 0
        case let .tasas(hechos, total):
            return pesoTasas * Self.parte(hechos, de: total)
        case let .registros(hechos, total):
            return pesoTasas + pesoRegistros * Self.parte(hechos, de: total)
        case .guardando: return 1 - Self.pesoGuardar
        case .terminada: return 1
        }
    }

    /// El porcentaje entero que se pinta.
    /// Hacia abajo, para no enseñar 100 antes de terminar; con un margen mínimo para que 0,85 no salga 84 por el redondeo
    /// binario de los pesos.
    var porcentaje: Int { Int((fraccion * 100 + 1e-9).rounded(.down)) }

    /// Segundos que faltan, estimados con lo que lleva. `nil` mientras no hay base para estimar: menos del 5 % o menos de
    /// 2 s (un primer dato pequeño daría una cifra disparatada), o si ya no está en curso.
    func segundosQueFaltan(ahora: Date = .now) -> Int? {
        guard enCurso else { return nil }
        let hecho = fraccion
        let transcurrido = ahora.timeIntervalSince(empezo)
        guard hecho >= 0.05, hecho < 1, transcurrido >= 2 else { return nil }
        let falta = transcurrido * (1 - hecho) / hecho
        return max(1, Int(falta.rounded(.up)))
    }

    private static func parte(_ hechos: Int, de total: Int) -> Double {
        guard total > 0 else { return 1 }
        return min(1, max(0, Double(hechos) / Double(total)))
    }
}
