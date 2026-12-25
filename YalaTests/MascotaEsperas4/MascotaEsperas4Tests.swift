//
//  MascotaEsperas4Tests.swift
//  YalaTests
//
//  La Gota al entrar a tu cuenta, en iCloud, la nube, la divisa y la invitación (card YAL-728): qué gesto lleva cada espera,
//  dónde no sale, qué cifras enseña Restaurar, los textos en los 16 idiomas y que con la mascota apagada cada pantalla
//  sigue teniendo la espera de siempre.
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import Yala

// MARK: - El gesto

@Suite
struct GotaDeEsperaTests {

    /// Al empezar la espera el objeto asoma enseguida, no segundos después.
    @Test(arguments: [MascotaEstado.ayuda, .propone, .loHizo, .invita])
    func elObjeto_seVeEnseguida(estado: MascotaEstado) {
        #expect(MascotaEsperaPose.pose(estado, segundo: 0.6, sigue: true).objetoOpacidad > 0.95)
    }

    /// Lo que se hace una vez termina con la cara y el objeto a la vista, y ya no se mueve.
    @Test
    func laCelebracion_seHaceUnaVez_yQuedaQuieta() {
        let fin = MascotaEsperaPose.pose(.loHizo, segundo: MascotaEsperaPose.duracionUnaVez, sigue: false)
        #expect(fin.objetoOpacidad == 1)
        #expect(fin.caraPrincipal == 1)
        #expect(fin.desplazamientoY == 0)
        for t in [5.0, 9.6, 60] {
            #expect(MascotaEsperaPose.pose(.loHizo, segundo: t, sigue: false) == fin)
        }
    }

    @Test
    func conTextoDeAccesibilidad_baja_yATamanoNormalNo() {
        #expect(GotaDeEsperaLado.visible(180, tipoDeLetra: .large) == 180)
        #expect(GotaDeEsperaLado.visible(180, tipoDeLetra: .xxxLarge) == 180)
        #expect(GotaDeEsperaLado.visible(180, tipoDeLetra: .accessibility1) == MascotaLado.grande)
    }
}

// MARK: - Entrar a tu cuenta

@Suite
struct EsperaDeCuentaTests {
    @Test
    func cadaEspera_tieneSuGesto() {
        #expect(EsperaDeCuenta.revisarICloud.estado == .ayuda)
        #expect(EsperaDeCuenta.comprobar.estado == .pensando)
        #expect(EsperaDeCuenta.verificar.estado == .pensando)
        #expect(EsperaDeCuenta.crear.estado == .propone)
        #expect(EsperaDeCuenta.activar.estado == .propone)
        #expect(EsperaDeCuenta.conectar(0.22).estado == .sincronizando)
        #expect(EsperaDeCuenta.conectar(0.99).estado == .sincronizando)
        #expect(EsperaDeCuenta.conectar(1).estado == .loHizo)
        #expect(!EsperaDeCuenta.conectar(1).repite)
        #expect(EsperaDeCuenta.conectar(0.5).repite)
    }
}

// MARK: - Restaurar desde iCloud

@Suite
struct RestaurarConGotaTests {
    private func cifras(registros: Int = 0, cuentas: Int = 0, categorias: Int = 0, presupuestos: Int = 0,
                        grupos: Int = 0) -> ICloudAccountSummary {
        ICloudAccountSummary(userName: nil, accountsCount: cuentas, transactionsCount: registros, budgetsCount: presupuestos,
                             groupsCount: grupos, primaryCurrencyCode: nil, categoriesCount: categorias)
    }

    /// Quien no tenía copia también llega al final: no se le dice que sus datos volvieron ni se celebra.
    @Test
    func volvieron_soloSiICloudTermino_yTrajoAlgo() {
        typealias L = RestaurarConGotaLogica
        #expect(L.volvieron(fase: .completed, cifras: cifras(registros: 3)))
        #expect(!L.volvieron(fase: .completed, cifras: cifras()))
        #expect(!L.volvieron(fase: .completed, cifras: nil))
        #expect(!L.volvieron(fase: .partial, cifras: cifras(registros: 3)))
        #expect(!L.volvieron(fase: .importing, cifras: cifras(registros: 3)))

        #expect(L.estado(fase: .connecting, cifras: nil) == .pensando)
        #expect(L.estado(fase: .importing, cifras: cifras(cuentas: 1)) == .sincronizando)
        #expect(L.estado(fase: .completed, cifras: cifras(cuentas: 1)) == .loHizo)
        #expect(L.estado(fase: .completed, cifras: cifras()) == .reposo)
        #expect(L.estado(fase: .partial, cifras: cifras(cuentas: 1)) == .sincronizando)
    }

