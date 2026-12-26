---
id: maquetas-animaciones-resorte
status: done
priority: medium
area: "design, animation"
created: 2026-12-25
updated: 2026-12-25
card: YAL-29
source: "encargo 2026-12-25-maquetas-animaciones-resorte"
---

# Tres propuestas de animaciones de resorte para Yala

Propuesta visual, sin cambios en la app. Jürgen elige en el artifact y con eso se escribe el encargo de implementación.

Artifact: https://claude.ai/artifact/JjKMQbPGTPNmuqp92jAmBq (privado: la organización no permite compartirlo con enlace)

## Qué se propone

Seis momentos grabados en el simulador con la app real, en cuatro versiones: hoy, A, B y C.

| Momento | A · Sobrio | B · Medio | C · Expresivo |
|---|---|---|---|
| Abrir el Panel | Los bloques suben un poco | Cascada | Cascada desde más abajo, con desenfoque |
| Guardar un gasto | La fila se ilumina | La fila se ilumina más | El gasto vuela hasta su fila |
| Cambiar de período | Cifras que ruedan y barras que cambian | Igual, con rebote leve | Dígito a dígito, con más rebote |
| Abrir un presupuesto | Como hoy | La tarjeta se expande y vuelve | Como B |
| Tocar el + | Como hoy | Opciones escalonadas | Opciones que saltan |
| Mover la píldora | 0,3 s | 0,4 s | 0,5 s con rebote |

Recomendación: B, con el guardado de C.

## Lo que hay que resolver al implementar

- **Al cambiar de período, las filas que cambian de sitio se cruzan** y sus nombres se pisan un instante. Pasa en A, B y C.
- **El presupuesto que se expande no funciona sobre el empuje de hoy.** Medido en iOS 27.2: dentro de `ListDetailSplit` la transición de zoom no anima. La maqueta lo presenta a pantalla completa, y eso tapa la barra de pestañas. En el iPad debe seguir en su columna.
- **El vuelo de C necesita Últimos registros a la vista.** Si no lo está, hay que decidir otro final.
- **En B y C el Panel queda vacío bajo el saldo** unas 3 y 4 décimas, entre el esqueleto y la primera tarjeta. En A es cerca de 1 décima.
- **La batería no está medida**: falta el iPhone 14.

Con «Reducir movimiento», las tres quedan como la app de hoy. Comprobado con C en el simulador.

El código de la maqueta no está en el repo. Queda como parche en la Mini: `~/Claude/entregas/Yala--maquetas-animaciones-resorte/`.

## Encontrado de paso, en la app de hoy

Con letra grande en el iPhone SE, al abrir Yala el Panel enseña un instante «Aquí aparecerán tus datos» aunque sí haya datos. Se vio en la grabación de la app sin la maqueta. Captura: `hallazgo-hoy-letra-grande-aqui-apareceran-tus-datos.jpg`, en la evidencia de la misma carpeta.
