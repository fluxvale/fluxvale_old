import { describe, it, expect } from "vitest";
import {
  fromJsonApi,
  withRelationships,
  buildIncludedIndex,
  getIncluded,
  type JsonApiResource,
  type Relationships,
} from "./jsonapi";

describe("fromJsonApi", () => {
  it("flattens a resource with id and attributes", () => {
    interface UserAttributes {
      name: string;
      email: string;
    }

    const resource: JsonApiResource<UserAttributes> = {
      id: "1",
      attributes: {
        name: "John Doe",
        email: "john@example.com",
      },
    };

    const result = fromJsonApi(resource);

    expect(result).toEqual({
      id: "1",
      name: "John Doe",
      email: "john@example.com",
    });
  });

  it("handles empty attributes", () => {
    const resource: JsonApiResource<Record<string, never>> = {
      id: "2",
      attributes: {},
    };

    const result = fromJsonApi(resource);

    expect(result).toEqual({
      id: "2",
    });
  });
});

describe("withRelationships", () => {
  it("flattens resource with single relationship using explicit mapping", () => {
    const relationships: Relationships = {
      company: {
        data: { id: "2", type: "companies" },
      },
    };

    const resource = {
      id: "1",
      attributes: { name: "John" },
      relationships,
    };

    const result = withRelationships(resource, { company: "companyId" });

    expect(result).toEqual({
      id: "1",
      name: "John",
      companyId: "2",
    });
  });

  it("flattens resource with multiple relationships using explicit mapping", () => {
    const relationships: Relationships = {
      company: {
        data: { id: "2", type: "companies" },
      },
      manager: {
        data: { id: "3", type: "users" },
      },
    };

    const resource = {
      id: "1",
      attributes: { name: "John" },
      relationships,
    };

    const result = withRelationships(resource, { company: "companyId", manager: "managerId" });

    expect(result).toEqual({
      id: "1",
      name: "John",
      companyId: "2",
      managerId: "3",
    });
  });

  it("handles array relationships (hasMany) using explicit mapping", () => {
    const relationships: Relationships = {
      teams: {
        data: [
          { id: "2", type: "teams" },
          { id: "3", type: "teams" },
        ],
      },
    };

    const resource = {
      id: "1",
      attributes: { name: "John" },
      relationships,
    };

    const result = withRelationships(resource, { teams: "teamId" });

    expect(result).toEqual({
      id: "1",
      name: "John",
      teamId: "2", // Takes first element for single relationships
    });
  });

  it("handles resource without relationships", () => {
    const resource = {
      id: "1",
      attributes: { name: "John" },
    };

    const result = withRelationships(resource, { company: "companyId" });

    expect(result).toEqual({
      id: "1",
      name: "John",
    });
  });

  it("handles null relationship data gracefully", () => {
    const relationships: Relationships = {
      company: {
        data: null as unknown as { id: string; type: string },
      },
    };

    const resource = {
      id: "1",
      attributes: { name: "John" },
      relationships,
    };

    const result = withRelationships(resource, { company: "companyId" });

    // Should not include companyId when relationship data is null
    expect(result).toEqual({
      id: "1",
      name: "John",
    });
  });
});

describe("buildIncludedIndex", () => {
  it("builds an index keyed by type:id", () => {
    const included: JsonApiResource<unknown>[] = [
      { id: "1", type: "category", attributes: { name: "Databases" } },
      { id: "2", type: "category", attributes: { name: "DevOps" } },
      { id: "a", type: "app_version", attributes: { version: "1.0" } },
    ];

    const index = buildIncludedIndex(included);

    expect(index.has("category:1")).toBe(true);
    expect(index.has("category:2")).toBe(true);
    expect(index.has("app_version:a")).toBe(true);
    expect(index.has("category:3")).toBe(false);
  });

  it("returns an empty map when included is absent", () => {
    const index = buildIncludedIndex(undefined);
    expect(index.size).toBe(0);
  });

  it("skips resources lacking a type", () => {
    const included: JsonApiResource<unknown>[] = [
      { id: "1", attributes: { name: "no type" } },
      { id: "2", type: "category", attributes: { name: "Databases" } },
    ];

    const index = buildIncludedIndex(included);

    expect(index.size).toBe(1);
    expect(index.has("category:2")).toBe(true);
  });
});

describe("getIncluded", () => {
  const included: JsonApiResource<unknown>[] = [
    { id: "1", type: "category", attributes: { name: "Databases", slug: "databases" } },
    { id: "2", type: "category", attributes: { name: "DevOps", slug: "devops" } },
  ];

  it("resolves an included resource with flattened attributes", () => {
    interface CategoryAttributes {
      name: string;
      slug: string;
    }

    const index = buildIncludedIndex(included);
    const result = getIncluded<CategoryAttributes>(index, "category", "1");

    expect(result).toEqual({ id: "1", name: "Databases", slug: "databases" });
  });

  it("returns undefined for an unknown id", () => {
    const index = buildIncludedIndex(included);
    expect(getIncluded(index, "category", "999")).toBeUndefined();
  });

  it("returns undefined for an unknown type", () => {
    const index = buildIncludedIndex(included);
    expect(getIncluded(index, "app_version", "1")).toBeUndefined();
  });

  it("returns undefined when id is undefined", () => {
    const index = buildIncludedIndex(included);
    expect(getIncluded(index, "category", undefined)).toBeUndefined();
  });

  it("returns undefined when the index is empty", () => {
    const index = buildIncludedIndex(undefined);
    expect(getIncluded(index, "category", "1")).toBeUndefined();
  });
});
