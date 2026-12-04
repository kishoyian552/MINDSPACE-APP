import { createClient } from 'npm:@supabase/supabase-js@2';

/** Who is calling. */
export interface Caller {
  /** The caller's user id — the same value `auth.uid()` returns, and the
   * value the remote table's RLS policies key on (AD-16). */
  userId: string;
  /** The caller's address, when the token carries one. */
  email?: string;
}

/** The result of verifying a caller. */
export type AuthResult =
  | { ok: true; caller: Caller }
  | { ok: false };

/**
 * Verifies the caller's Supabase JWT (AD-7).
 *
 * Every route calls this before it dispatches. The platform's own
 * `verify_jwt = true` is left on as a second gate, but the check that
 * satisfies AD-7 is this one: it is visible here, it is testable, and it
 * does not depend on a configuration file staying correct.
 *
 * `getClaims` verifies the signature against the project's cached JWKS, so
 * it costs no network round trip — which is what an edge function wants.
 */
export async function verifyCaller(req: Request): Promise<AuthResult> {
  const header = req.headers.get('authorization');
  if (!header?.startsWith('Bearer ')) {
    return { ok: false };
  }
  const token = header.slice('Bearer '.length).trim();
  if (!token) {
    return { ok: false };
  }

  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_ANON_KEY');
  if (!url || !key) {
    return { ok: false };
  }

  const supabase = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    // A project using the legacy HS256 shared secret has no JWKS, and
    // `getClaims` returns no keys for it. In that case `getUser(token)` is
    // the fallback: it costs one round trip to the auth server, and it
    // verifies the same token. Which applies depends on the project's
    // signing mode, so both are handled here.
    const { data, error } = await supabase.auth.getClaims(token);
    if (!error && data?.claims?.sub) {
      return {
        ok: true,
        caller: {
          userId: data.claims.sub,
          email: data.claims.email as string | undefined,
        },
      };
    }

    const { data: userData, error: userError } = await supabase.auth.getUser(
      token,
    );
    if (!userError && userData?.user?.id) {
      return {
        ok: true,
        caller: {
          userId: userData.user.id,
          email: userData.user.email,
        },
      };
    }
  } catch {
    // A network failure or a malformed token. The caller is not verified.
    return { ok: false };
  }

  return { ok: false };
}
