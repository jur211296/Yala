Yala
# Ver el flujo de caja completo en la web
---
card: YAL-862
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/FlujoDeCaja.tsx, webapp/src/worker/lecturas/flujo.ts, webapp/test/paridad2-flujo-consulta/, tickets/backlog/2026-12-29-paridad-flujo-de-caja-consulta-1.md, tickets/done/2026-12-29-paridad-flujo-de-caja-consulta-1.md, tickets/backlog/2026-12-29-paridad-flujo-de-caja-consulta-2.md, tickets/done/2026-12-29-paridad-flujo-de-caja-consulta-2.md
---

## Contexto

Escrito el 2026-12-29 18:43 (hora de Lima).

La auditoría de paridad entre la app iOS y Yala web del 29-dic-2026 encontró diferencias en datos, cálculos y pantallas. Jürgen aprobó el 29-dic-2026 las 12 decisiones de producto recomendadas (decisión registrada 01MB176MTV0GZP76GPJDFSCMM6) y la primera ola de arreglos, que ya está hecha o en curso. El 29-dic-2026 a las 18:36 (hora de Lima) pidió seguir con el resto de la auditoría, poco a poco, en distintos encargos. Este encargo es de la segunda ola. Este trabajo es para la versión 2.4 y su PR va a la rama `2.4`. Sigue vigente la decisión del 28-dic: la tarjeta de tipo de cambio cuenta la pérdida solo de los dólares que aún se tienen y se puede ocultar con una «X» hasta que el tipo de cambio cambie de forma importante.

## Qué se pide

1. Resuelve todos los arreglos de estos tickets de paridad, con el ejemplo y la prueba de cierre de cada diferencia:

   - `tickets/backlog/2026-12-29-paridad-flujo-de-caja-consulta-1.md` — **Flujo de caja: verlo completo (1 de 2)**. Ya se puede consultar en la web; falta abrir cada línea, sus pagos y las gráficas. (EST-61, EST-62, EST-63, EST-64)
   - `tickets/backlog/2026-12-29-paridad-flujo-de-caja-consulta-2.md` — **Flujo de caja: verlo completo (2 de 2)**. Ya se puede consultar en la web; falta abrir cada línea, sus pagos y las gráficas. (EST-67, EST-70, EST-71, EST-72)

   Antes de editar, comprueba en el código actual si algún arreglo ya quedó hecho por la primera ola u otro cambio; si lo está, verifícalo con su ejemplo y no lo repitas. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas.

2. **Decisiones aprobadas por Jürgen (29-dic-2026).** Son definitivas y mandan sobre cualquier propuesta distinta de los tickets. Aplica las que corresponden a tus arreglos y no contradigas ninguna:

   1. La web pide permiso antes de usar Yala IA, con el mismo permiso guardado en la cuenta.
   2. Los límites del plan gratis (cuentas y presupuestos) son iguales en la web que en el iPhone.
   3. La prueba gratis sigue una sola regla, contada en la cuenta y no en cada aparato: la de la web.
   4. La Comparativa corta en hoy en todas partes.
   5. Las devoluciones restan en los gráficos por categoría, en los dos lados.
   6. Eliminar un pago planificado no borra sus registros.
   7. En la conciliación viene elegido el monto del banco, en los dos lados.
   8. «Tu gasto del mes» cuenta hasta hoy.
   9. El ojo tapa todos los montos.
   10. Con «Solo gastos», la tarjeta de saldo se oculta en los dos lados.
   11. ⌘K abre la búsqueda en los dos lados.
   12. A la app pasan primero importar eligiendo columnas y el gasto por comercio.

3. **Preguntar, no saltar.** No te saltes ningún arreglo ni ticket. Si un ticket deja abierta una decisión de producto que Jürgen todavía no tomó, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación, y mientras tanto avanza con lo demás. Las decisiones ya tomadas se aplican sin volver a preguntar.

