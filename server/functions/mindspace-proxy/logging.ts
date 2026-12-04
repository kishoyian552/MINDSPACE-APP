/**
 * The host's logging policy (AD-7, AD-17).
 *
 * The host logs the route name, the status and the duration — and nothing
 * else. A request body, a response body and the Authorization header are
 * never read here, so there is no path by which a note body, an auth token
 * or a transcript could reach the log. That holds for JSON routes and for
 * multipart audio routes alike, because the guarantee is structural: this
 * function is handed the request but never touches its body.
 */
export function logAndReturn(
  route: string,
  method: string,
  response: Response,
  startedAt: number,
): Response {
  const durationMs = Date.now() - startedAt;

  // Exactly three fields. Nothing else is logged, ever.
  console.log(
    JSON.stringify({
      route,
      method,
      status: response.status,
      durationMs,
    }),
  );

  return response;
}
