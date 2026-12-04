-- Mindspace — the remote note mirror.
--
-- The cloud account epic owns this table and its policies (AD-5, AD-16).
-- The note id is the device-generated UUIDv7 and is stored verbatim; the
-- server never generates a competing id (AD-11). The proxy never mints,
-- assigns or echoes a domain entity id (AD-30).

create extension if not exists "pgcrypto";

-- The remote note mirror.
create table if not exists public.notes (
  -- The device-generated UUIDv7. Stored verbatim; the server never mints
  -- a competing id (AD-11).
  id                 uuid        primary key,

  -- The owning user. Every remote table carries a user id column with an
  -- RLS policy restricting select/insert/update/delete to that user's rows
  -- (AD-16).
  user_id            uuid        not null default auth.uid()
                                     references auth.users(id) on delete cascade,

  title              text        not null default '',
  body               text        not null default '',
  category_id        uuid        null,

  -- The tag labels, as a jsonb array of strings. The client sends the
  -- labels; the server never resolves them.
  tags               jsonb       not null default '[]'::jsonb,

  is_favourite       boolean     not null default false,
  is_pinned          boolean     not null default false,
  is_archived        boolean     not null default false,
  was_captured_by_voice boolean  not null default false,

  -- The idempotency key of the outbox entry that produced this row. The
  -- drain writes are keyed on it, so a retried drain cannot duplicate its
  -- effect (AD-10).
  idempotency_key    uuid        null,

  -- The tombstone timestamp. A deleted note keeps its row so the deletion
  -- propagates and a later pull does not resurrect it (AD-4, AD-27).
  deleted_at         timestamptz null,

  -- The server-stamped timestamp. The device's own clock is never used for
  -- conflict detection; two server-stamped values are compared (AD-9).
  updated_at         timestamptz not null default now(),

  created_at         timestamptz not null default now()
);

-- The pull reads the owner's rows ordered by the server stamp.
create index if not exists notes_user_updated_at_idx
  on public.notes (user_id, updated_at desc);

-- The idempotency key is unique per user, so a retried upsert cannot
-- duplicate its effect (AD-10).
create unique index if not exists notes_user_idempotency_key_idx
  on public.notes (user_id, idempotency_key)
  where idempotency_key is not null;

-- ---------------------------------------------------------------------
-- Row Level Security (AD-16).
--
-- Every policy is scoped to `auth.uid()`. The server refuses a cross-user
-- request; the client never hides one.
-- ---------------------------------------------------------------------

alter table public.notes enable row level security;
alter table public.notes force row level security;

-- SELECT: a user sees only their own notes.
create policy "notes_select_own"
  on public.notes for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- INSERT: a user may insert only a row owned by them. `with check` is what
-- refuses a cross-user insert — the row is rejected by the server.
create policy "notes_insert_own"
  on public.notes for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

-- UPDATE: a user may update only their own rows, and may not move a row to
-- another owner. Both the `using` and the `with check` clauses are needed:
-- `using` restricts which rows are updatable, `with check` refuses a write
-- that would change the owner.
create policy "notes_update_own"
  on public.notes for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- DELETE: a user may delete only their own rows.
create policy "notes_delete_own"
  on public.notes for delete
  to authenticated
  using ((select auth.uid()) = user_id);

-- The anon role gets nothing. The client authenticates with the anon key
-- and the session's JWT, and the JWT's `authenticated` role is what the
-- policies above are scoped to.
revoke all on public.notes from anon;
