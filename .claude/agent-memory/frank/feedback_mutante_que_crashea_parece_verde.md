---
name: mutante-que-crashea-parece-verde
description: Un mutante que revienta el proceso de tests deja «✔ Test run … passed» en el log tras el relanzamiento; clasificar mutantes por ese texto lo da por superviviente.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Mutante que crashea parece verde"
---

En la tanda de mutantes del conciliador (9-dic-2026), «12 meses en vez de 13» salió **VERDE (sobrevive)**. Mi script
buscaba `✘ Test run` / `✔ Test run` en la salida. El mutante sí moría: el `#expect(count == 13)` fallaba y la línea
siguiente, `meses[12]`, reventaba con «Index out of range». Xcode relanza el proceso («Restarting after unexpected exit»)
y la corrida relanzada imprime `✔ Test run with N tests … passed` con las pruebas que quedaban. Exit 65 todo el rato.

**Why:** el veredicto por texto mintió en el caso donde más importa, el mutante que rompe fuerte; un «sobrevive» falso
manda a escribir pruebas que ya existen, o peor, a creer que una ya escrita no vigila nada.

**How to apply:** en un script de mutantes, el **código de salida** manda (`returncode != 0` o cualquier `✘` ⇒ muere); el
texto solo para separar «no compila». Y en la prueba, el conteo que protege un índice va con `try #require`, no con
`#expect`: así el mutante falla limpio en vez de tumbar la suite. Relacionado: [[tras-el-mutante-se-recompila]].
