//
//  LoteAsistentes24Tests.swift
//  YalaTests
//
//  Lote de asistentes y Nuevo registro (2.4, 7-dic-2026).
//  1. Desde el resumen, pasar un favorito de gasto a transferencia pregunta a qué cuenta va antes de volver al resumen.
//  2. «Atrás» desde el resumen: «Siguiente» vuelve al resumen si lo demás ya estaba contestado; si el cambio deja una
//     respuesta sin valer (o abre una pregunta nueva), solo se pregunta esa. En el navegador compartido, el de
//     presupuesto y los demás asistentes que lo usan.
//  4. Un favorito de transferencia lleva el ícono y el color de su cuenta de destino; sin destino, el ⇄ de siempre.
//
//  Mutantes que estas pruebas tumban (medidos al escribirlas, ver el PR): en `AsistenteCreacionNavegador.avanzar`,
//  volver a «la siguiente en orden, o el resumen si ya está contestada» (arreglo 1); en `retroceder`, no recordar la
//  vuelta al salir del resumen (arreglo 2); en `AsistenteFavoritoEstado.elegirTipo`, no olvidar la categoría; en
//  `FavoriteChipStyle`, el ⇄ para toda transferencia (arreglo 4).
//

import Foundation
import Testing

@testable import Yala

// MARK: - 1. Pasar a transferencia desde el resumen

@MainActor
@Suite("Lote asistentes 2.4 · el favorito pregunta el destino")
struct LoteAsistentes24DestinoTests {
    private let todos: [TransactionType] = [.expense, .income, .transfer]

    /// Recorre el asistente entero como gasto, con el nombre «Café», hasta el resumen.
    private func enElResumen(nombreEditado: Bool) -> AsistenteFavoritoEstado {
        let estado = AsistenteFavoritoEstado()
        estado.empezar(tiposDisponibles: todos, cuentaSugerida: nil)
        estado.nombre = "Café"
        estado.nombreEditado = nombreEditado
        while estado.navegador.actual != .resumen { estado.navegador.avanzar(en: estado.pasos) }
        return estado
    }

    @Test func deGastoATransferencia_preguntaElDestino_yVuelveAlResumen() {
        let estado = enElResumen(nombreEditado: true)
        estado.navegador.cambiar(.tipo, desde: .resumen)
        estado.elegirTipo(.transfer)
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .destino, "Volvía al resumen sin preguntar a qué cuenta va.")
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .resumen)
    }

    /// El nombre propuesto se va con el tipo: se vuelve a preguntar (llega «Transferencia») y después el destino.
    @Test func deGastoATransferencia_conElNombrePropuesto_preguntaNombreYDestino() {
        let estado = enElResumen(nombreEditado: false)
        estado.navegador.cambiar(.tipo, desde: .resumen)
        estado.elegirTipo(.transfer)
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .nombre)
        estado.nombre = "Transferencia"
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .destino, "El monto y la cuenta ya estaban: se saltan.")
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .resumen)
    }

    /// De gasto a ingreso: la categoría de gasto no vale para un ingreso y se vuelve a preguntar; lo demás, no.
    @Test func deGastoAIngreso_preguntaSoloLaCategoria() {
        let estado = enElResumen(nombreEditado: true)
        estado.navegador.cambiar(.tipo, desde: .resumen)
        estado.elegirTipo(.income)
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .categoria)
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .resumen)
    }

    /// Dejar el mismo tipo no cambia nada: vuelve directo al resumen.
    @Test func mismoTipo_vuelveDirectoAlResumen() {
        let estado = enElResumen(nombreEditado: false)
        estado.navegador.cambiar(.tipo, desde: .resumen)
        estado.elegirTipo(.expense)
        estado.navegador.avanzar(en: estado.pasos)
        #expect(estado.navegador.actual == .resumen)
    }
}

// MARK: - 2. «Atrás» desde el resumen

@Suite("Lote asistentes 2.4 · Atrás desde el resumen")
struct LoteAsistentes24AtrasTests {
    typealias PasoP = AsistentePresupuestoLogica.Paso
    private let todos = AsistentePresupuestoLogica.pasos(alcance: .all, periodo: .monthly)
    private let unaVez = AsistentePresupuestoLogica.pasos(alcance: .all, periodo: .unique)
    private let conCategorias = AsistentePresupuestoLogica.pasos(alcance: .categories, periodo: .monthly)

