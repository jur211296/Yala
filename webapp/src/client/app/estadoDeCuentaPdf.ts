/**
 * Leer un estado de cuenta en el navegador (paridad web 2/9): el texto de un PDF y, de ese texto, los movimientos. Sin
 * dependencias, sin red y sin IA: un PDF con texto no sale del navegador. Lo usa `Conciliador.tsx` y lo prueba
 * `test/paridad/conciliador.test.ts`.
 *
 * El iPhone lee el estado de cuenta con IA (`EstadoDeCuentaLector`), que cuesta. La web no gasta: lee el texto que el
 * banco ya puso en el PDF. Dos partes:
 *
 * 1. `leerPdf`: los objetos del PDF (también los de las cajas `ObjStm`), los flujos comprimidos (`FlateDecode`, con el
 *    `DecompressionStream` de los navegadores, Node y los Workers), las páginas en su orden, y el contenido de cada una
 *    (`Tj`, `TJ`, `'` y `"`, con la posición de `Tm`, `Td`, `cm` y los formularios `Do`). Cada fuente traduce sus códigos
 *    con su `ToUnicode` o, si no tiene, con `WinAnsi` y sus `Differences`; sus anchos dicen dónde acaba cada trozo. Los
 *    trozos de la misma altura forman una línea, y los que quedan cerca, una celda.
 *    Un PDF con contraseña se abre aquí con la que escribe la persona (`pdfCifrado.ts`). Uno escaneado no trae texto: sus páginas
 *    son imágenes (`paginasEscaneadas`) y las lee la IA, con permiso (`lecturaConIA.ts`).
 * 2. `leerMovimientos`: de cada línea que empieza por una fecha, la descripción y el monto. Las cabeceras de columna
 *    (CARGO, ABONO, SALDO, S/, US$…) dicen, por la posición, el signo y la moneda de cada monto. Sin ellas: en una tarjeta,
 *    lo escrito en positivo es un consumo y lo negativo (o «CR», o «PAGO») un abono; en una cuenta, el saldo de la línea
 *    anterior decide el signo y, sin saldo, lo escrito y las palabras de abono. Las líneas de saldo y totales no entran.
 */
import type { Day } from "../../../../shared-core/src/logic/dates";
import type { FilaBanco, Periodo } from "./conciliadorMotor";
import { abrirCifrado, type Cifrado, type Descifrar } from "./pdfCifrado";

/** El tope del PDF: los de un banco pesan bastante menos. */
export const PDF_MAX_BYTES = 15 * 1024 * 1024;
/** Las páginas que se leen, como «Hasta %d páginas» de la app. */
export const PDF_MAX_PAGINAS = 60;
/** Los movimientos de una subida. */
export const MOVIMIENTOS_MAX = 1500;
/** El texto que se puede pegar. */
export const TEXTO_MAX = 400_000;

/** `cifrado`: pide contraseña. `clave_incorrecta`: la que se escribió no lo abre. `cifrado_raro`: un cifrado que no se sabe leer. */
export type MotivoPdf = "no_es_pdf" | "cifrado" | "clave_incorrecta" | "cifrado_raro" | "sin_texto";
export class PdfIlegible extends Error {
  constructor(readonly motivo: MotivoPdf) {
    super(motivo);
  }
}

/** Una celda de una línea: su texto y dónde empieza y acaba (en puntos de la página, o en caracteres si es texto pegado). */
export interface Celda {
  x: number;
  fin: number;
  texto: string;
}
export type Linea = Celda[];

// ─── Valores del PDF ───────────────────────────────────────────────────────────────────────────────────────────

interface Nombre {
  n: string;
}
interface Ref {
  r: number;
}
interface Cadena {
  s: string;
}
interface Op {
  op: string;
}
type Valor = number | boolean | null | Nombre | Ref | Cadena | Op | Valor[] | Dic;
type Dic = Map<string, Valor>;

const esNombre = (v: unknown): v is Nombre => !!v && typeof v === "object" && "n" in v;
const esRef = (v: unknown): v is Ref => !!v && typeof v === "object" && "r" in v;
const esCadena = (v: unknown): v is Cadena => !!v && typeof v === "object" && "s" in v;
const esOp = (v: unknown): v is Op => !!v && typeof v === "object" && "op" in v;
const esDic = (v: unknown): v is Dic => v instanceof Map;

const BLANCO = new Set([0x00, 0x09, 0x0a, 0x0c, 0x0d, 0x20]);
const DELIM = new Set([...`()<>[]{}/%`].map((c) => c.charCodeAt(0)));

/** Un lector de valores sobre un texto latin1 (un byte, un carácter). Sirve para los objetos y para el contenido. */
class Lector {
  i = 0;
  constructor(readonly s: string) {}

  private saltar() {
    const s = this.s;
    while (this.i < s.length) {
      const c = s.charCodeAt(this.i);
      if (BLANCO.has(c)) this.i++;
      else if (c === 0x25) {
        while (this.i < s.length && s[this.i] !== "\n" && s[this.i] !== "\r") this.i++;
      } else break;
    }
  }

