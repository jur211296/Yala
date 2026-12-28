Yala
# Más: agregar Cuotas y Metas en la sección Planificación
---
card: YAL-799
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Logic/VistaMas24/VistaMasArmado.swift, Yala/App/Views/More/MoreView.swift, Yala/App/Views/More/VistaMas24/MoreAccess+Presentacion.swift, Yala/App/Models/SceneNavigation.swift, YalaTests/VistaMas24/VistaMasArmadoTests.swift, tickets/done/2026-12-28-cuotas-y-metas-en-mas.md
---

## Contexto

Escrito el 2026-12-28. Al probar la build 10 de Yala 2.4, Jürgen señaló con captura que **Cuotas y Metas no aparecen en «Más»** (t2591u) y pidió encolar el arreglo ya mismo (t2591s14021-respuesta).

`PlanningTab` ya tiene cuatro pestañas (`budgets`, `scheduledPayments`, `installments`, `goals`), pero `MoreAccess` en `VistaMasArmado.swift` solo tiene `budgets` y `scheduledPayments` dentro de `.planning`. Por eso Cuotas y Metas no aparecen ni en la sección Planificación de «Más» ni como opción para «Arriba, en grande».

## Qué se pide

1. **Agregar `.installments` (Cuotas) y `.goals` (Metas) a `MoreAccess`** en `VistaMasArmado.swift`, asignadas a `.planning`, sin renombrar los `rawValue` existentes.
2. **Presentación en `MoreAccess+Presentacion.swift`:** icono (`PlanningTab.installments.icon` / `PlanningTab.goals.icon`), título (`displayName`), subtítulo corto y color coherente con el Design System y el resto de filas de «Más». Si agregas subtítulos nuevos, en español neutro latinoamericano y en los 16 idiomas en su propio bloque (`Yala/Resources` no se reserva).
3. **Navegación en `MoreView.swift` y `SceneNavigation.swift`:** tocar Cuotas abre Planificación en `.installments` y tocar Metas abre Planificación en `.goals` (mismo patrón que `navigateToBudgets` / `navigateToScheduledPayments`). También deben funcionar si el usuario las elige en «Arriba, en grande» (`MoreTopAccessEditorBlock`).
4. **Diseño y Mobbin (regla de Jürgen del 17-dic):** al ser filas nuevas en la pantalla «Más» y posibles tarjetas en «Arriba, en grande», revisa coherencia visual en modo claro y oscuro y deja nota breve de referencias de Mobbin si ajustas algún detalle visual.
5. **Pruebas:**
   - Actualizar y ampliar `YalaTests/VistaMas24/VistaMasArmadoTests.swift` para cubrir Cuotas y Metas en Planificación y en «Arriba, en grande».
   - Permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP (tope: 2 simuladores en la Max, 1 en la Mini). Compila una vez y corre las pruebas filtradas sin recompilar.
6. **Cierre y entrega:**
   - Commits y PR sin firma de IA (el hook la rechaza).
   - Deja la nota en `tickets/done/2026-12-28-cuotas-y-metas-en-mas.md` y termina con `/cerrar-total` (cierre autónomo).

## Qué NO hay que tocar

- No cambies los `rawValue` existentes de `MoreAccess`.
- No modifiques la lógica interna de Cuotas, Metas ni `PlanningView`.

## Paso 0 — decisiones

> Resueltas en autónomo: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Dónde van los subtítulos nuevos?** → En `Localizable.strings`, junto a los demás `more.subtitle.*`.
Por qué: son hermanos de los que ya existen y los cubre la paridad. Alternativa descartada: la tabla `VistaMas24`, que es solo del editor.

**D2 · ¿Qué color lleva cada una?** → Cuotas, índigo; Metas, verde azulado.
Por qué: ningún acceso los usa. Alternativa descartada: rojo para Cuotas, que se lee como alerta.

**D3 · ¿En qué orden?** → El de las pestañas de Planificación: Presupuestos, Pagos planificados, Cuotas, Metas.

**D4 · ¿Se toca algo fuera del `toca:`?** → Sí: `L10n.swift`, los 16 `Localizable.strings`, `VistaMasUITests` y la cobertura.
Por qué: los subtítulos y la prueba de que cada fila abre su pantalla lo piden.

**D5 · Las dos decisiones pendientes que trae el encargo** → Aquí se incorpora la de «Más» (16:16). La de la edición en la conciliación (16:15) la lleva la sesión `conciliador-editar-como-transaccion`, viva en la Mini.
