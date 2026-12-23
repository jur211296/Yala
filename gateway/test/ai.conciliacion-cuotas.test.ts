/**
 * La tabla de compras en cuotas de un estado de cuenta (2.4, YAL-715): `installments` en la respuesta de `statement.read`.
 *
 * Fija el contrato con la app: los campos, en el mismo orden que `VisionInstallment`; que no es obligatorio (una respuesta sin
 * él se lee como antes), y que la foto suelta no lo lleva. Todo es inventado.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { ROUTES, STATEMENT_SCHEMA, TASK_SCHEMAS, type ManagedRoute } from "../src/ai/routes";
import { STATEMENT_INSTALLMENT_FIELDS } from "../src/ai/schemas";

interface Node { type?: string | string[]; enum?: unknown[]; required?: string[]; properties?: Record<string, Node>; items?: Node }
const statement = STATEMENT_SCHEMA.schema as unknown as Node;
const photo = TASK_SCHEMAS["photo.read"].schema as unknown as Node;
const row = statement.properties!.installments.items!;
const swift = readFileSync(new URL("../../Yala/App/Services/ImageVision/ImageVisionService.swift", import.meta.url), "utf8");

describe("statement.read · la tabla de compras en cuotas", () => {
  it("la fila usa el esquema con cuotas; la foto suelta sigue sin ellas", () => {
    expect((ROUTES["statement.read"] as ManagedRoute).params.jsonSchema).toBe(STATEMENT_SCHEMA);
    expect((ROUTES["photo.read"] as ManagedRoute).params.jsonSchema).toBe(TASK_SCHEMAS["photo.read"]);
    expect(photo.properties).not.toHaveProperty("installments");
  });

  it("no es obligatorio y admite null: una respuesta sin cuotas vale como antes", () => {
    expect(statement.required).toEqual(photo.required);
    expect(statement.required).not.toContain("installments");
    expect(statement.properties!.installments.type).toEqual(["array", "null"]);
  });

  it("los movimientos normales no cambian", () => {
    expect(statement.properties!.transactions).toBe(photo.properties!.transactions);
  });

  it("cada campo puede faltar en la tabla, así que admite null", () => {
    expect(row.required).toEqual([...STATEMENT_INSTALLMENT_FIELDS]);
    expect(Object.keys(row.properties!)).toEqual([...STATEMENT_INSTALLMENT_FIELDS]);
    for (const field of Object.values(row.properties!)) expect(field.type).toContain("null");
  });

  it("los nombres son los que lee la app, en el mismo orden", () => {
    const struct = swift.slice(swift.indexOf("struct VisionInstallment"), swift.indexOf("extension VisionInstallment"));
    const names = [...struct.matchAll(/^ {4}var (\w+):/gm)].map((m) => m[1]);
    expect(names).toEqual([...STATEMENT_INSTALLMENT_FIELDS]);
  });

  it("el mensaje de la página pide esos campos, en texto y en imagen", () => {
    const rules = swift.slice(swift.indexOf("static let installmentRules"));
    for (const field of STATEMENT_INSTALLMENT_FIELDS) expect(rules.slice(0, 2500)).toContain(`"${field}"`);
    expect(swift.match(/\\\(Self\.installmentRules\)/g)?.length).toBeGreaterThanOrEqual(2);
  });
});
