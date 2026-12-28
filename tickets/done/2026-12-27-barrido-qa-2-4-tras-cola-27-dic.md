---
id: 2026-12-27-barrido-qa-2-4-tras-cola-27-dic
status: done
priority: high
area: release
created: 2026-12-27
updated: 2026-12-28
card: YAL-792
source: encargo 2026-12-28-barrido-qa-2-4-tras-cola-27-dic (la siguiente sesión cierra 2.4 y sube a TestFlight)
---
# Barrido de 2.4 después de toda la cola del 27 de diciembre

**La subida puede seguir: sí, porque el barrido no encontró nada grave**, no hay campos de iCloud ni modelos nuevos que desplegar y
el código de la app que está en `2.4` es el que se midió.

Sesión en la Max, el 28-dic de 10:50 a 11:45 (Lima). Artifact visual: https://claude.ai/artifact/RB3pA4YaJKUx6JAjnhGe9z. Capturas en
`~/Claude/entregas/2026-12-28-barrido-qa-2-4-tras-cola-27-dic/evidencia/` (Max).

## Qué código se midió

- **`origin/2.4` en `8a928312d` más #1737 (`1a01482be`) y #1744 (`dfa4ff28d`)**, sumados en local sin choques. Árbol `8bd526773`; no
  se subió.
- #1737 entró durante el barrido (`702aad070`). Comparada con esa punta, la suma solo difiere, en código, en una prueba de #1744
  (`GuiasWebEnlaceTests`): **la app de `2.4` es la medida**.
- Comparación: **build 9**, compilada aparte desde `aa295aca0`. La 2.3.1 publicada no se compiló: ningún hallazgo es grave.

## PR abiertos (11:40)

| PR | Qué es | Estado |
|---|---|---|
| #1744 | Las seis guías web al día con 2.4 | Auto-merge. Sin rojos; sus pruebas unitarias esperan máquina. No cambia la app |
| #1695 | Material de la tienda de OpenAI | Borrador, solo documentos. No se tocó |

**#1737 estaba atascado por un rojo falso:** GitHub canceló su trabajo `gateway` a los 10 min, al descargar el repo, sin probar nada.
Se relanzó solo ese trabajo, pasó y el PR entró.

## PR desde la build 9

`git log --first-parent aa295aca0..702aad070`:

| PR | Qué es |
|---|---|
| #1743 | Panel legible con texto grande, cero sin signo, saldo inicial de Grupos que reconsulta |
| #1741, #1742 | Animaciones: abrir el Panel, cambiar de período, guardar un gasto, abrir un presupuesto, tocar el «+» |
| #1736, #1740 | «Mi mes»: en Panel, Estadísticas y Registros; en Presupuestos, avisos de Estadísticas e Informes |
| #1739, #1735 | Ofertas de Yala Pro: banda, aviso y código en la app; firma y campañas en el servidor |
| #1737 | «≈» en Pagos y Tendencias, y aviso de notificaciones en silencio |
| #1734 | La cifra grande se elige una vez |
| #1733 | Guardado más ágil, importación segura y pérdida por tipo de cambio |
| #1732 | La mascota se esconde en el borde derecho |
| #1731 | Retirada por canal de la tarjeta del correo, encendida (servidor) |
| #1719, #1717 | Guardar en una cuenta con miles de movimientos e importar miles de filas sin parar la pantalla |
| #1729, #1727, #1715, #1714 | Lotes chicos: marcas «≈» de widgets, detalle con texto grande, dictado, Bandeja, avisos de préstamos |
| #1738, #1730, #1716 | Pruebas y CI |
| #1718 | Guías de la web renombradas y con QR |
| #1711 a #1713, #1720 a #1726, #1728 | Documentos, maquetas y QA de la tarjeta del correo |

