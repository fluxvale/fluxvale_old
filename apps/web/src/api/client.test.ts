import { describe, it, expect } from "vitest";
import { apiFetch, ApiError } from "./client";

describe("ApiError", () => {
  it("creates error with status and data", () => {
    const error = new ApiError("Not found", 404, { message: "Resource not found" });

    expect(error.message).toBe("Not found");
    expect(error.status).toBe(404);
    expect(error.data).toEqual({ message: "Resource not found" });
    expect(error.name).toBe("ApiError");
  });
});

describe("apiFetch", () => {
  it("should be defined", () => {
    expect(apiFetch).toBeDefined();
  });
});
