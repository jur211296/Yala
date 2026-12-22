//
//  ChipAvisosLogicaTests.swift
//  YalaTests
//
//  El chip Avisos de la Bandeja (variante B, 14-dic-2026): qué tipo va a cada sitio (contrastado con la tabla de las
//  maquetas), el número del chip sin los vencimientos, la franja «Por vencer», los días de la lista y el chip que abre
//  el toque de una notificación.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct ChipAvisosLogicaTests {

    /// Lima: sin horario de verano.
    private nonisolated static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    /// 14-dic-2026, 10:00 en Lima.
    private nonisolated static let ahora: Date = {
        calendario.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 10)) ?? .distantPast
    }()

    private nonisolated static func fecha(dia: Int, hora: Int = 10, minuto: Int = 0) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: hora, minute: minuto)) ?? .distantPast
    }

    private nonisolated static func aviso(_ tipo: TipoAviso24, id: String? = nil, fecha: Date = ahora, leido: Bool = false,
                              destino: String? = nil) -> AvisoGuardado24 {
        AvisoGuardado24(id: id ?? tipo.rawValue, tipoRaw: tipo.rawValue, titulo: "PRUEBA-\(tipo.rawValue)", cuerpo: "",
                        destino: destino, fecha: fecha, leido: leido)
    }

    // MARK: - Clasificación (tabla «Regla» de las maquetas)

    @Test("Los cinco que vencen se quedan en Pendientes")
    func vencimientos_vanEnPendientes() {
        let enPendientes = Set(TipoAviso24.allCases.filter(\.vaEnPendientes))
        #expect(enPendientes == [.venceHoy, .vencido, .venceProximo, .resumenPagos, .tarjeta])
    }

    @Test("La tabla de las maquetas: 19 al chip Avisos, 5 en Pendientes, 5 que no se guardan")
    func tablaDeLasMaquetas() {
        let todos = TipoAviso24.allCases
        #expect(todos.count == 29)
        let noSeGuardan = Set(todos.filter { !$0.seGuardaEnAvisos })
        #expect(noSeGuardan == [.captura, .banco, .pagoAutomatico, .errorAtajo, .otro])
        let alChip = Set(todos.filter { $0.seGuardaEnAvisos && !$0.vaEnPendientes })
        #expect(alChip == [
            .deuda, .grupoActividad, .grupoTeToca, .grupoSolicitud, .grupoAprobado, .grupoTePagaron, .grupoPresupuesto,
            .presupuestoParcial, .presupuestoSuperado, .presupuestoAPunto, .presupuestoRitmoAlto, .presupuestoBuenaRacha,
            .informe, .recordatorio, .recordatorioLibre, .pagoGuardado, .pagoNoAprobado, .pruebaPro,
            .prestamoPersona,
        ])
        #expect(alChip.count == 19)
        // Ningún tipo que vence deja de guardarse: la franja tiene de dónde leer.
        let vencimientosGuardados = todos.filter(\.vaEnPendientes).allSatisfy { $0.seGuardaEnAvisos }
        #expect(vencimientosGuardados)
    }

    @Test("Los tres de grupo que piden algo van al chip aunque lleguen con su tipo (pieza 2)")
    func gruposQuePidenAlgo_vanAlChip() {
        for tipo in [TipoAviso24.grupoTeToca, .grupoSolicitud, .grupoAprobado] {
            #expect(!tipo.vaEnPendientes)
            #expect(AvisosGuardados24Logica.delChip([Self.aviso(tipo)]).count == 1)
        }
    }

    // MARK: - El número del chip y la franja

    @Test("El número del chip cuenta sus no leídos y no los vencimientos")
    func contador_sinVencimientos() {
        let lista = [
            Self.aviso(.deuda), Self.aviso(.informe, leido: true), Self.aviso(.grupoSolicitud),
            Self.aviso(.venceHoy), Self.aviso(.tarjeta), Self.aviso(.vencido, leido: true),
        ]
        #expect(AvisosGuardados24Logica.noLeidosDelChip(lista) == 2)
        #expect(AvisosGuardados24Logica.noLeidos(lista) == 4)
        #expect(AvisosGuardados24Logica.noLeidosDelChip([Self.aviso(.venceHoy)]) == 0)
    }

    @Test("«Por vencer»: solo vencimientos sin leer, el más nuevo arriba")
    func porVencer_soloSinLeer() {
        let viejo = Self.aviso(.vencido, fecha: Self.fecha(dia: 12))
        let nuevo = Self.aviso(.venceHoy, fecha: Self.fecha(dia: 14, hora: 8))
        let leido = Self.aviso(.tarjeta, leido: true)
        let lista = [viejo, Self.aviso(.deuda), leido, nuevo]
        #expect(AvisosGuardados24Logica.porVencer(lista).map(\.id) == [nuevo.id, viejo.id])
    }

    // MARK: - Días

    @Test("Hoy, ayer, esta semana y antes, por días de calendario")
    func dias() {
        let ahora = Self.ahora
        let c = Self.calendario
        func dia(_ fecha: Date) -> DiaAviso24 { AvisosGuardados24Logica.dia(de: fecha, ahora: ahora, calendar: c) }
        #expect(dia(Self.fecha(dia: 14, hora: 0)) == .hoy)
        #expect(dia(Self.fecha(dia: 13, hora: 23, minuto: 50)) == .ayer)
        #expect(dia(Self.fecha(dia: 13, hora: 0)) == .ayer)
        #expect(dia(Self.fecha(dia: 12, hora: 23)) == .estaSemana)
        #expect(dia(Self.fecha(dia: 7, hora: 0)) == .estaSemana)
        #expect(dia(Self.fecha(dia: 6, hora: 23, minuto: 59)) == .antes)
        // Reloj cambiado: una fecha futura no se pierde, cuenta como hoy.
        #expect(dia(Self.fecha(dia: 15)) == .hoy)
    }

    @Test("La lista va por días en orden, sin secciones vacías y sin los vencimientos")
    func porDia() {
        let lista = [
            Self.aviso(.informe, id: "a", fecha: Self.fecha(dia: 1)),
            Self.aviso(.deuda, id: "b", fecha: Self.fecha(dia: 14, hora: 9)),
            Self.aviso(.grupoActividad, id: "c", fecha: Self.fecha(dia: 14, hora: 9, minuto: 30)),
            Self.aviso(.venceHoy, id: "d", fecha: Self.fecha(dia: 14, hora: 9, minuto: 45)),
            Self.aviso(.recordatorio, id: "e", fecha: Self.fecha(dia: 13)),
        ]
        let grupos = AvisosGuardados24Logica.porDia(lista, ahora: Self.ahora, calendar: Self.calendario)
        #expect(grupos.map(\.dia) == [.hoy, .ayer, .antes])
        #expect(grupos.first?.avisos.map(\.id) == ["c", "b"])
        #expect(!grupos.flatMap(\.avisos).contains { $0.id == "d" })
    }

    // MARK: - El toque de una notificación

    @Test("El chip que abre el toque: Pendientes para un borrador o un vencimiento, Avisos para lo demás")
    func chipAlTocar() {
        let guardados = [
            Self.aviso(.informe, id: "i", destino: "inbox"),
            Self.aviso(.deuda, id: "d", destino: "groups/abc"),
        ]
        #expect(AvisosGuardados24Logica.chipAlTocar(destino: "inbox", guardados: guardados) == .avisos)
        #expect(AvisosGuardados24Logica.chipAlTocar(destino: "inbox/draft/abc", guardados: guardados) == .pendientes)
        #expect(AvisosGuardados24Logica.chipAlTocar(destino: "inbox/mail/abc", guardados: guardados) == .pendientes)
        #expect(AvisosGuardados24Logica.chipAlTocar(destino: "inbox", guardados: []) == .pendientes)
        #expect(AvisosGuardados24Logica.chipAlTocar(
            destino: "inbox", guardados: [Self.aviso(.venceHoy, destino: "inbox")]) == .pendientes)
        // Un destino fuera de la Bandeja no elige chip.
        #expect(AvisosGuardados24Logica.chipAlTocar(destino: "groups/abc", guardados: guardados) == nil)
        #expect(AvisosGuardados24Logica.chipAlTocar(destino: "inboxes", guardados: guardados) == nil)
    }

    // MARK: - El filtro de la Bandeja

    @Test("Avisos va entre De tu IA y Archivados, y no es una lista de pendientes")
    func filtro() {
        #expect(InboxFilter.allCases == [.pending, .fromAI, .avisos, .archived])
        #expect(!InboxFilter.avisos.isPendingList)
        #expect(InboxFilter.pending.isPendingList && InboxFilter.fromAI.isPendingList)
        #expect(!InboxFilter.archived.isPendingList)
        #expect(InboxViewModel().countDrafts(statuses: [.pending, .approved], for: .avisos) == 0)
    }
}

