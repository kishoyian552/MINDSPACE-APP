# Mindspace — the server-side proxy

One deployable on the Supabase project's edge runtime. It owns the routing,
the auth forwarding, the request-logging policy and the error shape. The AI
and voice epics each own **only their adapter inside it**.

This is not part of the Flutter app. It is a separate deployable, reached
over TLS, and the app holds only its base URL — from `--dart-define`.

## The route table

Every route names a method, a path, its request shape and its timeout. The
paths are published here; the **response bodies** belong to the adapter
epics.

| name | method | path | request | timeout | now |
|---|---|---|---|---|---|
| `ai.summarize` | POST | `/v1/ai/summarize` | JSON | 30 s | 501 |
| `ai.extractTasks` | POST | `/v1/ai/tasks` | JSON | 30 s | 501 |
| `ai.extractKeyInfo` | POST | `/v1/ai/key-info` | JSON | 30 s | 501 |
| `ai.proposeTags` | POST | `/v1/ai/tags` | JSON | 30 s | 501 |
| `ai.semanticSearch` | POST | `/v1/ai/search` | JSON | 30 s | 501 |
| `speech.transcribe` | POST | `/v1/speech/transcribe` | **multipart** | 60 s | 501 |

The full URL is `{SUPABASE_URL}/functions/v1/mindspace-proxy` plus the path.

The `/v1` prefix is the version boundary for the proxy contract. A future
`/v2` is possible without breaking the adapters built against `/v1`.

## The error envelope

Every route, every failure, one shape:

```json
{ "error": { "code": "<string>", "message": "<string>", "retryable": <bool> } }
```

| code | status | retryable |
|---|---|---|
| `NOT_IMPLEMENTED` | 501 | false |
| `UNAUTHORIZED` | 401 | false |
| `FORBIDDEN` | 403 | false |
| `NOT_FOUND` | 404 | false |
| `METHOD_NOT_ALLOWED` | 405 | false |
| `INVALID_REQUEST` | 400 | false |
| `PAYLOAD_TOO_LARGE` | 413 | false |
| `PROVIDER_UNAVAILABLE` | 502 | true |
| `PROVIDER_TIMEOUT` | 504 | true |
| `INTERNAL` | 500 | true |

A stub route returns this envelope with `code` set to `NOT_IMPLEMENTED` and
`retryable` false. **It never returns HTTP 200** — a 200 with a body that
could be read as a provider result would let a caller render an empty
summary as if the provider had answered.

The client treats `NOT_IMPLEMENTED` as a typed `AiProviderException` or
`SpeechProviderException` (AD-18), and never renders a proposal from a
non-200 response.

## The auth mode

Every route verifies the caller's Supabase JWT **before dispatch**. The
caller sends its access token:

```
Authorization: Bearer <the session's access token>
```

The verification uses `getClaims`, which checks the signature against the
project's cached JWKS — no network round trip. A project on the legacy
HS256 shared secret has no JWKS, and the code falls back to `getUser(token)`,
which costs one round trip and verifies the same token. **Which applies
depends on the project's signing mode — check it when the project exists.**

The caller's id is `auth.uid()`, the same value the remote table's RLS
policies compare against.

The platform's own `verify_jwt = true` is left on as a second gate. The
in-code check is the one AD-7 requires to be visible and testable.

## The logging policy

The host logs **the route, the method, the status and the duration — and
nothing else**. A request body, a response body and the Authorization header
are never read by the logger, so there is no path by which a note body, an
auth token or a transcript could reach the log. That holds for JSON routes
and for multipart audio routes alike, because the guarantee is structural:
the logger is handed the request but never touches its body.

## The provider keys

Provider keys live in the deployment environment and **never in the
repository** (AD-24). They are set with:

```bash
supabase secrets set AI_PROVIDER_API_KEY=...
supabase secrets set SPEECH_PROVIDER_API_KEY=...
```

A secret name **cannot start with `SUPABASE_`** — the platform reserves that
prefix and injects `SUPABASE_URL`, `SUPABASE_ANON_KEY` and
`SUPABASE_SERVICE_ROLE_KEY` itself.

The service-role key never enters the app or this repository. The proxy uses
the anon key plus the caller's own JWT.

## Ids

No route returns an id the client will persist as a domain entity's
identity. A route that operates on a client-owned entity takes the
client-supplied note id as an opaque value and echoes it back unchanged if
the response needs it. The proxy mints no domain ids (AD-30). Any id the
proxy generates for its own use is namespaced so it can never collide with a
UUIDv7.

## The remote table

`supabase/migrations/20261130000000_cloud_account_notes.sql` creates
`public.notes` and its Row Level Security policies. The columns are
snake_case; the note id is the device-generated UUIDv7 and is stored
verbatim; the timestamp is stamped by the database server, never by the
device.

The policies are scoped to `auth.uid()`. A cross-user read returns no rows
and a cross-user write is refused by the server — the client never hides
one.

## Deploying

```bash
supabase login
supabase link --project-ref <the project's ref>
supabase db push                       # applies the migration
supabase functions deploy mindspace-proxy
```

`supabase start` is **not** used — it needs Docker, and this project's
build loop runs one thing at a time on an 8 GB host.

## The tests

```bash
cd functions/mindspace-proxy && deno test --allow-env --allow-net --allow-read
cd ../tests && deno test --allow-env --allow-net --allow-read
```

They need no Supabase project, no Docker and no background server. The
logging test is the proof of the AD-7 guarantee: it installs a request whose
body carries a marker and asserts the marker is absent from the log.
