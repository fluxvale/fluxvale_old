---
name: review-postgresql
description: Deep code review skill for PostgreSQL schemas, migrations, queries, and database design. Checks for indexing, constraints, normalization, query performance, and migration safety. Provides specific fix suggestions.
when_to_use: Activate when reviewing Ecto migrations, SQL queries, or database schema changes. Called from quality-gate Step 9 when migration or schema files changed.
---

# PostgreSQL Code Review

This skill guides a focused, one-shot code review of PostgreSQL-related changes. It covers migrations, schema design, queries, indexing, and database security.

## When to Use

- When `priv/repo/migrations/**` files are in the PR diff
- When Ecto schema or query code changes
- When raw SQL or database configuration is modified

**Never use this skill for:** Application logic, infrastructure configs, or non-database code.

## Review Checklist

### Migrations

1. **Migration Structure**
   - Use `up` and `down` functions (reversible migrations)
   - Don't use `change` for complex migrations with irreversible operations
   - Use `Ecto.Migration` properly
   - Name migrations descriptively with timestamps
   ```elixir
   defmodule MyApp.Repo.Migrations.AddUsersTable do
     use Ecto.Migration

     def up do
       create table(:users, primary_key: false) do
         add :id, :uuid, null: false, primary_key: true
         add :email, :string, null: false
         timestamps()
       end
     end

     def down do
       drop table(:users)
     end
   end
   ```

2. **Table Design**
   - Use `primary_key: false` with custom UUID PKs
   - Choose appropriate column types
   - Use `null: false` for required fields
   - Add `timestamps()` for audit trails
   ```elixir
   create table(:users, primary_key: false) do
     add :id, :uuid, null: false, default: fragment("gen_random_uuid()"), primary_key: true
     add :email, :citext, null: false
     add :name, :string
     timestamps()
   end
   ```

3. **Indexes**
   - Add indexes on foreign keys
   - Add unique indexes for unique constraints
   - Add partial indexes for filtered queries
   - Name indexes descriptively
   - Don't over-index (writes become slower)
   ```elixir
   create unique_index(:users, [:email])
   create index(:posts, [:user_id])
   create index(:posts, [:status], where: "status = 'published'")
   ```

4. **Constraints**
   - Use foreign keys with `on_delete` behavior
   - Use check constraints for data integrity
   - Use unique constraints for business rules
   - Name constraints explicitly
   ```elixir
   add :user_id, references(:users, on_delete: :delete_all)
   create constraint(:products, :positive_price, check: "price > 0")
   ```

5. **Reversibility**
   - Ensure `down` function reverses `up` exactly
   - Use `drop_if_exists` for idempotent drops
   - Drop constraints before dropping tables
   - Don't use raw SQL that can't be reversed
   ```elixir
   def down do
     drop_if_exists index(:users, [:email])
     drop table(:users)
   end
   ```

### Schema Design

1. **Normalization**
   - Use 3rd normal form for transactional data
   - Denormalize intentionally for read performance
   - Use JSONB for semi-structured data
   - Don't store arrays of foreign keys
   ```elixir
   # GOOD — normalized
   schema "posts" do
     belongs_to :user, User
     has_many :comments, Comment
   end

   # BAD — denormalized array of IDs
   field :comment_ids, {:array, :integer}
   ```

2. **Data Types**
   - Use `uuid` for primary keys
   - Use `citext` for case-insensitive strings (email)
   - Use `decimal` for money (not float)
   - Use `jsonb` for JSON data (not `json`)
   - Use `timestamptz` for timestamps with timezone
   ```elixir
   add :price, :decimal, precision: 10, scale: 2
   add :metadata, :map  # Uses jsonb
   add :created_at, :utc_datetime_usec
   ```

3. **UUIDs vs Bigints**
   - Use UUIDs for distributed systems
   - Use bigints for single-node systems with high write throughput
   - Don't use auto-incrementing integers for exposed IDs
   - Use `gen_random_uuid()` for generation

4. **Soft Deletes**
   - Add `deleted_at` timestamp for soft deletes
   - Create partial index excluding deleted records
   - Filter deleted records in queries by default
   ```elixir
   add :deleted_at, :utc_datetime_usec
   create index(:users, [:deleted_at], where: "deleted_at IS NULL")
   ```

### Queries

1. **Ecto Queries**
   - Use query bindings to prevent SQL injection
   - Preload associations to avoid N+1
   - Use `select` to limit fields
   - Use `where` with parameterized values
   ```elixir
   # GOOD
   from u in User,
     where: u.email == ^email,
     preload: [:posts]

   # BAD
   Repo.query("SELECT * FROM users WHERE email = '#{email}'")
   ```

2. **N+1 Prevention**
   - Use `preload` for associations
   - Use `join` for filtering on associations
   - Use `exists` subqueries for checks
   - Use `Repo.preload` after fetching
   ```elixir
   # GOOD — single query with join
   from p in Post,
     join: u in assoc(p, :user),
     where: u.active == true,
     preload: [user: u]

   # BAD — N+1
   posts = Repo.all(Post)
   Enum.map(posts, fn p -> p.user.name end)
   ```

