/**
 * Abrir un PDF con contraseña en el navegador (YAL-868, CTA-10), como `PDFKit` en el iPhone: la contraseña y el archivo no salen de
 * aquí. El cifrado estándar del PDF: RC4 y AES de 128 bits (revisiones 2 a 4) y AES de 256 (5 y 6). MD5 y RC4 van escritos aquí
 * porque el navegador no los da; AES y SHA son los de `crypto.subtle`.
 *
 * Solo se descifran los flujos (el contenido de las páginas, las fuentes y las imágenes): lo que un estado de cuenta necesita. Los
 * textos sueltos de los objetos (el título, el autor) se quedan como estén.
 */

/** Lo que dice `/Encrypt`, ya leído. Los textos son bytes. */
export interface Cifrado {
  version: number;
  revision: number;
  /** En bytes. */
  largoClave: number;
  o: Uint8Array;
  u: Uint8Array;
  oe: Uint8Array;
  ue: Uint8Array;
  permisos: number;
  cifraMetadatos: boolean;
  id: Uint8Array;
  metodo: "rc4" | "aes" | "aes256" | "ninguno";
}

export type Descifrar = (n: number, generacion: number, datos: Uint8Array) => Promise<Uint8Array>;

const RELLENO = Uint8Array.from([
  0x28, 0xbf, 0x4e, 0x5e, 0x4e, 0x75, 0x8a, 0x41, 0x64, 0x00, 0x4e, 0x56, 0xff, 0xfa, 0x01, 0x08, 0x2e, 0x2e, 0x00, 0xb6, 0xd0, 0x68, 0x3e, 0x80, 0x2f, 0x0c, 0xa9, 0xfe, 0x64, 0x53, 0x69, 0x7a,
]);

const juntar = (...xs: Uint8Array[]): Uint8Array => {
  const out = new Uint8Array(xs.reduce((a, x) => a + x.length, 0));
  let i = 0;
  for (const x of xs) {
    out.set(x, i);
    i += x.length;
  }
  return out;
};
const iguales = (a: Uint8Array, b: Uint8Array) => a.length === b.length && a.every((x, i) => x === b[i]);

// ─── MD5 y RC4 ─────────────────────────────────────────────────────────────────────────────────────────────────

const GIROS = [7, 12, 17, 22, 5, 9, 14, 20, 4, 11, 16, 23, 6, 10, 15, 21];
const K = Array.from({ length: 64 }, (_, i) => Math.floor(Math.abs(Math.sin(i + 1)) * 2 ** 32) >>> 0);

export function md5(datos: Uint8Array): Uint8Array {
  const largo = (((datos.length + 8) >> 6) + 1) * 64;
  const m = new Uint8Array(largo);
  m.set(datos);
  m[datos.length] = 0x80;
  const v = new DataView(m.buffer);
  v.setUint32(largo - 8, (datos.length * 8) >>> 0, true);
  v.setUint32(largo - 4, Math.floor(datos.length / 2 ** 29), true);
  let [a0, b0, c0, d0] = [0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476];
  for (let o = 0; o < largo; o += 64) {
    let [a, b, c, d] = [a0, b0, c0, d0];
    for (let i = 0; i < 64; i++) {
      const vuelta = i >> 4;
      const f = vuelta === 0 ? (b & c) | (~b & d) : vuelta === 1 ? (d & b) | (~d & c) : vuelta === 2 ? b ^ c ^ d : c ^ (b | ~d);
      const g = [i, 5 * i + 1, 3 * i + 5, 7 * i][vuelta]! % 16;
      const s = GIROS[vuelta * 4 + (i % 4)]!;
      const x = (a + f + K[i]! + v.getUint32(o + g * 4, true)) >>> 0;
      [a, d, c, b] = [d, c, b, (b + ((x << s) | (x >>> (32 - s)))) >>> 0];
    }
    [a0, b0, c0, d0] = [(a0 + a) >>> 0, (b0 + b) >>> 0, (c0 + c) >>> 0, (d0 + d) >>> 0];
  }
  const out = new Uint8Array(16);
  const w = new DataView(out.buffer);
  [a0, b0, c0, d0].forEach((x, i) => w.setUint32(i * 4, x, true));
  return out;
}