    private func presupuestoEnElResumen() -> AsistenteCreacionNavegador<PasoP> {
        var nav = AsistenteCreacionNavegador<PasoP>(inicio: .alcance)
        while nav.avanzar(en: todos) {}
        return nav
    }

    @Test func atrasUnaVez_siguienteVuelveAlResumen() {
        var nav = presupuestoEnElResumen()
        nav.retroceder(en: todos)
        #expect(nav.actual == .aviso)
        nav.avanzar(en: todos)
        #expect(nav.actual == .resumen)
    }

    /// Hasta el tope con «Atrás»: al cambiarlo, «Siguiente» no repite el nombre ni el aviso.
    @Test func atrasVariasVeces_siguienteSaltaLoContestado() {
        var nav = presupuestoEnElResumen()
        nav.retroceder(en: todos)   // aviso
        nav.retroceder(en: todos)   // nombre
        nav.retroceder(en: todos)   // tope
        #expect(nav.actual == .tope)
        nav.avanzar(en: todos)
        #expect(nav.actual == .resumen, "Volvía a recorrer el nombre y el aviso.")
    }

    /// El cambio abre una pregunta nueva («Una sola vez» añade las fechas): se pregunta solo esa.
    @Test func atrasYUnaPreguntaNueva_soloSePreguntaEsa() {
        var nav = presupuestoEnElResumen()
        while nav.actual != .periodo { nav.retroceder(en: todos) }
        nav.avanzar(en: unaVez)
        #expect(nav.actual == .fechas)
        nav.avanzar(en: unaVez)
        #expect(nav.actual == .resumen)
    }

    @Test func atrasHastaElAlcance_yElegirCategorias_preguntaCuales() {
        var nav = presupuestoEnElResumen()
        while nav.actual != .alcance { nav.retroceder(en: todos) }
        nav.avanzar(en: conCategorias)
        #expect(nav.actual == .categorias)
        nav.avanzar(en: conCategorias)
        #expect(nav.actual == .resumen)
    }

    /// Sin haber llegado nunca al resumen, «Atrás» y «Siguiente» siguen el orden de siempre.
    @Test func sinLlegarAlResumen_elOrdenDeSiempre() {
        var nav = AsistenteCreacionNavegador<PasoP>(inicio: .alcance)
        nav.avanzar(en: todos)   // periodo
        nav.avanzar(en: todos)   // tope
        nav.retroceder(en: todos)
        #expect(nav.actual == .periodo)
        nav.avanzar(en: todos)
        #expect(nav.actual == .tope)
    }

    /// Cambiar desde el resumen y volver con «Atrás» al resumen no deja la vuelta colgada.
    @Test func cambiarDesdeElResumen_yAtras_vuelveAlResumenSinVueltaPendiente() {
        var nav = presupuestoEnElResumen()
        nav.cambiar(.tope, desde: .resumen)
        nav.retroceder(en: todos)
        #expect(nav.actual == .resumen)
        #expect(nav.vuelveA == nil)
    }

    // MARK: Los demás asistentes con el mismo navegador

    @Test func pagoPlanificado_atrasDesdeElResumen_siguienteVuelve() {
        let pasos = AsistentePagoPlanificadoLogica.pasos
        var nav = AsistenteCreacionNavegador<AsistentePagoPlanificadoLogica.Paso>(inicio: .tipo)
        while nav.avanzar(en: pasos) {}
        nav.retroceder(en: pasos)
        nav.retroceder(en: pasos)
        nav.avanzar(en: pasos)
        #expect(nav.actual == .resumen)
    }

    /// Cuenta: pasar a tarjeta desde el resumen abre el cierre y el pago, que se preguntan; lo demás no.
    @Test func cuenta_pasarATarjetaDesdeElResumen_preguntaCierreYPago() {
        let corriente = AsistenteCuentaLogica.pasos(tipo: .checking, diaDePago: nil)
        let tarjeta = AsistenteCuentaLogica.pasos(tipo: .creditCard, diaDePago: nil)
        var nav = AsistenteCreacionNavegador<AsistenteCuentaLogica.Paso>(inicio: .tipo)
        while nav.avanzar(en: corriente) {}
        nav.cambiar(.tipo, desde: .resumen)
        nav.avanzar(en: tarjeta)
        #expect(nav.actual == .cierre)
        nav.avanzar(en: tarjeta)
        #expect(nav.actual == .pago)
        nav.avanzar(en: tarjeta)
        #expect(nav.actual == .resumen)
    }

