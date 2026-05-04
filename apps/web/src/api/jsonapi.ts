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

export type RelationshipMapping = Record<string, string>;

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
 *
 * With explicit mapping:
 * withRelationships(resource, { company: "companyId" });
 * // { id: "1", name: "John", companyId: "2" }
 */
export function withRelationships<
  TAttributes,
  TRelationships extends Relationships,
  TMapping extends RelationshipMapping = RelationshipMapping,
>(
  resource: JsonApiResource<TAttributes> & { relationships?: TRelationships },
  mapping?: TMapping
): { id: string } & TAttributes &
  (TMapping extends undefined
    ? RelationshipIds<TRelationships>
    : Partial<Record<TMapping[keyof TMapping], string>>) {
  const flat = fromJsonApi(resource);

  const relations = resource.relationships ?? ({} as TRelationships);

  // If mapping is provided, use it to extract specific relationships with custom field names
  if (mapping) {
    const mappedIds: Record<string, string> = {};
    for (const [relName, fieldName] of Object.entries(mapping)) {
      const rel = relations[relName];
      if (rel) {
        const idOrIds = extractRelationshipIds(rel);
        // Only take first element for single relationships
        mappedIds[fieldName] = Array.isArray(idOrIds) ? idOrIds[0] : idOrIds;
      }
    }
    return {
      ...flat,
      ...mappedIds,
    } as { id: string } & TAttributes &
      (TMapping extends undefined
        ? RelationshipIds<TRelationships>
        : Partial<Record<TMapping[keyof TMapping], string>>);
  }

  // Default behavior: auto-extract all relationships with *Id suffix
  const relationEntries = Object.entries(relations).map(([key, rel]) => [
    key,
    extractRelationshipIds(rel),
  ]);

  const ids = relationEntries.map(([key, idOrIds]) => {
    const suffix = Array.isArray(idOrIds) ? "Ids" : "Id";
    return [`${key}${suffix}`, idOrIds];
  });

  return {
    ...flat,
    ...Object.fromEntries(ids),
  } as { id: string } & TAttributes &
    (TMapping extends undefined
      ? RelationshipIds<TRelationships>
      : Partial<Record<TMapping[keyof TMapping], string>>);
}
