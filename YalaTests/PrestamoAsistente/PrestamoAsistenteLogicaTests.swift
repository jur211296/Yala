//
//  PrestamoAsistenteLogicaTests.swift
//  YalaTests
//
//  El préstamo del banco en «Nuevo pago planificado» (YAL-393): las preguntas que cambian cuando se elige «Préstamo del
//  banco», la cuota del método francés, el día de pago junto a la primera cuota y lo pagado que se propone por fecha. Sin
//  contexto: el guardado va en `PrestamoAsistenteGuardadoTests`.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Préstamo en el asistente · lógica")
struct PrestamoAsistenteLogicaTests {
    typealias Logica = AsistentePagoPlanificadoLogica

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }

    private func fecha(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast
    }

    // MARK: - La cuota

    @Test("S/ 10,000 al 18.5 % en 24 cuotas: cuota de 494.88 (método francés)")
    func cuotaFrancesa() throws {
        var b = PrestamoBorrador(hoy: fecha(2026, 12, 11), calendar: calendar)
        b.teaTexto = "18.5"
        b.cuotas = 24
        let datos = try #require(b.datos(monto: 10_000, calendar: calendar))
        #expect(CuotasCalculo.cents(datos.cuotaPagada) == 49_488)
        #expect(!PrestamoBancoLogic.esCuotaDelBanco(datos))
    }

    @Test("la cuota del banco, si se escribe, es la que se paga")
    func cuotaDelBanco() throws {
        var b = PrestamoBorrador(hoy: fecha(2026, 12, 11), calendar: calendar)
        b.teaTexto = "18.5"
        b.cuotaBancoTexto = "520"
        let datos = try #require(b.datos(monto: 10_000, calendar: calendar))
        #expect(datos.cuotaPagada == 520)
        #expect(PrestamoBancoLogic.esCuotaDelBanco(datos))
    }

    @Test("sin TEA no hay préstamo; «Sin intereses» lo deja en 0 %; más de 1000 % no vale")
    func tasa() {
        var b = PrestamoBorrador(hoy: fecha(2026, 12, 11), calendar: calendar)
        #expect(b.tea == nil)
        #expect(b.datos(monto: 1_000, calendar: calendar) == nil)
        b.sinIntereses = true
        #expect(b.tea == 0)
        #expect(b.datos(monto: 1_200, calendar: calendar)?.cuotaPagada == 50)
        b.sinIntereses = false
        b.teaTexto = "1500"
        #expect(b.tea == nil)
    }

    // MARK: - Día de pago y primera cuota

    @Test("un préstamo nuevo propone la primera cuota dentro de un mes, con ese día de pago")
    func propuesta() {
        let b = PrestamoBorrador(hoy: fecha(2026, 12, 11), calendar: calendar)
        #expect(calendar.isDate(b.primeraCuota, inSameDayAs: fecha(2027, 1, 11)))
        #expect(b.diaDePago == 11)
        #expect(!b.registrarDesembolso, "el desembolso no se registra por defecto")
    }

    @Test("elegir el día mueve la primera cuota en su mes; un 31 en noviembre cae el 30")
    func elegirDia() {
        var b = PrestamoBorrador(hoy: fecha(2026, 10, 5), calendar: calendar)
        #expect(calendar.isDate(b.primeraCuota, inSameDayAs: fecha(2026, 11, 5)))
        b.diaDePago = 31
        b.ajustarTrasCambiarDia(calendar: calendar)
        #expect(calendar.isDate(b.primeraCuota, inSameDayAs: fecha(2026, 11, 30)))
        // El recorte no cambia el día elegido.
        b.ajustarTrasCambiarPrimera(calendar: calendar)
        #expect(b.diaDePago == 31)
    }

    @Test("elegir otra primera cuota cambia el día de pago")
    func elegirPrimera() {
        var b = PrestamoBorrador(hoy: fecha(2026, 10, 5), calendar: calendar)
        b.primeraCuota = fecha(2026, 12, 20)
        b.ajustarTrasCambiarPrimera(calendar: calendar)
        #expect(b.diaDePago == 20)
    }

    // MARK: - Pagadas

    @Test("se proponen las cuotas que vencieron antes de hoy, como mucho n − 1")
    func pagadasPorFecha() {
        let hoy = fecha(2026, 12, 11)
        #expect(PrestamoBancoLogic.pagadasPorFecha(primera: fecha(2026, 1, 15), cuotas: 24, hoy: hoy,
                                                   calendar: calendar) == 11)
        #expect(PrestamoBancoLogic.pagadasPorFecha(primera: fecha(2026, 1, 11), cuotas: 24, hoy: hoy,
                                                   calendar: calendar) == 11, "la de hoy aún no cuenta")
        #expect(PrestamoBancoLogic.pagadasPorFecha(primera: fecha(2020, 1, 1), cuotas: 12, hoy: hoy,
                                                   calendar: calendar) == 11)
        #expect(PrestamoBancoLogic.pagadasPorFecha(primera: fecha(2027, 1, 1), cuotas: 12, hoy: hoy,
                                                   calendar: calendar) == 0)
    }

    @Test("con la primera cuota por llegar, no se guarda ninguna pagada")
    func pagadasAGuardar() {
        let hoy = fecha(2026, 12, 11)
        #expect(PrestamoBancoLogic.pagadasAGuardar(5, primera: fecha(2027, 1, 1), cuotas: 12, hoy: hoy,
                                                   calendar: calendar) == 0)
        #expect(PrestamoBancoLogic.pagadasAGuardar(30, primera: fecha(2026, 1, 1), cuotas: 12, hoy: hoy,
                                                   calendar: calendar) == 11)
    }

    @Test("la propuesta sigue a la fecha hasta que la persona toca el número")
    func pagadasTocadas() {
        let hoy = fecha(2026, 12, 11)
        var b = PrestamoBorrador(hoy: hoy, calendar: calendar)
        b.primeraCuota = fecha(2026, 6, 11)
        b.proponerPagadas(hoy: hoy, calendar: calendar)
        #expect(b.pagadas == 6)
        b.cambiarPagadas(en: -2)
        b.primeraCuota = fecha(2026, 1, 11)
        b.proponerPagadas(hoy: hoy, calendar: calendar)
        #expect(b.pagadas == 4, "una vez tocado, no se pisa")
    }

    // MARK: - Las preguntas

    @Test("préstamo: sus preguntas tras el monto, sin compartido, frecuencia, día genérico, aviso ni «¿Algo más?»")
    func pasosDelPrestamo() {
        #expect(Logica.pasos(tieneGrupos: true, conGrupo: true, tieneCuentas: true, esPrestamo: true,
                             primeraPasada: false)
                == [.tipo, .nombre, .cuenta, .monto, .prestamoTasa, .prestamoCuotas, .prestamoDia, .prestamoPrimera,
                    .prestamoCuotaBanco, .prestamoDesembolso, .resumen])
        #expect(Logica.pasos(tieneGrupos: false, conGrupo: false, tieneCuentas: false, esPrestamo: true,
                             primeraPasada: true)
                == [.tipo, .nombre, .monto, .prestamoTasa, .prestamoCuotas, .prestamoDia, .prestamoPrimera,
                    .prestamoPagadas, .prestamoCuotaBanco, .prestamoDesembolso, .resumen])
    }

    @Test("sin préstamo, las preguntas de siempre (ninguna del préstamo)")
    func pasosDeSiempre() {
        let pasos = Logica.pasos(tieneGrupos: true, conGrupo: true)
        #expect(pasos == [.tipo, .nombre, .cuenta, .monto, .compartido, .reparto, .frecuencia, .dia, .aviso, .algoMas,
                          .resumen])
    }

    @Test("«Préstamo del banco» deja seguir sin tipo; la tasa y el resumen piden lo suyo")
    func puedeSeguir() {
        var r = Logica.Respuestas()
        r.esPrestamo = true
        #expect(Logica.puedeSeguir(en: .tipo, r))
        r.prestamoTasaLista = false
        #expect(!Logica.puedeSeguir(en: .prestamoTasa, r))
        r.prestamoCuotaBancoValida = false
        #expect(!Logica.puedeSeguir(en: .prestamoCuotaBanco, r))
        r.nombre = "Préstamo BCP"
        r.monto = 10_000
        #expect(!Logica.puedeSeguir(en: .resumen, r))
        r.prestamoListo = true
        #expect(Logica.puedeSeguir(en: .resumen, r))
    }

    @Test("«Usar formulario» con un préstamo lleva lo respondido y el monto financiado")
    func alFormulario() {
        let estado = AsistentePagoPlanificadoEstado()
        estado.empezar(esSuscripcion: false)
        estado.esPrestamo = true
        estado.montoTexto = "10000"
        estado.prestamo.teaTexto = "18.5"
        estado.usarFormulario()
        guard case .formulario(let prefill) = estado.modo else {
            Issue.record("no pasó al formulario")
            return
        }
        #expect(prefill?.prestamo?.montoTexto == "10000")
        #expect(prefill?.prestamo?.teaTexto == "18.5")
        #expect(prefill?.group == nil)
    }

    // MARK: - Editar

    @Test("editar sin tocar el calendario no reactiva un préstamo terminado")
    func noReactivaUnTerminado() {
        let cal = PrestamoBancoLogic.Calendario(pagadas: 23, cuotas: 24, primerVencimiento: fecha(2025, 1, 15))
        let guardado = PrestamoBancoLogic.Guardado(proximo: fecha(2027, 1, 15), activo: false, pausado: false)
        let r = PrestamoBancoLogic.alGuardar(abierto: cal, actual: cal, guardado: guardado,
                                            calculado: fecha(2026, 12, 15))
        #expect(!r.activo)
        #expect(r.proximo == fecha(2027, 1, 15))
    }

    @Test("un préstamo guardado se carga en el borrador tal como está")
    func cargado() throws {
        let hoy = fecha(2026, 12, 11)
        let d = PrestamoBancoLogic.Datos(monto: 10_000, tea: 0.185, cuotas: 24, primerVencimiento: fecha(2026, 3, 15),
                                         cuotaPagada: 520)
        let b = PrestamoBorrador.cargado(d, nextDueDate: fecha(2026, 12, 15), dayOfMonth: 15, hoy: hoy,
                                         calendar: calendar)
        #expect(b.pagadas == 9)
        #expect(b.pagadasTocadas)
        #expect(b.diaDePago == 15)
        #expect(b.cuotas == 24)
        #expect(!b.sinIntereses)
        let otra = try #require(b.datos(monto: b.monto, calendar: calendar))
        #expect(otra.cuotaPagada == 520)
        #expect(abs(otra.tea - 0.185) < 0.000_001)
    }
}