## Lo probado

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | La suite entera, una vez (17 Pro) | **20.847 en 2.704 suites, ninguna roja** |
| Interfaz | 11 casos de lo nuevo (8 clases) y 22 de regresión: conciliación, cuotas, saldo inicial, Bandeja, grupos, pagos, presupuestos, bienvenida | **33 de 33**, 17 min de 30. Ver «Un rojo del entorno» |
| Servidor, web y conector | Tipos y `npm test` | 1.588, 1.995 y 392 en verde; 94 del gateway saltadas, como siempre |
| Versión de tienda | Esquema `Yala` en Release, para simulador | Compila. Falta el archivado, que es de la sesión siguiente |
| Cifra grande | A mano: las tres opciones; Panel, Estadísticas y Registros | El mismo importe en los tres. «Te queda» (S/ 2,872.60) cuadra con la base de datos |
| «Mi mes» | A mano, con cobro el 15: Panel, Estadísticas, Registros, Presupuestos e Informes | Mismas fechas en los cinco. Entradas S/ 2,090.50 y salidas S/ 3,535.00, igual que la suma de la base de datos |
| Mascota | Prueba de interfaz, y a mano en el iPhone 14 | Se esconde, sigue escondida al reabrir y vuelve |
| Animaciones | Grabación del arranque del Panel, con y sin «Reducir movimiento»; prueba de guardar y de abrir un presupuesto | Con él puesto no hay desenfoque ni cascada |
| Yala Pro | Sin campaña y con una de prueba | Sin campaña, la página de siempre con «¿Tienes un código?». Con campaña, banda y aviso solo para quien corresponde |
| «≈» | A mano, con reales y sin tasa exacta | Sale en Panel, Tendencias (inicio, fin, promedio), Pagos, Informes y Estadísticas |
| Pérdida por tipo de cambio | A mano | La tarjeta sale en el Panel |
| Regresión | Bienvenida, Panel, Registros, Planificación, Cuotas, Ajustes, Permisos, Compartido, importar, exportar, Bandeja, Informes, Flujo de caja, volver del fondo | Bien |
| iPhone 14 real | Yala Dev con datos sembrados: Panel, mascota, presupuesto, Registros en inglés | Bien |

Pantallas en iPhone SE y 17 Pro Max, claro y oscuro, es-419, en y pt-BR, con texto normal, XXL y de accesibilidad. No todas las
combinaciones de cada pantalla.

**Un rojo del entorno:** `MovimientoAccionesUITests/test_guardar_laFilaAparece_yElPanelSigueVivo` cayó una vez porque el simulador
estaba en modo «teclado físico» (lo dice su mensaje). Con el simulador borrado, pasó.

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Card |
|---|---|---|---|---|---|
| H1 | iPhone SE, inglés, texto XXL: el nombre de la cifra de Estadísticas se corta, «Your money t…» | baja | no | Nuevo: en la build 9 salía entero (medido). Lo trae #1734 | [YAL-796](https://linear.app/yala-pe/issue/YAL-796) |
| H2 | iPhone SE, texto normal: el importe de la tarjeta «Saldo» de Tendencias del Panel se corta, «S/ 106,0….55» | baja | no | Ya estaba en la build 9 (medido); el código de esa cabecera es el mismo en 2.3.1 (leído) | [YAL-797](https://linear.app/yala-pe/issue/YAL-797) |

Ya tenían ticket y siguen igual: el «vs» de la gráfica de saldo dice un día de más, y las gráficas grandes se pisan con texto enorme.

## Para la sesión de cierre

1. No hace falta esperar a #1744 para la app: solo trae guías web y una prueba.
2. **Servidor, medido en solo lectura:** `GET /config` ya trae `pro.campaigns` vacía en staging y producción, y la ruta de la firma
   responde 401 sin sesión. El gateway con #1735 está desplegado. #1731 entró antes, así que debería ir en el mismo despliegue; eso
   es una deducción.
3. No se midió qué versión del conector de IA y de Yala web está desplegada.

## Lo que no se probó

- **Entrar con una cuenta en el iPhone 14.** Google pidió la contraseña de `test@yala-app.pe`. Al tocar «Entrar con Google» el
  teléfono ofreció antes la cuenta personal de Jürgen: no se cargó.
- Una compra con oferta: faltan la llave de compras y la oferta en App Store Connect.
- Dos teléfonos con iCloud real, un pago real por Apple Pay y correo, y Yala web con sesión.
- VoiceOver, el iPad y el iPhone Duo.
- La suite de interfaz entera: tope de 30 min.

## Datos y dispositivos

Todo fueron semillas locales; ninguna cuenta se tocó. El Pro Max temporal, eliminado; el 17 Pro y el SE, apagados. En el iPhone 14 queda
Yala Dev con este código, en la bienvenida y sin sesión.
