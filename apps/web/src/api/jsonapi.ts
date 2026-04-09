export interface JsonApiResource<TAttributes> {
  id: string;
  attributes: TAttributes;
}

export interface RelationshipData {
  id: string;
  type: string;
}

export interface Relationship {
  data: RelationshipData | RelationshipData[];
}

export type Relationships = Record<string, Relationship>;

export type RelationshipIds<TRelationships extends Relationships> = {
  [K in keyof TRelationships as `${K & string}Id`]: string | string[];
};

/**
 * Flattens a JSON:API resource into a plain object.
 *
 * @example
 * const resource = { id: "1", attributes: { name: "John" } };
 * fromJsonApi(resource); // { id: "1", name: "John" }
 */
export function fromJsonApi<TAttributes>(
  resource: JsonApiResource<TAttributes>
): { id: string } & TAttributes {
  return {
    id: resource.id,
    ...resource.attributes,
  } as { id: string } & TAttributes;
}

function extractRelationshipIds(rel: Relationship): string | string[] {
  if (Array.isArray(rel.data)) {
    return rel.data.map((d) => d.id);
  }
  return rel.data.id;
}

/**
 * Flattens a JSON:API resource including relationships.
 * Converts relationships to `*Id` fields for easier access.
 *
 * @example
 * const resource = {
 *   id: "1",
 *   attributes: { name: "John" },
 *   relationships: { company: { data: { id: "2", type: "companies" } } }
 * };
 * withRelationships(resource); // { id: "1", name: "John", companyId: "2" }
 */
export function withRelationships<TAttributes, TRelationships extends Relationships>(
  resource: JsonApiResource<TAttributes> & { relationships?: TRelationships }
): { id: string } & TAttributes & RelationshipIds<TRelationships> {
  const flat = fromJsonApi(resource);

  const relationEntries = Object.entries(resource.relationships ?? ({} as TRelationships)).map(
    ([key, rel]) => [key, extractRelationshipIds(rel)]
  );

  const ids = relationEntries.map(([key, idOrIds]) => {
    const suffix = Array.isArray(idOrIds) ? "Ids" : "Id";
    return [`${key}${suffix}`, idOrIds];
  });

  return {
    ...flat,
    ...Object.fromEntries(ids),
  } as { id: string } & TAttributes & RelationshipIds<TRelationships>;
}
