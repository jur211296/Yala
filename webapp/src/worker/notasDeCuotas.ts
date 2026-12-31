/**
 * Lo que las cuotas dejan escrito en tus registros, en el idioma de la página: la nota de un interés y la de una parte del saldo
 * inicial. Los textos del iPhone (`InteresCuotas.strings`, `SaldoInicialCuotas.strings` y `Cuotas24.strings`).
 */
interface Notas {
  /** El nombre de una compra sin nota ni categoría. */
  compra: string;
  saldoEnCuotas: string;
  interes: (titulo: string, cuota: number, total: number) => string;
}

export const NOTAS_DE_CUOTAS: Readonly<Record<string, Notas>> = {
  es: { compra: "Compra en cuotas", saldoEnCuotas: "Saldo inicial en cuotas", interes: (t, n, de) => `Interés · ${t}, cuota ${n} de ${de}` },
  "es-419": { compra: "Compra en cuotas", saldoEnCuotas: "Saldo inicial en cuotas", interes: (t, n, de) => `Interés · ${t}, cuota ${n} de ${de}` },
  "es-AR": { compra: "Compra en cuotas", saldoEnCuotas: "Saldo inicial en cuotas", interes: (t, n, de) => `Interés · ${t}, cuota ${n} de ${de}` },
  "es-ES": { compra: "Compra en cuotas", saldoEnCuotas: "Saldo inicial en cuotas", interes: (t, n, de) => `Interés · ${t}, cuota ${n} de ${de}` },
  en: { compra: "Installment purchase", saldoEnCuotas: "Starting balance in installments", interes: (t, n, de) => `Interest · ${t}, installment ${n} of ${de}` },
  "en-GB": { compra: "Instalment purchase", saldoEnCuotas: "Starting balance in instalments", interes: (t, n, de) => `Interest · ${t}, instalment ${n} of ${de}` },
  "pt-BR": { compra: "Compra parcelada", saldoEnCuotas: "Saldo inicial parcelado", interes: (t, n, de) => `Juros · ${t}, parcela ${n} de ${de}` },
  pt: { compra: "Compra parcelada", saldoEnCuotas: "Saldo inicial parcelado", interes: (t, n, de) => `Juros · ${t}, parcela ${n} de ${de}` },
  "pt-PT": { compra: "Compra a prestações", saldoEnCuotas: "Saldo inicial em prestações", interes: (t, n, de) => `Juros · ${t}, prestação ${n} de ${de}` },
  fr: { compra: "Achat en plusieurs fois", saldoEnCuotas: "Solde initial en plusieurs fois", interes: (t, n, de) => `Intérêts · ${t}, mensualité ${n} sur ${de}` },
  de: { compra: "Ratenkauf", saldoEnCuotas: "Anfangssaldo in Raten", interes: (t, n, de) => `Zinsen · ${t}, Rate ${n} von ${de}` },
  it: { compra: "Acquisto a rate", saldoEnCuotas: "Saldo iniziale a rate", interes: (t, n, de) => `Interessi · ${t}, rata ${n} di ${de}` },
  nl: { compra: "Aankoop in termijnen", saldoEnCuotas: "Beginsaldo in termijnen", interes: (t, n, de) => `Rente · ${t}, termijn ${n} van ${de}` },
  pl: { compra: "Zakup na raty", saldoEnCuotas: "Saldo początkowe w ratach", interes: (t, n, de) => `Odsetki · ${t}, rata ${n} z ${de}` },
  ja: { compra: "分割払いの買い物", saldoEnCuotas: "分割払いの初期残高", interes: (t, n, de) => `利息 · ${t}、${de}回中${n}回目` },
  "zh-Hans": { compra: "分期购物", saldoEnCuotas: "分期的初始余额", interes: (t, n, de) => `利息 · ${t}，第 ${n}/${de} 期` },
};

export const notasDe = (idioma: unknown): Notas => (typeof idioma === "string" && Object.hasOwn(NOTAS_DE_CUOTAS, idioma) ? NOTAS_DE_CUOTAS[idioma]! : NOTAS_DE_CUOTAS.es!);
