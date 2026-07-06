import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { configurableEnvVarSpecSchema, parseConfigurableEnvVars } from "./configurable-env-vars";

describe("configurableEnvVarSpecSchema", () => {
  it("parses a valid full spec", () => {
    const spec = {
      label: "SMTP Host",
      description: "SMTP server hostname",
      type: "string",
      required: true,
      default: "",
      secret: false,
    };
    expect(configurableEnvVarSpecSchema.parse(spec)).toEqual(spec);
  });

  it("parses a minimal spec (only required fields)", () => {
    expect(configurableEnvVarSpecSchema.parse({ label: "Port", type: "integer" })).toEqual({
      label: "Port",
      type: "integer",
    });
  });

  it("accepts all supported types", () => {
    for (const type of ["string", "integer", "boolean"] as const) {
      expect(configurableEnvVarSpecSchema.safeParse({ label: "x", type }).success).toBe(true);
    }
  });

  it("rejects an unknown type", () => {
    expect(configurableEnvVarSpecSchema.safeParse({ label: "x", type: "float" }).success).toBe(
      false
    );
  });

  it("rejects a spec missing the label", () => {
    expect(configurableEnvVarSpecSchema.safeParse({ type: "string" }).success).toBe(false);
  });
});

describe("parseConfigurableEnvVars", () => {
  beforeEach(() => {
    vi.spyOn(console, "warn").mockImplementation(() => {});
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it("parses a well-formed map", () => {
    const raw = {
      SMTP_HOST: { label: "Host", type: "string", required: true },
      PORT: { label: "Port", type: "integer" },
    };
    expect(parseConfigurableEnvVars(raw)).toEqual(raw);
  });

  it("coerces native-typed defaults (int/bool) to strings (matches backend wire format)", () => {
    // The backend serializes `default` as a native value matching the field
    // type (587 for :integer, true for :boolean) — see app_version_api_test.exs.
    const parsed = parseConfigurableEnvVars({
      PORT: { label: "Port", type: "integer", default: 587 },
      TLS: { label: "TLS", type: "boolean", default: true },
      HOST: { label: "Host", type: "string", default: "smtp" },
    });
    expect(parsed.PORT.default).toBe("587");
    expect(parsed.TLS.default).toBe("true");
    expect(parsed.HOST.default).toBe("smtp");
  });

  it("returns {} and warns when the raw value is undefined (drift recovery)", () => {
    expect(parseConfigurableEnvVars(undefined)).toEqual({});
    expect(console.warn).toHaveBeenCalled();
  });

  it("returns {} and warns on a malformed spec value", () => {
    expect(parseConfigurableEnvVars({ BAD: { type: "nope-this-isnt-valid" } })).toEqual({});
    expect(console.warn).toHaveBeenCalled();
  });

  it("returns {} for a non-object input", () => {
    expect(parseConfigurableEnvVars("not-a-map")).toEqual({});
    expect(console.warn).toHaveBeenCalled();
  });

  it("returns {} for an empty map without warning", () => {
    expect(parseConfigurableEnvVars({})).toEqual({});
    expect(console.warn).not.toHaveBeenCalled();
  });
});