    /// Las cuatro filas salen desde el principio, sin cifra hasta que llega algo; un cero solo se afirma al terminar.
    @Test
    func lasFilas_salenDesdeElPrincipio() {
        typealias L = RestaurarConGotaLogica
        let tipos: [RestoreFoundRowsLogic.Kind] = [.transactions, .accounts, .categories, .budgets]
        let alEmpezar = L.filas(fase: .connecting, cifras: nil)
        #expect(alEmpezar.map(\.tipo) == tipos)
        #expect(alEmpezar.allSatisfy { $0.cifra == nil })

        let llegando = L.filas(fase: .importing, cifras: cifras(registros: 2351, cuentas: 2))
        #expect(llegando.map(\.cifra) == [2351, 2, nil, nil])

        let alFinal = L.filas(fase: .completed, cifras: cifras(registros: 2351, cuentas: 2, categorias: 62))
        #expect(alFinal.map(\.cifra) == [2351, 2, 62, 0])

        let sinTiempo = L.filas(fase: .partial, cifras: cifras(registros: 2351))
        #expect(sinTiempo.map(\.cifra) == [2351, nil, nil, nil], "Se acabó el tiempo, pero lo demás puede llegar.")
    }

    @Test
    func losGrupos_soloSiHay() {
        let filas = RestaurarConGotaLogica.filas(fase: .importing, cifras: cifras(registros: 1, grupos: 2))
        #expect(filas.last == .init(tipo: .groups, cifra: 2))
        #expect(filas.count == 5)
    }
}

// MARK: - La nube

@Suite
struct HiloDeLaNubeTests {
    typealias Paso = CloudProgressStepsLogic.Step

    @Test
    func laGota_bajaConElPasoEnMarcha_yCelebraAlFinal() {
        let paradas = (0...4).map { activo in
            HiloDeLaNubeLogica.parada([.connect, .prepare, .upload, .confirm].enumerated().map { indice, tipo in
                Paso(kind: tipo, state: indice < activo ? .done : (indice == activo ? .active : .pending))
            })
        }
        #expect(paradas.map { $0?.indice } == [0, 1, 2, 3, 3])
        #expect(paradas.map { $0?.estado } == [.ayuda, .pensando, .escucha, .ayuda, .bienvenida])
    }

    /// Sin mascota mientras se borra de iCloud lo de antes: ahí queda la ruedita.
    @Test
    func borrandoLoDeAntes_noSale() {
        let pasos = CloudProgressStepsLogic.reverseSteps(phase: .notStarted, waitingForICloud: false, wipingDeleted: 12,
                                                         startingReverse: true, pending: nil, firstPending: nil)
        #expect(pasos.first?.kind == .wipePrior)
        #expect(HiloDeLaNubeLogica.parada(pasos) == nil)
    }

    @Test
    func esperandoAICloud_laGotaEstaEnEsePaso() {
        let pasos = CloudProgressStepsLogic.forwardSteps(phase: .verifying, adoptEffectPending: false, waitingForICloud: true,
                                                         upload: nil)
        #expect(HiloDeLaNubeLogica.parada(pasos) == .init(indice: 2, estado: .pensando))
        #expect(HiloDeLaNubeLogica.parada([]) == nil)
    }
}

// MARK: - La divisa

@Suite
struct DivisaConGotaTests {
    @Test
    func unGestoPorPaso_yNingunoSiNoSeHizo() {
        #expect(DivisaConGota.estado(.tasas(hechos: 1, total: 30)) == .pensando)
        #expect(DivisaConGota.estado(.registros(hechos: 1, total: 312)) == .cuentaSinTomarPartido)
        #expect(DivisaConGota.estado(.guardando) == .propone)
        #expect(DivisaConGota.estado(.terminada(.init(registros: 1, aproximados: 0, planes: 0, borradores: 0))) == .loHizo)
        #expect(DivisaConGota.estado(.cancelada) == nil)
        #expect(DivisaConGota.estado(.sinConexion(dias: 3)) == nil)
    }
}

