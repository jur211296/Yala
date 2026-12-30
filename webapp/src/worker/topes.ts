/** Los topes de un registro, los mismos que en la app. Aparte y sin dependencias: los leen la escritura y la página. */

/** Lo más largo de una nota (`DescriptionLimit` de la app). Un nombre —una venta, un préstamo, un gasto de grupo— se queda en 120. */
export const NOTA_MAX = 500;
export const NOMBRE_MAX = 120;

/** El monto más alto (`NewTransactionViewModel.isAmountValid`). */
export const IMPORTE_MAX = 999_999_999;

/** Hacia atrás no hay límite; esto solo para una fecha a medio escribir, como el año 0201. */
export const PRIMER_DIA = "1900-01-01";