/// Lo que toca estado global: el pedido de chip y el archivo de avisos. En serie y con carpeta propia.
@Suite("Chip Avisos · pedido de chip y archivo", .serialized)
struct ChipAvisosAlmacenTests {

    @Test("El chip pedido se lee una vez y caduca a los dos minutos")
    func pedido_unaVezYCaduca() {
        let t0 = Date(timeIntervalSinceReferenceDate: 818_900_000)
        _ = Avisos24ChipPedido.consumir()
        Avisos24ChipPedido.pedir(.avisos, ahora: t0)
        #expect(Avisos24ChipPedido.consumir(ahora: t0.addingTimeInterval(5)) == .avisos)
        #expect(Avisos24ChipPedido.consumir(ahora: t0.addingTimeInterval(6)) == nil)
        Avisos24ChipPedido.pedir(.pendientes, ahora: t0)
        #expect(Avisos24ChipPedido.consumir(ahora: t0.addingTimeInterval(121)) == nil)
    }

    @Test("«Marcar todo como leído» marca solo los del chip y deja «Por vencer» sin tocar")
    func marcarLeidos_soloLosDados() throws {
        let carpeta = FileManager.default.temporaryDirectory
            .appendingPathComponent("chipavisos-\(UUID().uuidString)", isDirectory: true)
        AvisosGuardados24Almacen.carpetaDePrueba = carpeta
        defer {
            AvisosGuardados24Almacen.carpetaDePrueba = nil
            do { try FileManager.default.removeItem(at: carpeta) } catch {
                print("ChipAvisosAlmacenTests: Error borrando la carpeta de prueba: \(error)")
            }
        }
        let ahora = Date.now
        for (id, tipo) in [("d", TipoAviso24.deuda), ("i", .informe), ("v", .venceHoy)] {
            AvisosGuardados24Almacen.agregar(
                AvisoGuardado24(id: id, tipoRaw: tipo.rawValue, titulo: "PRUEBA-\(id)", cuerpo: "", destino: nil,
                                fecha: ahora, leido: false), ahora: ahora)
        }
        let antes = AvisosGuardados24Almacen.leer(ahora: ahora)
        let delChip = Set(AvisosGuardados24Logica.delChip(antes).filter { !$0.leido }.map(\.id))
        #expect(delChip == ["d", "i"])

        AvisosGuardados24Almacen.marcarLeidos(delChip)

        let despues = AvisosGuardados24Almacen.leer(ahora: ahora)
        #expect(AvisosGuardados24Logica.noLeidosDelChip(despues) == 0)
        #expect(AvisosGuardados24Logica.porVencer(despues).map(\.id) == ["v"])
    }

