//
//  MascotaDentroDeGrupo.swift
//  Yala
//
//  Lo que dice la Gota dentro de un grupo, en Gastos, Saldos y Estadísticas (build 7 · lote 3, card YAL-679), como
//  lógica pura. Las reglas de Grupos: cuenta sin tomar partido, no nombra a nadie y no dice montos, así que no hay nada
//  que tapar con «Ocultar montos».
//

import Foundation

enum MascotaDentroDeGrupo: Equatable {
    /// Gastos: cuántos hay, sin contar los saldos iniciales.
    case gastos(Int)
    /// Saldos con deudas: cuántos pagos faltan para quedar a mano.
    case pagosPendientes(Int)
    /// Saldos en cero cuando «Cuentas claras» ya se dijo para este saldo.
    case saldosAlDia
    /// Estadísticas: la categoría con más gasto del período y su parte.
    case categoriaTop(nombre: String, porcentaje: Double)
    /// Estadísticas con todo sin categoría: qué hacer para ver el desglose.
    case sinCategorias
    /// Estadísticas de un período sin gastos.
    case periodoSinGastos

    var identificador: String {
        switch self {
        case .gastos: "group_mascota_gastos"
        case .pagosPendientes, .saldosAlDia: "group_mascota_saldos"
        case .categoriaTop, .sinCategorias, .periodoSinGastos: "group_mascota_stats"
        }
    }

    var estado: MascotaEstado {
        switch self {
        case .saldosAlDia: .cuentasClaras
        case .pagosPendientes: .cuentaSinTomarPartido
        case .sinCategorias: .ayuda
        case .gastos, .categoriaTop, .periodoSinGastos: .reposo
        }
    }

    var frase: String {
        switch self {
        case .gastos(let n): MascotaDentroDeGrupoText.gastos(n)
        case .pagosPendientes(let n): MascotaDentroDeGrupoText.pagosPendientes(n)
        case .saldosAlDia: MascotaDentroDeGrupoText.saldosAlDia
        case .categoriaTop(let nombre, let porcentaje):
            MascotaDentroDeGrupoText.categoriaTop(nombre: nombre, porcentaje: porcentaje)
        case .sinCategorias: L10n.Groups.Stats.assignCategoriesHint
        case .periodoSinGastos: MascotaDentroDeGrupoText.periodoSinGastos
        }
    }

    /// Qué dice en Estadísticas. «Sin categoría» no es una categoría: se la salta aunque sea la mayor. `nil` si en la
    /// divisa elegida no hay nada pero en otra sí.
    static func enEstadisticas(
        categorias: [(nombre: String, porcentaje: Double)], sinCategoria: String, hayGastosEnElPeriodo: Bool
    ) -> MascotaDentroDeGrupo? {
        guard !categorias.isEmpty else { return hayGastosEnElPeriodo ? nil : .periodoSinGastos }
        guard let top = categorias.filter({ $0.nombre != sinCategoria }).max(by: { $0.porcentaje < $1.porcentaje }) else {
            return .sinCategorias
        }
        return .categoriaTop(nombre: top.nombre, porcentaje: top.porcentaje)
    }
}
