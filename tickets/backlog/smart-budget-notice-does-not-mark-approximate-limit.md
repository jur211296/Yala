---
id: smart-budget-notice-does-not-mark-approximate-limit
status: backlog
priority: low
area: budgets
created: 2026-12-22
updated: 2026-12-22
source: "Encargo 2026-12-22-arreglos-chicos-app-2212 (YAL-698)"
---

# El aviso «a punto de pasarte» no marca los montos aproximados

`AvisosInteligentesMotor.envios` escribe la predicción y el límite sin «≈», aunque salgan de una tasa aproximada. El aviso de
umbral ya lo lleva (YAL-698); este quedó fuera porque el encargo pedía no tocar el resto de avisos. Leído en el código.
