import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";

/**
 * The migration's policies are asserted, not just written.
 *
 * This proves the policies are **declared** — that the table carries a user
 * id column, that Row Level Security is on, and that all four operations are
 * scoped to `auth.uid()`. It does not prove they are **enforced**: that is
 * verified by the server refusing a cross-user request, which needs a live
 * project (AD-16).
 */
const MIGRATION_PATH = new URL(
  "../supabase/migrations/20261130000000_cloud_account_notes.sql",
  import.meta.url,
);

const sql = await Deno.readTextFile(MIGRATION_PATH);

Deno.test("the remote table carries a user id column", () => {
  assertStringIncludes(sql, "user_id");
  assertStringIncludes(sql, "auth.uid()");
});

Deno.test("Row Level Security is enabled and forced", () => {
  // `force` applies the policies to the table owner as well, so a mistake
  // in a grant cannot bypass them.
  assertStringIncludes(
    sql,
    "alter table public.notes enable row level security;",
  );
  assertStringIncludes(
    sql,
    "alter table public.notes force row level security;",
  );
});

Deno.test("there is a policy for each of the four operations", () => {
  const policies = sql.match(/create policy/g) ?? [];
  assertEquals(policies.length, 4);

  assertStringIncludes(sql, "for select");
  assertStringIncludes(sql, "for insert");
  assertStringIncludes(sql, "for update");
  assertStringIncludes(sql, "for delete");
});

Deno.test("every policy is scoped to the authenticated role", () => {
  const scoped = sql.match(/to authenticated/g) ?? [];
  assertEquals(scoped.length, 4);
});

Deno.test("every policy keys on the caller's own user id", () => {
  // Five occurrences: the select's `using`, the insert's `with check`, the
  // update's `using` *and* `with check`, and the delete's `using`.
  const scoped = sql.match(/\(select auth\.uid\(\)\) = user_id/g) ?? [];
  assertEquals(scoped.length, 5);
});

Deno.test("the insert and update policies refuse a cross-user write", () => {
  // `with check` is what refuses the write. Without it, a user could send
  // someone else's `user_id` and the row would be accepted.
  const checks =
    sql.match(/with check \(\(select auth\.uid\(\)\) = user_id\)/g) ?? [];
  assertEquals(checks.length, 2);
});

Deno.test("the anon role gets nothing", () => {
  assertStringIncludes(sql, "revoke all on public.notes from anon;");
});

Deno.test("the note id is the device id, stored verbatim", () => {
  // The server never mints a competing id (AD-11).
  assertStringIncludes(sql, "id                 uuid        primary key");
  assert(!sql.includes("gen_random_uuid()"), "the server mints no id");
});

Deno.test("the remote timestamp is stamped by the server", () => {
  // The device's own clock is never used for conflict detection; two
  // server-stamped values are compared (AD-9).
  assertStringIncludes(
    sql,
    "updated_at         timestamptz not null default now()",
  );
});

Deno.test("the idempotency key is unique per user", () => {
  // A retried upsert cannot duplicate its effect (AD-10).
  assertStringIncludes(sql, "idempotency_key");
  assertStringIncludes(sql, "notes_user_idempotency_key_idx");
  assertStringIncludes(sql, "unique index");
});

Deno.test("the tombstone keeps its column", () => {
  // A deleted note keeps its row so the deletion propagates and a later
  // pull does not resurrect it (AD-27).
  assertStringIncludes(sql, "deleted_at");
});

Deno.test("no genuine secret is in the migration", () => {
  assert(!sql.includes("service_role"), "no service-role key");
  assert(!sql.includes("eyJ"), "no key-shaped literal");
});