4. **Detalles de este encargo.**

   - Si hace falta SQL, escríbelo en `webapp/supabase/` con su rollback y su prueba, con un nombre libre desde `web9_07` en adelante: antes de elegirlo, confirma que no exista en `origin/2.4` ni en los PR abiertos. **No lo apliques en ningún entorno**: en la sección «Despliegue» del PR indica que Dan debe aplicarlo en staging y producción antes de desplegar la web. La web no debe romperse si el SQL todavía no está aplicado.

5. **Diseño y textos.** Cualquier UI nueva usa Mobbin como referencia. Antes de diseñarla, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas y en el archivo de textos de su área.

6. **Pruebas.** Escribe las pruebas nuevas de la web en `webapp/test/paridad2-flujo-consulta/`, y corre las que cubren el cambio. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos.

7. **Entrega.** Arranca ya sobre la rama base `origin/2.4` y trabaja en ella. No esperes el CI ni a otro PR. Actualiza tu rama sobre la base una sola vez antes de abrirlo. Mueve cada ticket de esta lista de `tickets/backlog/` a `tickets/done/` con `git mv`, pon `status: done` y agrega una breve resolución. Abre un solo PR hacia `2.4` con `Part of YAL-862` en el cuerpo y déjalo en integración automática. Commits y PR van sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Si el cambio se ve, deja capturas de antes y después en `capturas/`.

## Qué NO hay que tocar

- Los tickets de paridad de otras sesiones o de otras olas, y las funciones que no estén en los tickets de arriba. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios, y los textos traducidos necesarios.
- No despliegues la web a producción ni publiques la política de privacidad: la web sale con la 2.4. No despliegues nada por tu cuenta ni apliques SQL.
- No modifiques ni borres datos reales de usuarios.

## Cómo se sabe que está bien

- Cada ejemplo de los tickets de arriba da el mismo resultado en la app y en la web, conforme a las decisiones aprobadas, y hay pruebas automáticas para los cálculos y guardados que cambian.
- Las pruebas relacionadas pasan y no queda ningún arreglo sin resolver.
- Los tickets de este encargo están en `tickets/done/` y el PR hacia `2.4` quedó abierto. La card es YAL-862.

## Cierre

Deja el PR abierto y cierra la sesión tú mismo. En el resumen de cierre incluye las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Termina con `/cerrar-total`.

---

## Paso 0

Medido el 2026-12-30 sobre `ba0b3f588`: ninguno de los 8 arreglos estaba hecho en `2.4`. Nada de esto es una decisión vital; en todo manda «como en el iPhone».

- **Cifra de arriba (EST-72).** La del iPhone: con cuánto terminas el mes elegido. La del último mes del plan pasa a la gráfica de cierres («Saldo a fin de junio»), como en la hoja «Gráficas».
- **«?».** Explica la cifra que se ve, con el texto del iPhone en el mes en curso. En los demás meses el iPhone explica otra magnitud (lo que queda en el mes); la web dice la que enseña.
- **Guía de tres pasos y deslizar.** La guía sale en el iPhone solo al crear el plan, y la web todavía no lo crea: no se porta. En lugar de deslizar, flechas de mes anterior y siguiente.
- **Filas (EST-63, EST-64).** Ingresos y Gastos, cada categoría abierta en sus líneas como en el iPhone, y se pliega. Lo anotado sin subcategoría va como fila propia.
- **Detalle de la línea (EST-61, EST-62).** Se lee en su propia ruta (`/api/flujo-de-caja/linea`), porque pide seis meses, registros y pagos que la pantalla no necesita. Solo consulta: elegir pagos y cambiar límites son de «crear y cambiar tu plan».
- **Gráficas (EST-67).** «Ahorro mensual» y «Gastos por revisar», que es lo que pide el arreglo, con la frase por reglas del iPhone. El comentario con IA no se pide: no entra.
- **Predicción (EST-70).** Port de `PrediccionGasto`, con los casos de sus pruebas en Swift.
- **SQL.** No hace falta: las columnas ya las abre `web8_04`.
- **Textos.** Los del iPhone en los 16 idiomas, tomados de sus `.strings`; a mano solo lo que el iPhone no dice.
- **Ficheros fuera del `toca`.** `rutas.ts` (una línea), `flujoCalculo.ts`, los textos y el CSS del flujo, y piezas nuevas en carpeta propia.
