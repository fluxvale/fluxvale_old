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
  it("flattens resource with single relationship", () => {
    interface UserAttributes {
      name: string;
    }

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

    const result = withRelationships<UserAttributes, typeof relationships>(resource);

    expect(result).toEqual({
      id: "1",
      name: "John",
      companyId: "2",
    });
  });

  it("flattens resource with multiple relationships", () => {
    interface UserAttributes {
      name: string;
    }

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

    const result = withRelationships<UserAttributes, typeof relationships>(resource);

    expect(result).toEqual({
      id: "1",
      name: "John",
      companyId: "2",
      managerId: "3",
    });
  });

  it("handles array relationships (hasMany)", () => {
    interface UserAttributes {
      name: string;
    }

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

    const result = withRelationships<UserAttributes, typeof relationships>(resource);

    expect(result).toEqual({
      id: "1",
      name: "John",
      teamsIds: ["2", "3"],
    });
  });

  it("handles resource without relationships", () => {
    interface UserAttributes {
      name: string;
    }

    const resource = {
      id: "1",
      attributes: { name: "John" },
    };

    const result = withRelationships<UserAttributes, Relationships>(resource);

    expect(result).toEqual({
      id: "1",
      name: "John",
    });
  });
});
