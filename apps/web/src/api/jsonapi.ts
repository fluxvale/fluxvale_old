/**
 * JSON:API transformation helpers
 * Converts JSON:API formatted responses to flat JavaScript objects
 */

/**
 * Flattens a JSON:API resource into a plain object.
 * Merges `id` and `attributes` at the top level.
 */
export function fromJsonApi<T extends { id: string; attributes: Record<string, any> }>(
  resource: T
): { id: string } & T["attributes"] {
  return {
    id: resource.id,
    ...resource.attributes,
  };
}

/**
 * Flattens a JSON:API resource including relationships.
 * Converts relationships to `*Id` or `*Ids` fields.
 */
export function withRelationships<
  T extends { id: string; attributes: any; relationships?: any }
>(resource: T): { id: string } & T["attributes"] & Record<string, any> {
  const flat = fromJsonApi(resource);

  const relations = Object.entries(resource.relationships || {}).map(
    ([key, val]: [string, any]) => {
      const ids = Array.isArray(val.data)
        ? val.data.map((d: any) => d.id)
        : val.data?.id;
      return [`${key}Id${Array.isArray(ids) ? "s" : ""}`, ids];
    }
  );

  return {
    ...flat,
    ...Object.fromEntries(relations),
  };
}
