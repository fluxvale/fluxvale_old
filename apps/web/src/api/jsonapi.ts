export interface JsonApiResource<TAttributes> {
  id: string;
  /** JSON:API resource type (e.g. "app", "category"). Present on wire resources. */
  type?: string;
  attributes: TAttributes;
  relationships?: Relationships;
}

export interface RelationshipData {
  id: string;
  type: string;
}

export interface Relationship {
  data: RelationshipData | RelationshipData[];
}

export type Relationships = Record<string, Relationship>;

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

function extractRelationshipIds(rel: Relationship): string | string[] | undefined {
  // Guard against null/undefined relationship data
  if (!rel.data) {
    return undefined;
  }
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
  TMapping extends RelationshipMapping,
>(
  resource: JsonApiResource<TAttributes> & { relationships?: TRelationships },
  mapping: TMapping
): { id: string } & TAttributes & Partial<Record<TMapping[keyof TMapping], string>> {
  const flat = fromJsonApi(resource);
  const relations = resource.relationships ?? ({} as TRelationships);
  const mappedIds: Record<string, string> = {};

  for (const [relName, fieldName] of Object.entries(mapping)) {
    const rel = relations[relName];
    if (rel) {
      const idOrIds = extractRelationshipIds(rel);
      // Only set if we got a valid ID (skip if relationship data is null)
      if (idOrIds !== undefined) {
        mappedIds[fieldName] = Array.isArray(idOrIds) ? idOrIds[0] : idOrIds;
      }
    }
  }

  return {
    ...flat,
    ...mappedIds,
  } as { id: string } & TAttributes & Partial<Record<TMapping[keyof TMapping], string>>;
}

/**
 * A lookup index for the `included` side of a JSON:API compound document,
 * keyed by `${type}:${id}`.
 */
export type IncludedIndex = Map<string, JsonApiResource<unknown>>;

/**
 * Build a lookup index from the `included` array of a JSON:API compound
 * document, keyed by `${type}:${id}`. Returns an empty index when `included`
 * is absent. Resources lacking a `type` are skipped defensively.
 *
 * @example
 * const index = buildIncludedIndex(response.included);
 * getIncluded<CategoryAttributes>(index, "category", "1");
 */
export function buildIncludedIndex(included?: JsonApiResource<unknown>[]): IncludedIndex {
  const index: IncludedIndex = new Map();
  if (!included) return index;
  for (const resource of included) {
    const type = resource.type;
    if (type) index.set(`${type}:${resource.id}`, resource);
  }
  return index;
}

/**
 * Resolve a single included resource by type and id, with its attributes
 * flattened (via {@link fromJsonApi}). Returns `undefined` when the resource
 * is not present in the index or `id` is falsy.
 */
export function getIncluded<TAttributes>(
  index: IncludedIndex,
  type: string,
  id: string | undefined
): ({ id: string } & TAttributes) | undefined {
  if (!id) return undefined;
  const resource = index.get(`${type}:${id}`);
  if (!resource) return undefined;
  return fromJsonApi(resource as JsonApiResource<TAttributes>);
}
