/**
 * JSON:API transformation helpers
 * Converts JSON:API formatted responses to flat JavaScript objects
 */

/** A JSON:API resource with id and attributes */
export interface JsonApiResource<TAttributes> {
  id: string;
  attributes: TAttributes;
}

/** Relationship data entry */
export interface RelationshipData {
  id: string;
  type: string;
}

/** A JSON:API relationship */
export interface Relationship {
  data: RelationshipData | RelationshipData[];
}

/** Map of relationships */
export type Relationships = Record<string, Relationship>;

/**
 * Type helper to convert relationship keys to ID field names.
 * e.g., { company: ... } becomes { companyId: string }
 */
export type RelationshipIds<TRelationships extends Relationships> = {
  [K in keyof TRelationships as `${K & string}Id`]: string | string[];
};

/**
 * Flattens a JSON:API resource into a plain object.
 * Merges `id` and `attributes` at the top level.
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

/**
 * Extracts relationship IDs from a relationship object.
 */
function extractRelationshipIds(rel: Relationship): string | string[] {
  if (Array.isArray(rel.data)) {
    return rel.data.map((d) => d.id);
  }
  return rel.data.id;
}

/**
 * Flattens a JSON:API resource including relationships.
 * Converts relationships to `*Id` fields.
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