export function rc4(clave: Uint8Array, datos: Uint8Array): Uint8Array {
  const s = Uint8Array.from({ length: 256 }, (_, i) => i);
  for (let i = 0, j = 0; i < 256; i++) {
    j = (j + s[i]! + clave[i % clave.length]!) & 255;
    [s[i], s[j]] = [s[j]!, s[i]!];
  }
  const out = new Uint8Array(datos.length);
  for (let k = 0, i = 0, j = 0; k < datos.length; k++) {
    i = (i + 1) & 255;
    j = (j + s[i]!) & 255;
    [s[i], s[j]] = [s[j]!, s[i]!];
    out[k] = datos[k]! ^ s[(s[i]! + s[j]!) & 255]!;
  }
  return out;
}

// ─── AES y SHA del navegador ───────────────────────────────────────────────────────────────────────────────────

type Buf = Uint8Array<ArrayBuffer>;
const buf = (x: Uint8Array): Buf => new Uint8Array(x);
const sha = async (bits: 256 | 384 | 512, datos: Uint8Array) => new Uint8Array(await crypto.subtle.digest(`SHA-${bits}`, buf(datos)));
const claveAes = (k: Uint8Array) => crypto.subtle.importKey("raw", buf(k), "AES-CBC", false, ["encrypt", "decrypt"]);

/** AES-CBC sin relleno: el navegador siempre lo añade, así que sobra el último bloque. */
async function cifrarSinRelleno(k: Uint8Array, iv: Uint8Array, datos: Uint8Array): Promise<Uint8Array> {
  const out = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-CBC", iv: buf(iv) }, await claveAes(k), buf(datos)));
  return out.subarray(0, datos.length);
}

/** Y al revés: se añade un bloque que, al descifrarse, es el relleno que el navegador exige. */
async function descifrarSinRelleno(k: Uint8Array, iv: Uint8Array, datos: Uint8Array): Promise<Uint8Array> {
  const enteros = datos.subarray(0, datos.length - (datos.length % 16));
  if (enteros.length === 0) return new Uint8Array(0);
  const clave = await claveAes(k);
  const cola = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-CBC", iv: buf(enteros.subarray(enteros.length - 16)) }, clave, new Uint8Array(0)));
  return new Uint8Array(await crypto.subtle.decrypt({ name: "AES-CBC", iv: buf(iv) }, clave, buf(juntar(enteros, cola))));
}

/** Un flujo en AES: los 16 primeros bytes son el vector y los últimos, el relleno. */
async function abrirAes(k: Uint8Array, datos: Uint8Array): Promise<Uint8Array> {
  if (datos.length < 32) return new Uint8Array(0);
  const claro = await descifrarSinRelleno(k, datos.subarray(0, 16), datos.subarray(16));
  const n = claro[claro.length - 1] ?? 0;
  return n >= 1 && n <= 16 ? claro.subarray(0, claro.length - n) : claro;
}

// ─── La contraseña ─────────────────────────────────────────────────────────────────────────────────────────────

const enLatin1 = (s: string) => Uint8Array.from([...s].map((c) => c.charCodeAt(0) & 255));
const rellena = (p: Uint8Array) => juntar(p, RELLENO).subarray(0, 32);

/** La clave del documento con la contraseña de quien lo abre (algoritmo 2 de la norma). */
function claveVieja(c: Cifrado, p: Uint8Array): Uint8Array {
  const permisos = new Uint8Array(4);
  new DataView(permisos.buffer).setInt32(0, c.permisos | 0, true);
  let k = md5(juntar(rellena(p), c.o.subarray(0, 32), permisos, c.id, c.revision >= 4 && !c.cifraMetadatos ? new Uint8Array(4).fill(255) : new Uint8Array(0)));
  if (c.revision >= 3) for (let i = 0; i < 50; i++) k = md5(k.subarray(0, c.largoClave));
  return k.subarray(0, c.largoClave);
}

