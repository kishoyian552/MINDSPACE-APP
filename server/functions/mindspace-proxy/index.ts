import { verifyCaller } from './auth.ts';
import { ErrorCode, errorEnvelope } from './envelope.ts';
import { logAndReturn } from './logging.ts';
import { matchRoute, pathExists } from './routes.ts';

/**
 * The proxy's single entry point (AD-24).
 *
 * One deployable, one route table, one error envelope, one logging policy.
 * The AI and voice epics each own only their adapter file inside this
 * function — they replace a stub and add a route, and they touch neither the
 * auth, nor the envelope, nor the logging.
 *
 * The order of the checks is the contract:
 *   1. the route is matched — an unknown path is an envelope, not a 404
 *      page and not a stack trace;
 *   2. the caller's JWT is verified — before dispatch, on every route;
 *   3. the handler runs.
 */
Deno.serve(async (req: Request) => {
  const startedAt = Date.now();
  const url = new URL(req.url);
  const method = req.method.toUpperCase();

  const route = matchRoute(method, url.pathname);
  if (!route) {
    // A path that exists under another method is a different failure from a
    // path that does not exist at all, and the client can act on each.
    const response = pathExists(url.pathname)
      ? errorEnvelope(
        ErrorCode.METHOD_NOT_ALLOWED,
        'That method is not allowed on this route.',
      )
      : errorEnvelope(ErrorCode.NOT_FOUND, 'No such route.');
    return logAndReturn('unknown', method, response, startedAt);
  }

  // The JWT is verified BEFORE dispatch, on every route (AD-7, AD-24).
  const auth = await verifyCaller(req);
  if (!auth.ok) {
    const response = errorEnvelope(
      ErrorCode.UNAUTHORIZED,
      'A valid session is required.',
    );
    return logAndReturn(route.name, method, response, startedAt);
  }

  try {
    const response = await route.handler(req, { caller: auth.caller });
    return logAndReturn(route.name, method, response, startedAt);
  } catch {
    // A provider failure is a typed envelope, never a 500 with a stack
    // trace — and the failure's detail never reaches the log.
    const response = errorEnvelope(
      ErrorCode.PROVIDER_UNAVAILABLE,
      'The provider did not answer.',
    );
    return logAndReturn(route.name, method, response, startedAt);
  }
});
