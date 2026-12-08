//
//  IntegracionesView.swift
//  Yala
//
//  Ajustes › Preferencias › Integraciones (2.4, parte 1, ronda 2 aprobada por Jürgen el 8-dic): una sola página con dos
//  grupos, «Se anotan solos» y «Asistentes». Cada fila lleva ícono, nombre, chip de estado y flecha, sin interruptores:
//  la fila abre siempre su detalle y el interruptor vive dentro. El «?» abre una hoja con una sección por integración.
//

import SwiftData
import SwiftUI

struct IntegracionesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext

    @State private var estado = IntegracionesEstado.compartido
    @State private var muestraAyuda = false

    var body: some View {
        let foto = estado.foto(
            correosTieneCuenta: IntegracionesCuenta.correos(),
            iaTieneCuenta: IntegracionesCuenta.ia(),
            cuenta: IntegracionesCuenta.id())
        YalaSettingsList {
            YalaSettingsSection(L10n.Integraciones24.groupSolo) {
                ForEach(IntegracionKind.de(.seAnotanSolos)) { kind in
                    fila(kind, chip: IntegracionChipLogic.chip(kind, foto: foto))
                }
            } footer: {
                IntegracionesCandado()
            }
            YalaSettingsSection(L10n.Integraciones24.groupAsistentes) {
                ForEach(IntegracionKind.de(.asistentes)) { kind in
                    fila(kind, chip: IntegracionChipLogic.chip(kind, foto: foto))
                }
            }
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Integraciones24.title)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            if !settingsListIsAlongside {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) { dismiss() }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarButton(systemName: "questionmark", label: L10n.Integraciones24.helpButton) {
                    muestraAyuda = true
                }
                .accessibilityIdentifier("integraciones_help")
            }
        }
        .sheet(isPresented: $muestraAyuda) {
            IntegracionesAyudaSheet()
        }
        .onAppear { estado.refrescarLocal(context: modelContext) }
        .task { await refrescarRemoto() }
        .onChange(of: scenePhase) { _, fase in volvio(fase) }
        .accessibilityIdentifier("integraciones_root")
    }

    private func fila(_ kind: IntegracionKind, chip: IntegracionChip) -> some View {
        NavigationLink(value: ProfileDestination.integracion(kind)) {
            AdaptiveRowStack(
                spacing: DS.Spacing.md,
                stackedSpacing: DS.Spacing.xs,
                leading: {
                    IntegracionIcono(kind: kind)
                    Text(kind.nombre)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                },
                trailing: {
                    IntegracionChipView(chip: chip, identifier: kind.chipID)
                })
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(kind.nombre), \(chip.texto)")
        .accessibilityHint(L10n.Integraciones24.rowHint())
        .accessibilityIdentifier(kind.filaID)
    }

    private func volvio(_ fase: ScenePhase) {
        guard fase == .active else { return }
        estado.refrescarLocal(context: modelContext)
        Task { await refrescarRemoto() }
    }

    private func refrescarRemoto() async {
        await estado.refrescarRemoto(
            correosTieneCuenta: IntegracionesCuenta.correos(),
            iaTieneCuenta: IntegracionesCuenta.ia(),
            cuenta: IntegracionesCuenta.id())
    }
}

/// El candado bajo «Se anotan solos»: lo que Yala puede y no puede hacer.
struct IntegracionesCandado: View {
    var body: some View {
        Label {
            Text(L10n.Integraciones24.lock)
        } icon: {
            Image(systemName: "lock.fill")
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("integraciones_lock")
    }
}