const conX = (k: Uint8Array, i: number) => k.map((b) => b ^ i);

function abreVieja(c: Cifrado, k: Uint8Array): boolean {
  if (c.revision === 2) return iguales(rc4(k, RELLENO), c.u.subarray(0, 32));
  let x = md5(juntar(RELLENO, c.id));
  for (let i = 0; i < 20; i++) x = rc4(conX(k, i), x);
  return iguales(x, c.u.subarray(0, 16));
}

/** Con la contraseña de administrador, la de quien lo abre sale de `/O` (algoritmo 7). */
function delAdministrador(c: Cifrado, p: Uint8Array): Uint8Array {
  let k = md5(rellena(p));
  if (c.revision >= 3) for (let i = 0; i < 50; i++) k = md5(k);
  k = k.subarray(0, c.largoClave);
  let x = c.o.subarray(0, 32);
  if (c.revision === 2) return rc4(k, x);
  for (let i = 19; i >= 0; i--) x = rc4(conX(k, i), x);
  return x;
}

/** El resumen de las revisiones 5 y 6 (algoritmo 2.B). */
async function resumen(c: Cifrado, p: Uint8Array, sal: Uint8Array, u: Uint8Array): Promise<Uint8Array> {
  let k = await sha(256, juntar(p, sal, u));
  if (c.revision < 6) return k;
  for (let i = 0; ; i++) {
    const uno = juntar(p, k, u);
    const e = await cifrarSinRelleno(k.subarray(0, 16), k.subarray(16, 32), juntar(...Array.from({ length: 64 }, () => uno)));
    const resto = e.subarray(0, 16).reduce((a, b) => a + b, 0) % 3;
    k = await sha(([256, 384, 512] as const)[resto]!, e);
    if (i >= 63 && e[e.length - 1]! <= i - 31) return k.subarray(0, 32);
  }
}

async function claveNueva(c: Cifrado, clave: string): Promise<Uint8Array | null> {
  const p = new TextEncoder().encode(clave.normalize("NFKC")).subarray(0, 127);
  const nada = new Uint8Array(0);
  const u = c.u.subarray(0, 48);
  for (const [x, cifrada, extra] of [
    [c.u, c.ue, nada],
    [c.o, c.oe, u],
  ] as const) {
    if (iguales(await resumen(c, p, x.subarray(32, 40), extra), x.subarray(0, 32)))
      return descifrarSinRelleno(await resumen(c, p, x.subarray(40, 48), extra), new Uint8Array(16), cifrada.subarray(0, 32));
  }
  return null;
}

/** Cómo se descifra cada flujo con esa contraseña (de quien lo abre o de administrador), o `null` si no es la suya. */
export async function abrirCifrado(c: Cifrado, clave: string): Promise<Descifrar | null> {
  let k: Uint8Array | null = null;
  if (c.revision >= 5) k = await claveNueva(c, clave);
  else {
    const p = enLatin1(clave);
    k = [p, delAdministrador(c, p)].map((x) => claveVieja(c, x)).find((x) => abreVieja(c, x)) ?? null;
  }
  if (!k) return null;
  const doc = k;
  if (c.metodo === "ninguno") return async (_n, _g, datos) => datos;
  if (c.metodo === "aes256") return (_n, _g, datos) => abrirAes(doc, datos);
  return async (n, g, datos) => {
    const suya = md5(juntar(doc, Uint8Array.from([n & 255, (n >> 8) & 255, (n >> 16) & 255, g & 255, (g >> 8) & 255]), c.metodo === "aes" ? enLatin1("sAlT") : new Uint8Array(0))).subarray(0, Math.min(16, doc.length + 5));
    return c.metodo === "aes" ? abrirAes(suya, datos) : rc4(suya, datos);
  };
}
