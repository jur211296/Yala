#!/usr/bin/env python3
"""Variante B, SOLO para medir: quita los botones bajo el hero y deja el flotante siempre visible.
Se aplica sobre una COPIA del árbol (perfil.sh), nunca sobre el worktree. Uso: variante_b.py <copia>
Cada reemplazo debe casar exactamente una vez: si el código cambia, falla en vez de medir otra cosa."""
import sys, pathlib
R = pathlib.Path(sys.argv[1])
def rep(rel, viejo, nuevo, n=1):
    p = R / rel; s = p.read_text()
    assert s.count(viejo) == n, f"{rel}: {s.count(viejo)} != {n} :: {viejo[:60]}"
    p.write_text(s.replace(viejo, nuevo)); print("ok", rel)

# 1) El botón de arriba de Estadísticas, Registros, Presupuestos, Pagos y Grupos: fuera, y enciende el flotante.
rep("Yala/App/Views/Shared/TopPrimaryAction.swift",
    """    func body(content: Content) -> some View {
        content
            .onScrollVisibilityChange(""",
    """    func body(content: Content) -> some View {
        Color.clear.frame(height: 0).onAppear { showsFloating = true }
    }
    func bodyViejo(content: Content) -> some View {
        content
            .onScrollVisibilityChange(""")
# 2) Panel: sin fila de acciones; flotante siempre (umbrales que nunca lo apagan, y nace encendido).
rep("Yala/App/Views/Panel/PanelView.swift",
    "                        if !isQuietArrival {\n                        PanelQuickActionsRow(",
    "                        if false {\n                        PanelQuickActionsRow(")
rep("Yala/App/Views/Panel/PanelView.swift",
    "@State private var showFloatingActions = false",
    "@State private var showFloatingActions = true")
rep("Yala/App/Views/Panel/PanelView.swift",
    "floatingActionsShowAt: CGFloat = 180", "floatingActionsShowAt: CGFloat = -.infinity")
rep("Yala/App/Views/Panel/PanelView.swift",
    "floatingActionsHideAt: CGFloat = 150", "floatingActionsHideAt: CGFloat = -.infinity")
# 3) Estadísticas y Registros: nacen encendidos y el cambio de chip no los apaga.
rep("Yala/App/Views/Statistics/DetailContainerView.swift",
    "@State private var showFloatingActions = false", "@State private var showFloatingActions = true")
rep("Yala/App/Views/Statistics/DetailContainerView.swift",
    "                // Cada subpestaña monta su scroll desde arriba, con su fila a la vista.\n                showFloatingActions = false",
    "                showFloatingActions = true")
rep("Yala/App/Views/Records/RecordsStandaloneView.swift",
    "@State private var showFloatingActions = false", "@State private var showFloatingActions = true")
# 4) Planificación y Grupos: nacen encendidos.
rep("Yala/App/Views/Planning/BudgetsListView.swift",
    "@State private var showFloatingNew = false", "@State private var showFloatingNew = true")
rep("Yala/App/Views/Groups/GroupsContainerView.swift",
    "@State private var showFloatingActions = false", "@State private var showFloatingActions = true")
rep("Yala/App/Views/Planning/ScheduledPaymentsView.swift",
    "@State private var showFloatingNew = false", "@State private var showFloatingNew = true")