  /** El siguiente valor, `undefined` al final. En el contenido, las palabras sueltas salen como `{op}`. */
  valor(): Valor | undefined {
    this.saltar();
    const s = this.s;
    if (this.i >= s.length) return undefined;
    const c = s[this.i]!;
    if (c === "/") {
      let j = this.i + 1;
      while (j < s.length && !BLANCO.has(s.charCodeAt(j)) && !DELIM.has(s.charCodeAt(j))) j++;
      const n = s.slice(this.i + 1, j).replace(/#([0-9a-fA-F]{2})/g, (_, h: string) => String.fromCharCode(parseInt(h, 16)));
      this.i = j;
      return { n };
    }
    if (c === "<" && s[this.i + 1] === "<") {
      this.i += 2;
      const d: Dic = new Map();
      for (;;) {
        this.saltar();
        if (this.i >= s.length) return d;
        if (s[this.i] === ">" && s[this.i + 1] === ">") {
          this.i += 2;
          return d;
        }
        const k = this.valor();
        if (!esNombre(k)) return d;
        const v = this.valor();
        if (v === undefined) return d;
        d.set(k.n, v);
      }
    }
    if (c === "<") {
      const j = s.indexOf(">", this.i);
      const hex = s.slice(this.i + 1, j < 0 ? s.length : j).replace(/[^0-9a-fA-F]/g, "");
      this.i = j < 0 ? s.length : j + 1;
      const par = hex.length % 2 ? `${hex}0` : hex;
      let out = "";
      for (let k = 0; k < par.length; k += 2) out += String.fromCharCode(parseInt(par.slice(k, k + 2), 16));
      return { s: out };
    }
    if (c === "(") return { s: this.cadena() };
    if (c === "[") {
      this.i++;
      const a: Valor[] = [];
      for (;;) {
        this.saltar();
        if (this.i >= s.length) return a;
        if (s[this.i] === "]") {
          this.i++;
          return a;
        }
        const v = this.valor();
        if (v === undefined) return a;
        a.push(v);
      }
    }
    if (c === "]" || c === ">" || c === ")" || c === "{" || c === "}") {
      this.i++;
      return { op: c };
    }
    let j = this.i;
    while (j < s.length && !BLANCO.has(s.charCodeAt(j)) && !DELIM.has(s.charCodeAt(j))) j++;
    if (j === this.i) j++;
    const palabra = s.slice(this.i, j);
    this.i = j;
    if (/^[+-]?(\d+\.?\d*|\.\d+)$/.test(palabra)) {
      const n = Number(palabra);
      // «12 0 R»: una referencia.
      if (/^\d+$/.test(palabra)) {
        const guardado = this.i;
        const m = /^\s+(\d+)\s+R(?=[\s/<>[\]()%]|$)/.exec(s.slice(this.i, this.i + 24));
        if (m) {
          this.i += m[0].length;
          return { r: n };
        }
        this.i = guardado;
      }
      return n;
    }
    if (palabra === "true") return true;
    if (palabra === "false") return false;
    if (palabra === "null") return null;
    return { op: palabra };
  }

  private cadena(): string {
    const s = this.s;
    this.i++;
    let nivel = 1;
    let out = "";
    while (this.i < s.length) {
      const c = s[this.i++]!;
      if (c === "\\") {
        const e = s[this.i++] ?? "";
        const esc: Record<string, string> = { n: "\n", r: "\r", t: "\t", b: "\b", f: "\f", "(": "(", ")": ")", "\\": "\\" };
        if (e in esc) out += esc[e];
        else if (/[0-7]/.test(e)) {
          let oct = e;
          while (oct.length < 3 && /[0-7]/.test(s[this.i] ?? "")) oct += s[this.i++];
          out += String.fromCharCode(parseInt(oct, 8) & 0xff);
        } else if (e === "\r") {
          if (s[this.i] === "\n") this.i++;
        } else if (e !== "\n") out += e;
      } else if (c === "(") {
        nivel++;
        out += c;
      } else if (c === ")") {
        if (--nivel === 0) break;
        out += c;
      } else out += c;
    }
    return out;
  }

  /** Tras `ID` de una imagen en línea: hasta su `EI`. */
  saltarImagen() {
    const m = /\sEI(?=[\s]|$)/g;
    m.lastIndex = this.i;
    const r = m.exec(this.s);
    this.i = r ? r.index + r[0].length : this.s.length;
  }
}

// ─── Los objetos y los flujos ──────────────────────────────────────────────────────────────────────────────────

const latin1 = (b: Uint8Array): string => {
  let out = "";
  for (let i = 0; i < b.length; i += 0x8000) out += String.fromCharCode(...b.subarray(i, i + 0x8000));
  return out;
};

/** Descomprime lo que se pueda: un flujo con basura al final da igual lo leído hasta ahí. */
async function inflar(datos: Uint8Array, formato: "deflate" | "deflate-raw"): Promise<Uint8Array | null> {
  const partes: Uint8Array[] = [];
  try {
    const lector = new Blob([datos as BlobPart]).stream().pipeThrough(new DecompressionStream(formato)).getReader();
    for (;;) {
      const { done, value } = await lector.read();
      if (done) break;
      partes.push(value);
    }
  } catch {
    if (partes.length === 0) return null;
  }
  const out = new Uint8Array(partes.reduce((a, p) => a + p.length, 0));
  let o = 0;
  for (const p of partes) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

interface Objeto {
  valor: Valor;
  /** El flujo, ya descomprimido; `null` si su filtro no se sabe leer. */
  flujo?: Uint8Array | null;
  /** Los bytes de una imagen, sin contraseña pero con sus filtros (`JPEG`…). */
  imagen?: Uint8Array;
}

class Documento {
  readonly objetos = new Map<number, Objeto>();
  cifrado = false;

  get(v: Valor | undefined, profundidad = 0): Valor | undefined {
    if (esRef(v) && profundidad < 20) return this.get(this.objetos.get(v.r)?.valor, profundidad + 1);
    return v;
  }
  dic(v: Valor | undefined): Dic | undefined {
    const x = this.get(v);
    return esDic(x) ? x : undefined;
  }
  num(v: Valor | undefined): number | undefined {
    const x = this.get(v);
    return typeof x === "number" ? x : undefined;
  }
  nombre(v: Valor | undefined): string | undefined {
    const x = this.get(v);
    return esNombre(x) ? x.n : undefined;
  }
  lista(v: Valor | undefined): Valor[] {
    const x = this.get(v);
    return Array.isArray(x) ? x : x === undefined ? [] : [x];
  }
  flujo(v: Valor | undefined): Uint8Array | null {
    return esRef(v) ? (this.objetos.get(v.r)?.flujo ?? null) : null;
  }
  /** Los flujos de `Contents`: una referencia a un flujo, una lista de ellas o una referencia a esa lista. */
  flujos(v: Valor | undefined): Valor[] {
    if (Array.isArray(v)) return v;
    if (esRef(v)) {
      const x = this.objetos.get(v.r);
      return Array.isArray(x?.valor) && !x.flujo ? x.valor : [v];
    }
    return [];
  }
}

/** `ASCII85Decode`: cinco letras por cada cuatro bytes. */
function deAscii85(datos: Uint8Array): Uint8Array {
  const out: number[] = [];
  let grupo: number[] = [];
  const soltar = (n: number) => {
    const v = [...grupo, 84, 84, 84, 84].slice(0, 5).reduce((a, x) => a * 85 + x, 0);
    for (let k = 0; k < n; k++) out.push(Math.floor(v / 256 ** (3 - k)) & 255);
    grupo = [];
  };
  for (const c of datos) {
    if (c === 0x7e) break;
    if (c === 0x7a && grupo.length === 0) out.push(0, 0, 0, 0);
    else if (c >= 0x21 && c <= 0x75) {
      grupo.push(c - 0x21);
      if (grupo.length === 5) soltar(4);
    }
  }
  if (grupo.length > 1) soltar(grupo.length - 1);
  return Uint8Array.from(out);
}

async function decodificar(d: Dic, crudo: Uint8Array, doc: Documento): Promise<Uint8Array | null> {
  const filtros = doc.lista(d.get("Filter")).map((f) => doc.nombre(f));
  let datos: Uint8Array | null = crudo;
  for (const f of filtros) {
    if (!datos) return null;
    if (f === "Crypt") continue;
    if (f === "ASCII85Decode" || f === "A85") datos = deAscii85(datos);
    else if (f === "FlateDecode" || f === "Fl") datos = (await inflar(datos, "deflate")) ?? (await inflar(datos.subarray(2), "deflate-raw"));
    else return null;
  }
  return datos;
}

const aBytes = (s: string): Uint8Array => Uint8Array.from(s, (c) => c.charCodeAt(0) & 255);

/** El último `/Encrypt` y el `/ID` del final del fichero o de una tabla `XRef`. */
function cifradoDe(s: string, doc: Documento): Cifrado | null {
  const tras = (clave: string): Valor | undefined => {
    const i = s.lastIndexOf(clave);
    if (i < 0) return undefined;
    const l = new Lector(s);
    l.i = i + clave.length;
    return l.valor();
  };
  const marcas = [...s.matchAll(/\/Encrypt(?=\s*(?:\d+\s+\d+\s+R|<<))/g)];
  const ultima = marcas.at(-1);
  if (!ultima) return null;
  const l = new Lector(s);
  l.i = ultima.index + "/Encrypt".length;
  const e = doc.dic(l.valor());
  if (!e) throw new PdfIlegible("cifrado_raro");
  const bytes = (v: Valor | undefined) => {
    const x = doc.get(v);
    return esCadena(x) ? aBytes(x.s) : new Uint8Array(0);
  };
  const version = doc.num(e.get("V")) ?? 0;
  const revision = doc.num(e.get("R")) ?? 0;
  if (doc.nombre(e.get("Filter")) !== "Standard" || ![1, 2, 4, 5].includes(version) || revision < 2 || revision > 6) throw new PdfIlegible("cifrado_raro");
  let metodo: Cifrado["metodo"] = "rc4";
  if (version >= 4) {
    const cual = doc.nombre(e.get("StmF")) ?? "Identity";
    const cfm = cual === "Identity" ? "None" : doc.nombre(doc.dic(doc.dic(e.get("CF"))?.get(cual))?.get("CFM"));
    const m = { None: "ninguno", V2: "rc4", AESV2: "aes", AESV3: "aes256" }[cfm ?? "None"] as Cifrado["metodo"] | undefined;
    if (!m) throw new PdfIlegible("cifrado_raro");
    metodo = m;
  }
  const largo = version === 1 ? 40 : version === 4 ? 128 : version === 5 ? 256 : (doc.num(e.get("Length")) ?? 40);
  const id = doc.get(tras("/ID"));
  return {
    version, revision, metodo,
    largoClave: Math.max(5, Math.min(32, largo / 8)),
    o: bytes(e.get("O")), u: bytes(e.get("U")), oe: bytes(e.get("OE")), ue: bytes(e.get("UE")),
    permisos: doc.num(e.get("P")) ?? 0,
    cifraMetadatos: doc.get(e.get("EncryptMetadata")) !== false,
    id: Array.isArray(id) ? bytes(id[0]) : new Uint8Array(0),
  };
}

/** Un flujo que se guarda sin cifrar aunque el documento lo esté: la tabla `XRef` y los que dicen `Crypt` sin más. */
const sinCifrar = (doc: Documento, d: Dic) => doc.nombre(d.get("Type")) === "XRef" || doc.lista(d.get("Filter")).some((f) => doc.nombre(f) === "Crypt" && !doc.dic(doc.lista(d.get("DecodeParms"))[0])?.has("Name"));

async function abrir(bytes: Uint8Array, clave?: string): Promise<Documento> {
  const s = latin1(bytes);
  if (!s.slice(0, 1024).includes("%PDF-")) throw new PdfIlegible("no_es_pdf");
  const doc = new Documento();
  const crudos: { n: number; g: number; dic: Dic; datos: Uint8Array; desde: number }[] = [];
  const inicio = /(\d+)\s+(\d+)\s+obj\b/g;
  let m: RegExpExecArray | null;
  while ((m = inicio.exec(s))) {
    const n = Number(m[1]);
    const lector = new Lector(s);
    lector.i = m.index + m[0].length;
    const valor = lector.valor();
    if (valor === undefined) continue;
    let fin = lector.i;
    const tras = /^\s*stream\r?\n/.exec(s.slice(lector.i, lector.i + 16));
    if (tras && esDic(valor)) {
      const desde = lector.i + tras[0].length;
      // El largo, si es un número directo; si no, hasta `endstream`.
      const largo = valor.get("Length");
      let hasta = typeof largo === "number" && desde + largo <= s.length && /^\s*endstream/.test(s.slice(desde + largo, desde + largo + 12)) ? desde + largo : -1;
      if (hasta < 0) {
        hasta = s.indexOf("endstream", desde);
        if (hasta < 0) hasta = s.length;
        while (hasta > desde && (s[hasta - 1] === "\n" || s[hasta - 1] === "\r")) hasta--;
      }
      crudos.push({ n, g: Number(m[2]), dic: valor, datos: bytes.subarray(desde, hasta), desde });
      fin = hasta;
    }
    doc.objetos.set(n, { valor });
    inicio.lastIndex = Math.max(fin, inicio.lastIndex);
  }
  // El largo escrito en otro objeto: sin él, unos bytes que acaban en salto de línea se quedarían cortos.
  for (const c of crudos) {
    const largo = esRef(c.dic.get("Length")) ? doc.num(c.dic.get("Length")) : undefined;
    if (largo !== undefined && /^\s*endstream/.test(s.slice(c.desde + largo, c.desde + largo + 12))) c.datos = bytes.subarray(c.desde, c.desde + largo);
  }
  const cifrado = cifradoDe(s, doc);
  let descifrar: Descifrar | null = null;
  if (cifrado) {
    doc.cifrado = true;
    // Muchos bancos solo restringen imprimir o copiar: se abre sin contraseña, y no se pide.
    descifrar = (await abrirCifrado(cifrado, "")) ?? (clave ? await abrirCifrado(cifrado, clave) : null);
    if (!descifrar) throw new PdfIlegible(clave ? "clave_incorrecta" : "cifrado");
  }
  for (const c of crudos) {
    const datos = descifrar && !sinCifrar(doc, c.dic) ? await descifrar(c.n, c.g, c.datos) : c.datos;
    const o = doc.objetos.get(c.n)!;
    o.flujo = await decodificar(c.dic, datos, doc);
    if (doc.nombre(c.dic.get("Subtype")) === "Image") o.imagen = datos;
  }
  // Las cajas de objetos (PDF 1.5): sus objetos, si nadie los definió suelto.
  for (const c of crudos) {
    if (doc.nombre(c.dic.get("Type")) !== "ObjStm") continue;
    const datos = doc.objetos.get(c.n)!.flujo;
    const cuantos = doc.num(c.dic.get("N"));
    const primero = doc.num(c.dic.get("First"));
    if (!datos || cuantos === undefined || primero === undefined) continue;
    const texto = latin1(datos);
    const cab = new Lector(texto.slice(0, primero));
    const pares: [number, number][] = [];
    for (let k = 0; k < cuantos; k++) {
      const a = cab.valor();
      const b = cab.valor();
      if (typeof a !== "number" || typeof b !== "number") break;
      pares.push([a, b]);
    }
    for (const [num, off] of pares) {
      if (doc.objetos.has(num)) continue;
      const l = new Lector(texto);
      l.i = primero + off;
      const v = l.valor();
      if (v !== undefined) doc.objetos.set(num, { valor: v });
    }
  }
  return doc;
}

// ─── Las fuentes ───────────────────────────────────────────────────────────────────────────────────────────────

interface Fuente {
  bytes: 1 | 2;
  unicode: Map<number, string> | null;
  diferencias: Map<number, string>;
  ancho: (codigo: number) => number;
}

/** WinAnsi de 0x80 a 0x9F; el resto es latin1. */
const WIN_ANSI: Record<number, string> = {
  0x80: "€", 0x82: "‚", 0x83: "ƒ", 0x84: "„", 0x85: "…", 0x86: "†", 0x87: "‡", 0x88: "ˆ", 0x89: "‰", 0x8a: "Š", 0x8b: "‹", 0x8c: "Œ",
  0x8e: "Ž", 0x91: "‘", 0x92: "’", 0x93: "“", 0x94: "”", 0x95: "•", 0x96: "–", 0x97: "—", 0x98: "˜", 0x99: "™", 0x9a: "š", 0x9b: "›",
  0x9c: "œ", 0x9e: "ž", 0x9f: "Ÿ",
};
const GLIFOS: Record<string, string> = {
  space: " ", period: ".", comma: ",", hyphen: "-", minus: "-", slash: "/", colon: ":", semicolon: ";", parenleft: "(", parenright: ")",
  asterisk: "*", dollar: "$", percent: "%", ampersand: "&", numbersign: "#", at: "@", plus: "+", equal: "=", underscore: "_",
  quotesingle: "'", quotedbl: '"', zero: "0", one: "1", two: "2", three: "3", four: "4", five: "5", six: "6", seven: "7", eight: "8",
  nine: "9", Euro: "€", aacute: "á", eacute: "é", iacute: "í", oacute: "ó", uacute: "ú", ntilde: "ñ", Aacute: "Á", Eacute: "É",
  Iacute: "Í", Oacute: "Ó", Uacute: "Ú", Ntilde: "Ñ", udieresis: "ü", Udieresis: "Ü", degree: "°", ordmasculine: "º",
};
const glifo = (n: string): string | null => {
  if (n.length === 1) return n;
  if (n in GLIFOS) return GLIFOS[n]!;
  const u = /^uni([0-9A-F]{4})$/.exec(n);
  return u ? String.fromCharCode(parseInt(u[1]!, 16)) : null;
};

const utf16 = (s: string): string => {
  let out = "";
  for (let i = 0; i + 1 < s.length; i += 2) out += String.fromCharCode((s.charCodeAt(i) << 8) | s.charCodeAt(i + 1));
  return out;
};
const entero = (s: string) => [...s].reduce((a, c) => a * 256 + c.charCodeAt(0), 0);

/** Un `ToUnicode`: los códigos (y cuántos bytes tienen) y su texto. */
function leerCMap(texto: string): { bytes: 1 | 2; mapa: Map<number, string> } {
  const mapa = new Map<number, string>();
  const espacio = /begincodespacerange\s*<([0-9a-fA-F]+)>/.exec(texto);
  const bytes: 1 | 2 = espacio && espacio[1]!.length <= 2 ? 1 : 2;
  const l = new Lector(texto);
  for (;;) {
    const v = l.valor();
    if (v === undefined) break;
    if (!esOp(v)) continue;
    if (v.op === "beginbfchar") {
      for (;;) {
        const a = l.valor();
        if (a === undefined || esOp(a)) break;
        const b = l.valor();
        if (esCadena(a) && esCadena(b)) mapa.set(entero(a.s), utf16(b.s));
      }
    } else if (v.op === "beginbfrange") {
      for (;;) {
        const a = l.valor();
        if (a === undefined || esOp(a)) break;
        const b = l.valor();
        const c = l.valor();
        if (!esCadena(a) || !esCadena(b)) continue;
        const desde = entero(a.s);
        const hasta = Math.min(entero(b.s), desde + 65_535);
        if (Array.isArray(c)) c.forEach((x, k) => esCadena(x) && mapa.set(desde + k, utf16(x.s)));
        else if (esCadena(c)) {
          const base = utf16(c.s);
          for (let k = 0; desde + k <= hasta; k++) mapa.set(desde + k, base.slice(0, -1) + String.fromCharCode(base.charCodeAt(base.length - 1) + k));
        }
      }
    }
  }
  return { bytes, mapa };
}

function fuente(doc: Documento, v: Valor | undefined): Fuente {
  const d = doc.dic(v) ?? new Map();
  const tipo = doc.nombre(d.get("Subtype"));
  const cmap = doc.flujo(d.get("ToUnicode"));
  const leido = cmap ? leerCMap(latin1(cmap)) : null;
  const diferencias = new Map<number, string>();
  const enc = doc.dic(d.get("Encoding"));
  let codigo = 0;
  for (const x of doc.lista(enc?.get("Differences"))) {
    if (typeof x === "number") codigo = x;
    else if (esNombre(x)) {
      const g = glifo(x.n);
      if (g) diferencias.set(codigo, g);
      codigo++;
    }
  }
  if (tipo === "Type0") {
    const hija = doc.dic(doc.lista(d.get("DescendantFonts"))[0]);
    const dw = doc.num(hija?.get("DW")) ?? 1000;
    const anchos = new Map<number, number>();
    const w = doc.lista(hija?.get("W")).map((x) => doc.get(x));
    for (let i = 0; i < w.length; ) {
      const a = w[i];
      const b = w[i + 1];
      if (typeof a === "number" && Array.isArray(b)) {
        b.forEach((x, k) => typeof x === "number" && anchos.set(a + k, x));
        i += 2;
      } else if (typeof a === "number" && typeof b === "number" && typeof w[i + 2] === "number") {
        for (let k = a; k <= b && k - a < 65_536; k++) anchos.set(k, w[i + 2] as number);
        i += 3;
      } else i++;
    }
    return { bytes: leido?.bytes ?? 2, unicode: leido?.mapa ?? null, diferencias, ancho: (c) => anchos.get(c) ?? dw };
  }
  const primero = doc.num(d.get("FirstChar")) ?? 0;
  const anchos = doc.lista(d.get("Widths")).map((x) => doc.num(x) ?? 0);
  const media = anchos.filter((x) => x > 0).reduce((a, x, _, xs) => a + x / xs.length, 0) || 500;
  return { bytes: 1, unicode: leido?.mapa ?? null, diferencias, ancho: (c) => anchos[c - primero] || media };
}

const texto1 = (f: Fuente, c: number): string => f.unicode?.get(c) ?? f.diferencias.get(c) ?? (f.bytes === 2 ? "" : (WIN_ANSI[c] ?? String.fromCharCode(c)));

// ─── El contenido de una página ────────────────────────────────────────────────────────────────────────────────

type Matriz = [number, number, number, number, number, number];
const ID: Matriz = [1, 0, 0, 1, 0, 0];
const por = (a: Matriz, b: Matriz): Matriz => [
  a[0] * b[0] + a[1] * b[2],
  a[0] * b[1] + a[1] * b[3],
  a[2] * b[0] + a[3] * b[2],
  a[2] * b[1] + a[3] * b[3],
  a[4] * b[0] + a[5] * b[2] + b[4],
  a[4] * b[1] + a[5] * b[3] + b[5],
];

interface Trozo {
  x: number;
  fin: number;
  y: number;
  tam: number;
  texto: string;
}

function recorrer(doc: Documento, datos: Uint8Array, recursos: Dic | undefined, ctm0: Matriz, trozos: Trozo[], profundidad: number, alPintar?: (xo: Valor, m: Matriz) => void) {
  const fuentes = new Map<string, Fuente>();
  const fuenteDe = (n: string): Fuente => {
    let f = fuentes.get(n);
    if (!f) {
      f = fuente(doc, doc.dic(recursos?.get("Font"))?.get(n));
      fuentes.set(n, f);
    }
    return f;
  };
  const l = new Lector(latin1(datos));
  const pila: Matriz[] = [];
  let ctm = ctm0;
  let tm: Matriz = ID;
  let tlm: Matriz = ID;
  let f: Fuente | null = null;
  let tam = 10;
  let tc = 0;
  let tw = 0;
  let th = 1;
  let tl = 0;
  let ops: Valor[] = [];
  const n = (k: number) => (typeof ops[k] === "number" ? (ops[k] as number) : 0);
  const mover = (tx: number, ty: number) => {
    tlm = por([1, 0, 0, 1, tx, ty], tlm);
    tm = tlm;
  };
  const mostrar = (s: string) => {
    if (!f) return;
    const m = por(tm, ctm);
    const escala = Math.hypot(m[2], m[3]) || 1;
    let texto = "";
    const paso = f.bytes;
    for (let i = 0; i + paso - 1 < s.length; i += paso) {
      const c = paso === 2 ? (s.charCodeAt(i) << 8) | s.charCodeAt(i + 1) : s.charCodeAt(i);
      texto += texto1(f, c);
      const avance = ((f.ancho(c) / 1000) * tam + tc + (paso === 1 && c === 32 ? tw : 0)) * th;
      tm = por([1, 0, 0, 1, avance, 0], tm);
    }
    const fin = por(tm, ctm);
    if (texto.trim()) trozos.push({ x: m[4], fin: fin[4], y: m[5], tam: Math.abs(tam * escala) || 1, texto });
  };
  for (;;) {
    const v = l.valor();
    if (v === undefined) break;
    if (!esOp(v)) {
      ops.push(v);
      continue;
    }
    switch (v.op) {
      case "q":
        pila.push(ctm);
        break;
      case "Q":
        ctm = pila.pop() ?? ctm0;
        break;
      case "cm":
        ctm = por([n(0), n(1), n(2), n(3), n(4), n(5)], ctm);
        break;
      case "BT":
        tm = tlm = ID;
        break;
      case "Tf": {
        const nombre = ops[0];
        f = esNombre(nombre) ? fuenteDe(nombre.n) : f;
        tam = n(1);
        break;
      }
      case "Tc":
        tc = n(0);
        break;
      case "Tw":
        tw = n(0);
        break;
      case "Tz":
        th = n(0) / 100;
        break;
      case "TL":
        tl = n(0);
        break;
      case "Td":
        mover(n(0), n(1));
        break;
      case "TD":
        tl = -n(1);
        mover(n(0), n(1));
        break;
      case "Tm":
        tlm = tm = [n(0), n(1), n(2), n(3), n(4), n(5)];
        break;
      case "T*":
        mover(0, -tl);
        break;
      case "Tj":
        if (esCadena(ops[0])) mostrar(ops[0].s);
        break;
      case "'":
        mover(0, -tl);
        if (esCadena(ops[0])) mostrar(ops[0].s);
        break;
      case '"':
        tw = n(0);
        tc = n(1);
        mover(0, -tl);
        if (esCadena(ops[2])) mostrar(ops[2].s);
        break;
      case "TJ":
        for (const x of Array.isArray(ops[0]) ? ops[0] : []) {
          if (esCadena(x)) mostrar(x.s);
          else if (typeof x === "number") tm = por([1, 0, 0, 1, (-x / 1000) * tam * th, 0], tm);
        }
        break;
      case "ID":
        l.saltarImagen();
        break;
      case "Do": {
        const nombre = ops[0];
        const xo = esNombre(nombre) ? doc.dic(recursos?.get("XObject"))?.get(nombre.n) : undefined;
        const d = doc.dic(xo);
        const datosXo = doc.flujo(xo);
        if (d && xo && doc.nombre(d.get("Subtype")) === "Image") alPintar?.(doc.dic(recursos?.get("XObject"))!.get((nombre as Nombre).n)!, ctm);
        if (d && datosXo && doc.nombre(d.get("Subtype")) === "Form" && profundidad < 4) {
          const mat = doc.lista(d.get("Matrix")).map((x) => doc.num(x) ?? 0);
          const matriz: Matriz = mat.length === 6 ? (mat as Matriz) : ID;
          recorrer(doc, datosXo, doc.dic(d.get("Resources")) ?? recursos, por(matriz, ctm), trozos, profundidad + 1, alPintar);
        }
        break;
      }
    }
    ops = [];
  }
}

/** Los trozos de una página en líneas (de arriba abajo) y celdas (de izquierda a derecha). */
export function aLineas(trozos: readonly Trozo[]): Linea[] {
  const orden = [...trozos].sort((a, b) => b.y - a.y || a.x - b.x);
  const grupos: Trozo[][] = [];
  for (const t of orden) {
    const g = grupos[grupos.length - 1];
    const ref = g?.[0];
    if (g && ref && Math.abs(ref.y - t.y) <= Math.max(2, 0.45 * Math.min(ref.tam, t.tam))) g.push(t);
    else grupos.push([t]);
  }
  return grupos.map((g) => {
    const celdas: (Celda & { tam: number })[] = [];
    for (const t of g.sort((a, b) => a.x - b.x)) {
      const c = celdas[celdas.length - 1];
      const hueco = c ? t.x - c.fin : Infinity;
      if (c && hueco < 1.2 * Math.max(c.tam, t.tam)) {
        c.texto += hueco > 0.15 * t.tam && !c.texto.endsWith(" ") && !t.texto.startsWith(" ") ? ` ${t.texto}` : t.texto;
        c.fin = Math.max(c.fin, t.fin);
      } else celdas.push({ x: t.x, fin: Math.max(t.fin, t.x), texto: t.texto, tam: t.tam });
    }
    return celdas.map(({ x, fin, texto }) => ({ x, fin, texto: texto.replace(/\s+/g, " ").trim() })).filter((c) => c.texto);
  });
}

interface PaginaPdf {
  d: Dic;
  recursos: Dic | undefined;
  /** El tamaño del papel, `[x, y, x, y]`, y cuánto se gira al enseñarla. */
  caja: Valor | undefined;
  giro: Valor | undefined;
}

async function abrirPaginas(bytes: Uint8Array, maxPaginas: number, clave?: string): Promise<{ doc: Documento; paginas: PaginaPdf[] }> {
  const doc = await abrir(bytes, clave);
  const paginas: PaginaPdf[] = [];
  const raiz = /\/Root\s+(\d+)\s+\d+\s+R/g;
  let ultima: number | null = null;
  const s = latin1(bytes.subarray(Math.max(0, bytes.length - 4096)));
  for (let m = raiz.exec(s); m; m = raiz.exec(s)) ultima = Number(m[1]);
  let catalogo = ultima !== null ? doc.dic({ r: ultima }) : undefined;
  if (!catalogo || doc.nombre(catalogo.get("Type")) !== "Catalog") {
    catalogo = [...doc.objetos.values()].map((o) => o.valor).find((v): v is Dic => esDic(v) && doc.nombre(v.get("Type")) === "Catalog");
  }
  const vistos = new Set<Dic>();
  const andar = (v: Valor | undefined, de: Omit<PaginaPdf, "d">) => {
    const d = doc.dic(v);
    if (!d || vistos.has(d) || paginas.length >= maxPaginas) return;
    vistos.add(d);
    const propios = { recursos: doc.dic(d.get("Resources")) ?? de.recursos, caja: d.get("MediaBox") ?? de.caja, giro: d.get("Rotate") ?? de.giro };
    if (doc.nombre(d.get("Type")) === "Pages" || d.has("Kids")) for (const k of doc.lista(d.get("Kids"))) andar(k, propios);
    else paginas.push({ d, ...propios });
  };
  andar(catalogo?.get("Pages"), { recursos: undefined, caja: undefined, giro: undefined });
  if (paginas.length === 0) {
    for (const o of doc.objetos.values()) {
      if (esDic(o.valor) && doc.nombre(o.valor.get("Type")) === "Page" && paginas.length < maxPaginas) paginas.push({ d: o.valor, recursos: doc.dic(o.valor.get("Resources")), caja: o.valor.get("MediaBox"), giro: o.valor.get("Rotate") });
    }
  }
  return { doc, paginas };
}

/**
 * Las líneas de cada página de un PDF, con la contraseña si la tiene. Lanza `PdfIlegible` si no es un PDF, falta la contraseña, no es
 * la suya o no trae texto.
 */
export async function leerPdf(bytes: Uint8Array, maxPaginas = PDF_MAX_PAGINAS, clave?: string): Promise<Linea[][]> {
  return (await leerPdfConHuecos(bytes, maxPaginas, clave)).paginas;
}

/** Como `leerPdf`, y qué páginas (desde 1) no se pudieron leer: su contenido no se abre, o son un escaneo entre páginas con texto. */
export async function leerPdfConHuecos(bytes: Uint8Array, maxPaginas = PDF_MAX_PAGINAS, clave?: string): Promise<{ paginas: Linea[][]; sinLeer: number[] }> {
  const { doc, paginas } = await abrirPaginas(bytes, maxPaginas, clave);
  const out: Linea[][] = [];
  const sinLeer: number[] = [];
  for (const [i, p] of paginas.entries()) {
    const trozos: Trozo[] = [];
    let hueco = false;
    let pintado = 0;
    for (const c of doc.flujos(p.d.get("Contents"))) {
      const datos = doc.flujo(c);
      if (datos) recorrer(doc, datos, p.recursos, ID, trozos, 0, (_, matriz) => (pintado += area(matriz)));
      else hueco = true;
    }
    const lineas = aLineas(trozos);
    if (hueco || (casiSinTexto(lineas) && pintado >= areaDeCaja(cajaDe(doc, p)) * ESCANEO)) sinLeer.push(i + 1);
    out.push(lineas);
  }
  if (!out.some((p) => p.length > 0)) throw new PdfIlegible("sin_texto");
  return { paginas: out, sinLeer };
}

/** Lo que ocupa en la página una imagen puesta con esta matriz. */
const area = ([a, b, c, d]: Matriz) => Math.abs(a * d - b * c);
const areaDeCaja = (c: PaginaEscaneada["caja"]) => Math.abs((c[2] - c[0]) * (c[3] - c[1]));
/** Con esta parte de la página cubierta de imágenes, es un escaneo y no un logo. */
const ESCANEO = 0.6;
/** Unas letras sueltas sobre un escaneo («Página 2 de 3», un sello): ni un monto, ni párrafos. */
const casiSinTexto = (l: readonly Linea[]) => l.length < 8 && !l.some((celdas) => celdas.some((c) => /\d[.,]\d{2}(?!\d)/.test(c.texto)));
/** Menos que esto sin abrir en una página es un adorno; más puede llevar movimientos. */
const ADORNO = 0.05;

function cajaDe(doc: Documento, p: PaginaPdf): PaginaEscaneada["caja"] {
  const caja = doc.lista(p.caja).map((x) => doc.num(x) ?? 0);
  return caja.length === 4 && caja[2] !== caja[0] && caja[3] !== caja[1] ? (caja as [number, number, number, number]) : [0, 0, 612, 792];
}

/** Si las imágenes de la página, se abran o no, la cubren casi entera. */
export const esEscaneo = (p: Pick<PaginaEscaneada, "caja" | "imagenes" | "sinAbrir">): boolean =>
  [...p.imagenes.map((x) => x.matriz), ...p.sinAbrir].reduce((a, m) => a + area(m), 0) >= areaDeCaja(p.caja) * ESCANEO;

/** Si a la página le faltaría un trozo sin estas imágenes. */
export const hacenFalta = (p: Pick<PaginaEscaneada, "caja">, matrices: readonly Matriz[]): boolean => matrices.reduce((a, m) => a + area(m), 0) >= areaDeCaja(p.caja) * ADORNO;

// ─── Un PDF escaneado: las imágenes de cada página ────────────────────────────────────────────────────────────

/** Una imagen de una página: su JPEG tal cual, o sus puntos ya en RGBA. */
export interface ImagenPdf {
  /** Dónde va en la página: la matriz que lleva el cuadro de 1 × 1 a su sitio, con la `y` hacia arriba. */
  matriz: Matriz;
  jpeg?: Uint8Array;
  puntos?: { ancho: number; alto: number; rgba: Uint8ClampedArray<ArrayBuffer> };
}
export interface PaginaEscaneada {
  numero: number;
  caja: [number, number, number, number];
  giro: 0 | 90 | 180 | 270;
  /** Vacía si ninguna imagen se puede enseñar en el navegador (fax, JPEG 2000…). */
  imagenes: ImagenPdf[];
  /** Dónde iban las que no se pueden enseñar. */
  sinAbrir: Matriz[];
}

/** Las páginas de un PDF escaneado, como imágenes. `total`: las que tiene, aunque aquí salgan como mucho `max`; con `solo`, únicamente esas. */
export async function paginasEscaneadas(bytes: Uint8Array, max: number, clave?: string, solo?: readonly number[]): Promise<{ total: number; paginas: PaginaEscaneada[] }> {
  const { doc, paginas } = await abrirPaginas(bytes, PDF_MAX_PAGINAS, clave);
  const out: PaginaEscaneada[] = [];
  for (const [i, p] of paginas.slice(0, max).entries()) {
    if (solo && !solo.includes(i + 1)) continue;
    const pintadas: { xo: Valor; matriz: Matriz }[] = [];
    for (const c of doc.flujos(p.d.get("Contents"))) {
      const datos = doc.flujo(c);
      if (datos) recorrer(doc, datos, p.recursos, ID, [], 0, (xo, matriz) => pintadas.push({ xo, matriz }));
    }
    const imagenes: ImagenPdf[] = [];
    const sinAbrir: Matriz[] = [];
    for (const { xo, matriz } of pintadas) {
      const im = await imagenDe(doc, xo);
      if (im) imagenes.push({ matriz, ...im });
      else sinAbrir.push(matriz);
    }
    const giro = (((doc.num(p.giro) ?? 0) % 360) + 360) % 360;
    out.push({ numero: i + 1, caja: cajaDe(doc, p), giro: ([0, 90, 180, 270].includes(giro) ? giro : 0) as PaginaEscaneada["giro"], imagenes, sinAbrir });
  }
  return { total: paginas.length, paginas: out };
}

/** Los puntos de una imagen más grande que esto no se abren: son 40 megapíxeles. */
const PUNTOS_MAX = 40_000_000;

/** Una imagen del PDF: su JPEG, o sus puntos si va comprimida sin pérdida. `null` si su formato no se sabe leer. */
async function imagenDe(doc: Documento, xo: Valor): Promise<Omit<ImagenPdf, "matriz"> | null> {
  const o = esRef(xo) ? doc.objetos.get(xo.r) : undefined;
  const d = o && esDic(o.valor) ? o.valor : undefined;
  if (!d || !o?.imagen) return null;
  let datos: Uint8Array | null = o.imagen;
  const filtros = doc.lista(d.get("Filter")).map((f) => doc.nombre(f));
  const parametros = doc.lista(d.get("DecodeParms"));
  for (const [i, f] of filtros.entries()) {
    if (!datos) return null;
    if (f === "DCTDecode" || f === "DCT") return i === filtros.length - 1 ? { jpeg: datos } : null;
    if (f === "Crypt") continue;
    if (f === "ASCII85Decode" || f === "A85") {
      datos = deAscii85(datos);
      continue;
    }
    if (f !== "FlateDecode" && f !== "Fl") return null;
    datos = await inflar(datos, "deflate");
    if (datos) datos = sinPredictor(datos, doc, doc.dic(parametros[i]));
  }
  const ancho = doc.num(d.get("Width")) ?? 0;
  const alto = doc.num(d.get("Height")) ?? 0;
  if (!datos || ancho < 1 || alto < 1 || ancho * alto > PUNTOS_MAX) return null;
  const mascara = doc.get(d.get("ImageMask")) === true;
  const bits = mascara ? 1 : (doc.num(d.get("BitsPerComponent")) ?? 8);
  const color: { canales: 1 | 3; paleta?: Uint8Array } | null = mascara ? { canales: 1 } : colorDe(doc, d.get("ColorSpace"));
  if (!color || ![1, 2, 4, 8].includes(bits)) return null;
  const { canales, paleta } = color;
  const paso = Math.ceil((ancho * canales * bits) / 8);
  if (datos.length < paso * alto) return null;
  // `Decode [1 0]`: el blanco y el negro, al revés.
  const decode = doc.lista(d.get("Decode")).map((x) => doc.num(x) ?? 0);
  const alReves = !paleta && decode.length >= 2 && decode[0]! > decode[1]!;
  const maximo = (1 << bits) - 1;
  const rgba = new Uint8ClampedArray(ancho * alto * 4);
  const muestra = (y: number, k: number) => {
    const b = k * bits;
    return (datos![y * paso + (b >> 3)]! >> (8 - bits - (b & 7))) & maximo;
  };
  for (let y = 0, q = 0; y < alto; y++) {
    for (let x = 0; x < ancho; x++, q += 4) {
      if (paleta) for (let c = 0; c < 3; c++) rgba[q + c] = paleta[muestra(y, x) * 3 + c] ?? 255;
      else {
        for (let c = 0; c < 3; c++) {
          const v = (muestra(y, x * canales + (canales === 1 ? 0 : c)) * 255) / maximo;
          rgba[q + c] = alReves ? 255 - v : v;
        }
      }
      rgba[q + 3] = 255;
    }
  }
  return { puntos: { ancho, alto, rgba } };
}

/** Los canales de un color (1 gris, 3 RGB) y su paleta en RGB, si la lleva. `null`: un color que no se sabe pasar (CMYK, Lab…). */
function colorDe(doc: Documento, v: Valor | undefined): { canales: 1 | 3; paleta?: Uint8Array } | null {
  const x = doc.get(v);
  const nombre = esNombre(x) ? x.n : Array.isArray(x) ? doc.nombre(x[0]) : undefined;
  if (nombre === "DeviceGray" || nombre === "CalGray" || nombre === "G") return { canales: 1 };
  if (nombre === "DeviceRGB" || nombre === "CalRGB" || nombre === "RGB") return { canales: 3 };
  if (!Array.isArray(x)) return null;
  if (nombre === "ICCBased") {
    const n = doc.num(doc.dic(x[1])?.get("N"));
    return n === 1 || n === 3 ? { canales: n } : null;
  }
  if (nombre === "Indexed" || nombre === "I") {
    const base = colorDe(doc, x[1]);
    const tabla = doc.get(x[3]);
    // Los textos sueltos de un PDF con contraseña no se descifran: ahí solo vale la paleta que va en un flujo.
    const bytes = doc.flujo(x[3]) ?? (esCadena(tabla) && !doc.cifrado ? aBytes(tabla.s) : null);
    if (!base || base.paleta || !bytes) return null;
    return { canales: 1, paleta: base.canales === 3 ? bytes : Uint8Array.from({ length: bytes.length * 3 }, (_, i) => bytes[Math.floor(i / 3)]!) };
  }
  return null;
}

/** Quita el predictor de una imagen comprimida (PNG, de 10 en adelante). El de TIFF no se sabe leer. */
function sinPredictor(datos: Uint8Array, doc: Documento, p: Dic | undefined): Uint8Array | null {
  const predictor = doc.num(p?.get("Predictor")) ?? 1;
  if (predictor < 2) return datos;
  if (predictor < 10) return null;
  const bpp = Math.max(1, ((doc.num(p?.get("Colors")) ?? 1) * (doc.num(p?.get("BitsPerComponent")) ?? 8)) >> 3);
  const paso = Math.ceil(((doc.num(p?.get("Columns")) ?? 1) * (doc.num(p?.get("Colors")) ?? 1) * (doc.num(p?.get("BitsPerComponent")) ?? 8)) / 8);
  const filas = Math.floor(datos.length / (paso + 1));
  const out = new Uint8Array(filas * paso);
  for (let y = 0; y < filas; y++) {
    const tipo = datos[y * (paso + 1)]!;
    for (let x = 0; x < paso; x++) {
      const v = datos[y * (paso + 1) + 1 + x]!;
      const a = x >= bpp ? out[y * paso + x - bpp]! : 0;
      const b = y > 0 ? out[(y - 1) * paso + x]! : 0;
      const c = x >= bpp && y > 0 ? out[(y - 1) * paso + x - bpp]! : 0;
      let mas = 0;
      if (tipo === 1) mas = a;
      else if (tipo === 2) mas = b;
      else if (tipo === 3) mas = (a + b) >> 1;
      else if (tipo === 4) {
        const [pa, pb, pc] = [Math.abs(b - c), Math.abs(a - c), Math.abs(a + b - 2 * c)];
        mas = pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
      }
      out[y * paso + x] = (v + mas) & 255;
    }
  }
  return out;
}

/** Texto pegado (o de un PDF copiado): cada línea, partida en celdas por tabuladores o dos espacios o más. */
export function lineasDeTexto(texto: string): Linea[] {
  return texto
    .slice(0, TEXTO_MAX)
    .split(/\r?\n/)
    .map((linea) => {
      const celdas: Celda[] = [];
      const re = /[^\t]+?(?=\t| {2,}|$)/g;
      for (let m = re.exec(linea); m; m = re.exec(linea)) {
        const t = m[0].trim();
        if (t) celdas.push({ x: m.index, fin: m.index + m[0].length, texto: t });
        if (re.lastIndex === m.index) re.lastIndex++;
      }
      return celdas;
    })
    .filter((l) => l.length > 0);
}

// ─── Los movimientos ───────────────────────────────────────────────────────────────────────────────────────────

const plano = (t: string) => t.normalize("NFD").replace(/\p{M}/gu, "").toUpperCase();

const MESES: Record<string, number> = {
  ENE: 1, JAN: 1, FEB: 2, MAR: 3, ABR: 4, APR: 4, MAY: 5, JUN: 6, JUL: 7, AGO: 8, AUG: 8, SEP: 9, SET: 9, OCT: 10, NOV: 11, DIC: 12, DEC: 12,
};
const FECHA_NUM = /^(\d{1,2})[/.-](\d{1,2})(?:[/.-](\d{4}|\d{2}))?(?![\d,])/;
const FECHA_ISO = /^(\d{4})-(\d{2})-(\d{2})/;
const FECHA_MES = /^(\d{1,2})[\s/-]?(ENE|FEB|MAR|ABR|MAY|JUN|JUL|AGO|SEPT?|SET|OCT|NOV|DIC|JAN|APR|AUG|DEC)[A-Z]*\.?(?:[\s/-]?(\d{4}|\d{2})(?![\dA-Z]))?/;

const dosCifras = (n: number) => String(n).padStart(2, "0");

/** El año que falta: el que deja la fecha más cerca del final del período. */
function conAnio(mes: number, dia: number, anio: number | null, periodo: Periodo): Day | null {
  if (mes < 1 || mes > 12 || dia < 1 || dia > 31) return null;
  if (anio !== null) {
    const a = anio < 100 ? 2000 + anio : anio;
    return `${a}-${dosCifras(mes)}-${dosCifras(dia)}`;
  }
  const base = Number(periodo.hasta.slice(0, 4));
  const ref = Date.parse(`${periodo.hasta}T00:00:00Z`);
  let mejor: Day | null = null;
  let dist = Infinity;
  for (const a of [base - 1, base, base + 1]) {
    const d = `${a}-${dosCifras(mes)}-${dosCifras(dia)}`;
    const x = Math.abs(Date.parse(`${d}T00:00:00Z`) - ref);
    if (x < dist) {
      dist = x;
      mejor = d;
    }
  }
  return mejor;
}

/** Una fecha al principio de `texto`: el día y cuánto texto ocupa. `mdy`: mes/día (inglés de Estados Unidos). */
export function fechaAlInicio(texto: string, periodo: Periodo, mdy = false): { dia: Day; largo: number } | null {
  const t = plano(texto);
  let m = FECHA_ISO.exec(t);
  if (m) {
    const d = conAnio(Number(m[2]), Number(m[3]), Number(m[1]), periodo);
    return d ? { dia: d, largo: m[0].length } : null;
  }
  m = FECHA_MES.exec(t);
  if (m) {
    const d = conAnio(MESES[m[2]!.slice(0, 3) === "SEP" ? "SEP" : m[2]!.slice(0, 3)] ?? 0, Number(m[1]), m[3] ? Number(m[3]) : null, periodo);
    return d ? { dia: d, largo: m[0].length } : null;
  }
  m = FECHA_NUM.exec(t);
  if (m) {
    let a = Number(m[1]);
    let b = Number(m[2]);
    if (mdy && b <= 12 && a <= 12) [a, b] = [b, a];
    else if (a <= 12 && b > 12) [a, b] = [b, a];
    const d = conAnio(b, a, m[3] ? Number(m[3]) : null, periodo);
    return d ? { dia: d, largo: m[0].length } : null;
  }
  return null;
}

/** Un monto que ocupa toda la celda: «1,234.56», «1.234,56-», «(45.90)», «S/ 12.00», «US$ 5.00 CR». */
const MONTO = /^\(?\s*([+-])?\s*(S\/\.?|US\$|U\$S|\$|USD|PEN|EUR|€|R\$)?\s*([+-])?\s*(\d{1,3}(?:[.,' ]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)\s*\)?\s*(-|CR|DB|DR|\+)?$/;
/** El monto al final de una celda que trae también texto. */
const MONTO_AL_FINAL = /\s((?:S\/\.?|US\$|\$)?\s?-?\d{1,3}(?:[.,]\d{3})*[.,]\d{2}-?)$/;

const DIVISAS: Record<string, string> = { "S/": "PEN", "S/.": "PEN", PEN: "PEN", "US$": "USD", U$S: "USD", USD: "USD", EUR: "EUR", "€": "EUR", R$: "BRL" };

interface Monto {
  valor: number;
  /** Si el texto lo escribe como negativo (signo, paréntesis o «CR»). */
  negativo: boolean;
  credito: boolean;
  moneda: string | null;
}

export function leerMonto(texto: string): Monto | null {
  const t = plano(texto).trim();
  const m = MONTO.exec(t);
  if (!m) return null;
  let cifra = m[4]!.replace(/[' ]/g, "");
  const dec = /[.,](\d{1,2})$/.exec(cifra);
  // Con un solo separador y tres cifras detrás es de miles; con dos o una, decimal.
  const entera = dec ? cifra.slice(0, dec.index) : cifra;
  cifra = `${entera.replace(/[.,]/g, "")}${dec ? `.${dec[1]}` : ""}`;
  const valor = Number(cifra);
  if (!Number.isFinite(valor)) return null;
  // Sin decimales y sin separador de miles puede ser una referencia, no un monto.
  if (!dec && !/[.,' ]/.test(m[4]!)) return null;
  const negativo = m[1] === "-" || m[3] === "-" || m[5] === "-" || (t.startsWith("(") && t.endsWith(")"));
  return { valor, negativo, credito: m[5] === "CR", moneda: m[2] ? (DIVISAS[m[2]] ?? null) : null };
}

type Rol = "cargo" | "abono" | "saldo" | "monto";
interface Columna {
  centro: number;
  rol: Rol;
  moneda: string | null;
}

/** Si una celda es la cabecera de una columna de montos. */
function columna(texto: string): { rol: Rol; moneda: string | null } | null {
  const t = plano(texto).replace(/[()]/g, " ").trim();
  const moneda = /\b(DOLARES|USD)\b|US\$/.test(t) ? "USD" : /\b(SOLES|PEN)\b|S\/\.?/.test(t) ? "PEN" : /\b(EUROS?|EUR)\b|€/.test(t) ? "EUR" : null;
  if (/\bSALDOS?\b/.test(t)) return { rol: "saldo", moneda };
  if (/\b(CARGOS?|DEBITOS?|RETIROS?|DEBE|SALIDAS?|EGRESOS?)\b/.test(t)) return { rol: "cargo", moneda };
  if (/\b(ABONOS?|CREDITOS?|DEPOSITOS?|HABER|ENTRADAS?|INGRESOS?)\b/.test(t)) return { rol: "abono", moneda };
  if (/\b(IMPORTES?|MONTOS?|VALOR|CONSUMOS?)\b/.test(t) || (moneda && t.split(/\s+/).length <= 2)) return { rol: "monto", moneda };
  return null;
}

const NO_ES_MOVIMIENTO = /^(SALDO|TOTAL|SUBTOTAL|PAGO MINIMO|PAGO TOTAL|LINEA DE CREDITO|CREDITO DISPONIBLE|DEUDA)\b/;
const ES_ABONO = /\b(ABONO|DEPOSITO|DEP\.?|HABERES|SUELDO|REMUNERACION|INTERES(ES)? (GANADO|A FAVOR)|DEVOLUCION|EXTORNO|REEMBOLSO|NOTA DE CREDITO|TRANSF\w* (RECIBIDA|DE TERCEROS))\b/;
const ES_PAGO_TARJETA = /\b(PAGO|ABONO|DEVOLUCION|EXTORNO|REEMBOLSO|NOTA DE CREDITO|ANULACION)\b/;

/** El nombre que se sugiere: el texto del banco sin referencias largas ni asteriscos, con mayúscula inicial. */
export function nombreLimpio(crudo: string): string {
  const limpio = crudo
    .replace(/[*#_]+/g, " ")
    .replace(/\b\d{6,}\b/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  return limpio
    .toLocaleLowerCase("es")
    .replace(/(^|[\s/.-])(\p{L})/gu, (_, a: string, b: string) => a + b.toLocaleUpperCase("es"))
    .slice(0, 80);
}

export interface Lectura {
  filas: FilaBanco[];
  /** Si hubo líneas con fecha y monto en una moneda que no es la de la cuenta: para el aviso de «otra moneda». */
  monedas: string[];
}

/**
 * Los movimientos de las líneas de un estado de cuenta. `tarjeta`: lo escrito en positivo es un consumo. `mdy`: fechas
 * mes/día. `periodo` completa el año que el banco no escribe.
 */
export function leerMovimientos(paginas: readonly Linea[][], o: { periodo: Periodo; tarjeta: boolean; mdy?: boolean }): Lectura {
  const filas: FilaBanco[] = [];
  const monedas = new Set<string>();
  let columnas: Columna[] = [];
  let seccion: string | null = null;
  let saldoPrevio: number | null = null;
  for (const lineas of paginas) {
    for (const linea of lineas) {
      if (filas.length >= MOVIMIENTOS_MAX) break;
      const textoLinea = linea.map((c) => c.texto).join(" ");
      const fecha = fechaAlInicio(textoLinea, o.periodo, o.mdy);
      if (!fecha) {
        // ¿Una cabecera de columnas? Dos o más celdas que lo son.
        const cab = linea.map((c) => ({ c, col: columna(c.texto) })).filter((x) => x.col);
        if (cab.length >= 2 && cab.some((x) => x.col!.rol !== "monto" || x.col!.moneda)) {
          columnas = cab.map(({ c, col }) => ({ centro: (c.x + c.fin) / 2, rol: col!.rol, moneda: col!.moneda }));
          continue;
        }
        const p = plano(textoLinea);
        // «SALDO ANTERIOR 1,200.00»: el saldo con el que empieza.
        if (/^SALDO\b/.test(p)) {
          const ultimo = [...linea].reverse().map((c) => leerMonto(c.texto) ?? leerMonto(MONTO_AL_FINAL.exec(c.texto)?.[1] ?? "")).find((x) => x);
          if (ultimo) saldoPrevio = ultimo.negativo ? -ultimo.valor : ultimo.valor;
        }
        // Un título corto dice la moneda de lo que sigue.
        if (p.split(/\s+/).length <= 6) {
          if (/\b(DOLARES|USD)\b|US\$/.test(p)) seccion = "USD";
          else if (/\b(SOLES|PEN)\b|S\/\.?/.test(p)) seccion = "PEN";
          else if (/\b(EUROS|EUR)\b/.test(p)) seccion = "EUR";
        }
        continue;
      }

      // Las celdas tras la fecha (y tras una segunda fecha, la de proceso), con el monto final separado del texto.
      const celdas: Celda[] = [];
      let quitar = fecha.largo;
      for (const c of linea) {
        let t = c.texto;
        if (quitar > 0) {
          const corte = Math.min(quitar, t.length);
          quitar -= t.length + 1;
          t = t.slice(corte).trim();
          if (!t) continue;
        }
        const m = MONTO_AL_FINAL.exec(t);
        if (m && !leerMonto(t)) {
          const ancho = (c.fin - c.x) / Math.max(1, c.texto.length);
          const corte = t.length - m[1]!.length;
          celdas.push({ x: c.x, fin: c.fin - ancho * m[1]!.length, texto: t.slice(0, corte).trim() });
          celdas.push({ x: c.fin - ancho * m[1]!.length, fin: c.fin, texto: m[1]!.trim() });
        } else celdas.push({ x: c.fin - (c.fin - c.x) * (t.length / Math.max(1, c.texto.length)), fin: c.fin, texto: t });
      }
      const segunda = celdas[0] ? fechaAlInicio(celdas[0].texto, o.periodo, o.mdy) : null;
      if (segunda) {
        const resto = celdas[0]!.texto.slice(segunda.largo).trim();
        if (resto) celdas[0] = { ...celdas[0]!, texto: resto };
        else celdas.shift();
      }
      const montos: (Monto & { centro: number })[] = [];
      const texto: string[] = [];
      for (const c of celdas) {
        const m = leerMonto(c.texto);
        if (m) montos.push({ ...m, centro: (c.x + c.fin) / 2 });
        else if (montos.length === 0) texto.push(c.texto);
      }
      const crudo = texto.join(" ").replace(/\s+/g, " ").trim();
      if (montos.length === 0 || !crudo) continue;
      const p = plano(crudo);
      const esLineaDeSaldo = NO_ES_MOVIMIENTO.test(p);

      let monto: number | null = null;
      let moneda: string | null = null;
      let saldo: number | null = null;
      if (columnas.length > 0) {
        for (const m of montos) {
          const col = columnas.reduce((a, c) => (Math.abs(c.centro - m.centro) < Math.abs(a.centro - m.centro) ? c : a));
          if (col.rol === "saldo") {
            saldo = m.negativo ? -m.valor : m.valor;
            continue;
          }
          if (monto !== null || m.valor === 0) continue;
          moneda = col.moneda ?? m.moneda;
          if (col.rol === "cargo") monto = -m.valor;
          else if (col.rol === "abono") monto = m.valor;
          else monto = conSigno(m, p, o.tarjeta);
        }
      } else {
        const mov = montos[0]!;
        if (montos.length >= 2 && !o.tarjeta) {
          const ultimo = montos[montos.length - 1]!;
          saldo = ultimo.negativo ? -ultimo.valor : ultimo.valor;
        }
        moneda = mov.moneda;
        monto = conSigno(mov, p, o.tarjeta);
        // En una cuenta, el saldo de la línea anterior dice el signo mejor que nada.
        if (!o.tarjeta && saldo !== null && saldoPrevio !== null && !mov.negativo) {
          if (Math.abs(saldoPrevio + mov.valor - saldo) < 0.011) monto = mov.valor;
          else if (Math.abs(saldoPrevio - mov.valor - saldo) < 0.011) monto = -mov.valor;
        }
      }
      if (saldo !== null) saldoPrevio = saldo;
      if (esLineaDeSaldo || monto === null || Math.abs(monto) < 0.005) continue;
      const final = moneda ?? seccion;
      if (final) monedas.add(final);
      filas.push({ id: filas.length, dia: fecha.dia, monto: Math.round(monto * 100) / 100, nombre: nombreLimpio(crudo) || crudo, crudo, moneda: final });
    }
  }
  return { filas, monedas: [...monedas] };
}

/** El signo cuando ninguna columna lo dice. */
function conSigno(m: Monto, descripcion: string, tarjeta: boolean): number {
  if (tarjeta) return m.negativo || m.credito || ES_PAGO_TARJETA.test(descripcion) ? m.valor : -m.valor;
  if (m.negativo) return -m.valor;
  return ES_ABONO.test(descripcion) ? m.valor : -m.valor;
}
