import { describe, it, expect } from "vitest";
import {
  fromJsonApi,
  withRelationships,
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