3. **Pagination**
   - Use `limit` and `offset` for pagination
   - Use keyset pagination for large datasets
   - Don't use `OFFSET` for large tables (scans all preceding rows)
   ```elixir
   # GOOD — keyset pagination
   from p in Post,
     where: p.inserted_at < ^cursor,
     order_by: [desc: p.inserted_at],
     limit: 20

   # BAD — offset pagination for large tables
   from p in Post,
     limit: 20,
     offset: 100000
   ```

4. **Aggregation**
   - Use `group_by` with aggregates
   - Use `having` for filtering aggregates
   - Use window functions for ranking
   - Use CTEs for complex queries
   ```elixir
   from p in Post,
     group_by: p.user_id,
     select: {p.user_id, count(p.id)}
   ```

### Performance

1. **Indexing Strategy**
   - Index columns used in `WHERE`, `JOIN`, `ORDER BY`
   - Use composite indexes for multi-column filters
   - Use `INCLUDE` for covering indexes
   - Monitor index usage with `pg_stat_user_indexes`
   ```sql
   CREATE INDEX idx_posts_user_status ON posts(user_id, status);
   CREATE INDEX idx_posts_title ON posts(title) INCLUDE (content);
   ```

2. **Query Plans**
   - Use `EXPLAIN ANALYZE` for slow queries
   - Check for sequential scans on large tables
   - Look for nested loop joins that should be hash joins
   - Verify index usage
   ```sql
   EXPLAIN ANALYZE
   SELECT * FROM posts
   WHERE user_id = 'uuid'
   ORDER BY inserted_at DESC;
   ```

3. **Vacuum & Maintenance**
   - Ensure auto-vacuum is enabled
   - Monitor table bloat
   - Reindex periodically
   - Update statistics with `ANALYZE`

4. **Connection Management**
   - Use connection pooling (PgBouncer)
   - Set appropriate pool sizes
   - Use prepared statements for repeated queries
   - Monitor connection counts

### Security

1. **Access Control**
   - Use separate database users per application
   - Grant minimal permissions (SELECT, INSERT, UPDATE, DELETE)
   - Don't use superuser for applications
   - Use Row Level Security (RLS) for multi-tenant apps
   ```sql
   CREATE POLICY tenant_isolation ON posts
     USING (tenant_id = current_setting('app.current_tenant')::uuid);
   ```

2. **Data Protection**
   - Encrypt sensitive columns with `pgcrypto`
   - Use SSL for connections
   - Don't store passwords in plain text
   - Hash sensitive data at application level
   ```elixir
   add :ssn, :binary  # Encrypted
   add :password_hash, :string  # Hashed, not plain text
   ```

3. **Audit Logging**
   - Enable `pgaudit` for compliance
   - Log DDL changes
   - Log sensitive data access
   - Use `log_statement` appropriately

### Migration Safety

1. **Zero-Downtime Migrations**
   - Add columns as nullable, then backfill
   - Create indexes concurrently
   - Use `IF NOT EXISTS` for idempotent operations
   - Don't drop columns that are still used
   ```elixir
   # Step 1: Add nullable column
   alter table(:users) do
     add :new_field, :string
   end

   # Step 2: Backfill data (separate migration or job)
   # Step 3: Add NOT NULL constraint (after backfill)
   ```

2. **Concurrent Index Creation**
   - Use `CONCURRENTLY` for index creation on large tables
   - Don't use `CONCURRENTLY` inside transactions
   - Handle unique index failures gracefully
   ```sql
   CREATE INDEX CONCURRENTLY idx_posts_title ON posts(title);
   ```

3. **Locking**
   - Be aware of table-level locks during migrations
   - Use `ALTER TABLE ... ADD COLUMN` (quick, only metadata)
   - Avoid `ALTER TABLE ... ALTER COLUMN` on large tables (rewrites table)
   - Schedule heavy migrations during maintenance windows

4. **Rollback Plan**
   - Test `down` migrations
   - Have a rollback plan for production
   - Backup before major migrations
   - Use feature flags for schema changes

### Testing

1. **Migration Tests**
   - Test migrations up and down
   - Test with realistic data volumes
   - Test in staging environment first
   - Use `mix ecto.migrate` and `mix ecto.rollback`

2. **Query Tests**
   - Test query performance with large datasets
   - Use `EXPLAIN` in tests for critical queries
   - Test edge cases (empty tables, null values)
   - Benchmark slow queries

3. **Data Integrity**
   - Test constraints with invalid data
   - Test foreign key behavior (on_delete)
   - Test unique constraints with duplicates
   - Test check constraints with boundary values

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: priv/repo/migrations/20240101_add_posts.exs
LINE: 12
ISSUE: Missing index on foreign key (user_id)
SEVERITY: high
FIX:
  # Before
  create table(:posts) do
    add :user_id, references(:users)
  end

  # After
  create table(:posts) do
    add :user_id, references(:users)
  end

  create index(:posts, [:user_id])
```

Severity levels:
- **critical**: SQL injection, missing foreign keys, exposed sensitive data
- **high**: Missing indexes on foreign keys, N+1 queries, table-level locks
- **medium**: Suboptimal data types, missing constraints, missing timestamps
- **low**: Missing comments, naming inconsistency, style issues

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when migration or schema files change:

```
Task: Review the following PostgreSQL diff using the review-postgresql skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this migration
```