// MARK: - Textos y cableado

@Suite
struct MascotaEsperas4CableadoTests {
    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// La fuente sin comentarios.
    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test
    func elTextoNuevo_estaEnLosDieciseisIdiomas() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaEsperas4.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin su tabla")
            #expect(datos.count == 1)
            #expect(!(datos["mascotaEsperas4.restaurar.volvieron"] ?? "").isEmpty, "\(idioma) sin el texto")
        }
        #expect(!MascotaEsperas4Texto.tusDatosVolvieron.hasPrefix("mascotaEsperas4."), "La tabla no se carga en la app.")
    }

    /// Cada pantalla pregunta por la mascota y conserva su espera de hoy para cuando está apagada.
    @Test(arguments: [
        ("Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift", "muestraMascota(en: .bienvenida)",
         "EsperaDeCuentaConGota(", "ProgressView()"),
        ("Yala/App/Views/Onboarding/WelcomeGroupsGateView.swift", "muestraMascota(en: .bienvenida)",
         "EsperaDeCuentaConGota(", "ProgressView()"),
        ("Yala/App/Views/Onboarding/WelcomeCloudSignInView.swift", "muestraMascota(en: .bienvenida)",
         "EsperaDeCuentaConGota(", "ProgressView()"),
        ("Yala/App/Views/Groups/FullModeActivationFinaleView.swift", "muestraMascota(en: .bienvenida)",
         "EsperaDeCuentaConGota(", "ProgressView()"),
        ("Yala/App/Views/Onboarding/RestoreProgressView.swift", "muestraMascota(en: .bienvenida)",
         "RestaurarConGota(", "processingCircle"),
        ("Yala/App/Views/Settings/CloudProgressStepsView.swift", "muestraMascota(en: .vaciosErroresCarga)",
         ".hiloDeLaNube(", "ProgressView()"),
        ("Yala/App/Views/Accounts/CambioDeDivisa/CambioDeDivisaPantalla.swift", "muestraMascota(en: .vaciosErroresCarga)",
         ".gotaSentada(", "checkmark.circle.fill"),
        ("Yala/App/Views/Onboarding/WelcomeInviteOpeningView.swift", "muestraMascota(en: .bienvenida)",
         "GotaDeEspera(", "ProgressView()"),
    ])
    func cadaPantalla_miraElInterruptor_yConservaLaDeHoy(ruta: String, interruptor: String, gota: String, hoy: String) throws {
        let fuente = try Self.codigo(ruta)
        #expect(fuente.contains(interruptor))
        #expect(fuente.contains(gota))
        #expect(fuente.contains(hoy))
    }

    /// Con «Reducir movimiento» la Gota va quieta: la grande lo pregunta ella y la chica es `MascotaGota`, que ya lo hace.
    @Test
    func conReducirMovimiento_laGotaVaQuieta() throws {
        #expect(!MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: true))
        let grande = try Self.codigo("Yala/App/DesignSystem/MascotaEsperas1/GotaDeEspera.swift")
        #expect(grande.contains("MascotaGota.anima(pedida: !terminado, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento)"))
        #expect(grande.contains("guard terminado, animacionPermitida, !reducirMovimiento else { return .quieta(estado) }"))
        let hilo = try Self.codigo("Yala/App/DesignSystem/MascotaEsperas4/HiloDeLaNube.swift")
        #expect(hilo.contains("MascotaGota(estado: parada.estado"))
        #expect(hilo.contains("reduceMotion: reducirMovimiento"))
    }

    /// Borrar datos y cerrar sesión van sin mascota: esas esperas no dicen qué espera son.
    @Test
    func losBorrados_yElCierreDeSesion_vanSinGota() throws {
        let iCloud = try Self.codigo("Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift")
        #expect(iCloud.components(separatedBy: "espera: .").count == 2, "Solo «Revisando qué hay en tu iCloud…» lleva la Gota.")
        #expect(iCloud.contains("espera: .revisarICloud"))
        let grupos = try Self.codigo("Yala/App/Views/Onboarding/WelcomeGroupsGateView.swift")
        #expect(grupos.components(separatedBy: "espera: .").count == 2, "Solo «Comprobando…» lleva la Gota.")
        #expect(grupos.contains("espera: .comprobar"))
    }
}