    @Test func grupo_atrasDesdeElResumen_siguienteVuelve() {
        let pasos = AsistenteGrupoLogica.pasos
        guard let primero = pasos.first, let ultimo = pasos.last else {
            Issue.record("El asistente de grupo no tiene pasos.")
            return
        }
        var nav = AsistenteCreacionNavegador<AsistenteGrupoLogica.Paso>(inicio: primero)
        while nav.avanzar(en: pasos) {}
        nav.retroceder(en: pasos)
        nav.retroceder(en: pasos)
        nav.avanzar(en: pasos)
        #expect(nav.actual == ultimo)
    }
}

// MARK: - 4. El ícono de un favorito de transferencia

@MainActor
@Suite("Lote asistentes 2.4 · favoritos de transferencia con el ícono de su destino")
struct LoteAsistentes24IconoTransferenciaTests {
    typealias Estilo = FavoriteChipStyle.Transferencia

    @Test func conDestino_usaSuIconoYSuColor() {
        #expect(Estilo.estilo(destinoIcono: "banknote", destinoColorHex: "#10B981")
            == Estilo(iconName: "banknote", colorHex: "#10B981"))
    }

    @Test func sinDestino_elDeSiempre() {
        #expect(Estilo.estilo(destinoIcono: nil, destinoColorHex: nil) == .generica)
        #expect(Estilo.estilo(destinoIcono: "", destinoColorHex: "#10B981") == .generica)
        #expect(Estilo.generica.iconName == "arrow.left.arrow.right")
        #expect(Estilo.generica.colorHex == nil)
    }

    @Test func elFavorito_tomaElIconoDeSuCuentaDeDestino() {
        let origen = Account(name: "Sueldo", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                             type: "checking")
        let destino = Account(name: "Ahorros", currencyCode: "PEN", colorHex: "#10B981", iconName: "banknote",
                              type: "savings")
        let conDestino = FavoritePayment(name: "Ahorro", transactionType: "transfer", account: origen,
                                         destinationAccount: destino)
        #expect(FavoriteChipStyle(favorite: conDestino).iconName == "banknote")

        let sinDestino = FavoritePayment(name: "Mover", transactionType: "transfer", account: origen)
        #expect(FavoriteChipStyle(favorite: sinDestino).iconName == "arrow.left.arrow.right")
    }

    /// Un gasto sigue con el ícono de su categoría (aquí, sin categoría: la estrella de siempre), aunque tenga cuenta.
    @Test func unGasto_noCambia() {
        let cuenta = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#F59E0B", iconName: "banknote",
                             type: "cash")
        let gasto = FavoritePayment(name: "Café", transactionType: "expense", account: cuenta)
        #expect(FavoriteChipStyle(favorite: gasto).iconName == "star.fill")
    }
}

// MARK: - 3 · La línea de lo que falta, al formulario solo con poco alto y texto de accesibilidad

@Suite("Lote asistentes 2.4 · Nuevo registro en el SE con el texto al máximo")
struct LoteAsistentes24LineaDeLoQueFaltaTests {

    @Test("Poco alto y texto de accesibilidad: la línea va al formulario")
    func compactoYAccesibilidad_vaAlFormulario() {
        #expect(NewTransactionFormLayout.missingLineGoesInForm(isCompactHeight: true, isAccessibilityText: true))
    }

    @Test("Cualquier otra combinación: la línea sigue sobre «Guardar»",
          arguments: [(true, false), (false, true), (false, false)])
    func elResto_sigueEnLaBarra(compacto: Bool, accesibilidad: Bool) {
        #expect(!NewTransactionFormLayout.missingLineGoesInForm(isCompactHeight: compacto, isAccessibilityText: accesibilidad))
    }

    @Test("El umbral de «poco alto» sigue en 650 pt")
    func umbralDelAlto() {
        // A cada lado del umbral: la decisión depende de él, y moverlo cambia en qué iPhone baja la línea.
        #expect(NewTransactionFormLayout.isCompact(height: 649))
        #expect(!NewTransactionFormLayout.isCompact(height: 650))
    }
}