    @Test("Tocar la notificación de un aviso con destino inbox pide su chip y lo deja leído")
    func marcarLeidoPorDestino_pideChip() throws {
        let carpeta = FileManager.default.temporaryDirectory
            .appendingPathComponent("chipavisos-\(UUID().uuidString)", isDirectory: true)
        AvisosGuardados24Almacen.carpetaDePrueba = carpeta
        defer {
            AvisosGuardados24Almacen.carpetaDePrueba = nil
            do { try FileManager.default.removeItem(at: carpeta) } catch {
                print("ChipAvisosAlmacenTests: Error borrando la carpeta de prueba: \(error)")
            }
        }
        _ = Avisos24ChipPedido.consumir()
        let ahora = Date.now
        AvisosGuardados24Almacen.agregar(
            AvisoGuardado24(id: "r", tipoRaw: TipoAviso24.recordatorio.rawValue, titulo: "PRUEBA-r", cuerpo: "",
                            destino: "inbox", fecha: ahora, leido: false), ahora: ahora)

        AvisosGuardados24Almacen.marcarLeidoPorDestino("inbox")

        #expect(Avisos24ChipPedido.consumir() == .avisos)
        #expect(AvisosGuardados24Almacen.leer(ahora: ahora).first?.leido == true)

        // Un destino fuera de la Bandeja no pide chip.
        AvisosGuardados24Almacen.marcarLeidoPorDestino("groups/abc")
        #expect(Avisos24ChipPedido.consumir() == nil)
    }
}
