import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { describe, expect, it } from "vitest";
import { handler } from "../src/api/handler";

/**
 * Authorization matrix, unauthenticated row (BOLA/BFLA guard).
 *
 * Every protected route registered in handler.ts is called with no
 * credentials at all. None of them may succeed (2xx) or crash (5xx):
 * each must stop at an authentication/authorization/validation boundary.
 * The route list is parsed from handler.ts so a newly added protected
 * route is covered automatically instead of relying on a hand-kept list.
 *
 * Public reads (GET /works/latest, /ranking/*, /users/{id}/works, ...)
 * are intentionally excluded; they are covered by the visibility tests.
 * Authenticated cross-user (A vs B) cases live in the per-feature tests
 * (bookmarks, works update, moderation, coin redemption, ...).
 */

const handlerSource = readFileSync(
  resolve(__dirname, "../src/api/handler.ts"),
  "utf8",
);

interface RouteSpec {
  method: string;
  path: string;
}

const routes: RouteSpec[] = [
  ...handlerSource.matchAll(/route\("([A-Z]+)",\s*"([^"]+)"/g),
].map((match) => ({ method: match[1], path: match[2] }));

function isProtected(route: RouteSpec): boolean {
  if (route.path.startsWith("/me/") || route.path === "/me") return true;
  if (route.path.startsWith("/admin/")) return true;
  if (route.path.startsWith("/triage-bot/")) return true;
  // Every state-changing route requires authentication (or a signed /
  // shared-secret proof, e.g. AdMob SSV and inquiry ingest).
  return route.method !== "GET";
}

const protectedRoutes = routes.filter(isProtected);

function event(method: string, path: string): APIGatewayProxyEventV2 {
  const concrete = path.replace(/\{[^}]+\}/g, "matrix-probe-id");
  return {
    version: "2.0",
    routeKey: "$default",
    rawPath: concrete,
    rawQueryString: "",
    headers: {},
    requestContext: {
      accountId: "anonymous",
      apiId: "test",
      domainName: "example.test",
      domainPrefix: "example",
      http: {
        method,
        path: concrete,
        protocol: "HTTP/1.1",
        sourceIp: "127.0.0.1",
        userAgent: "authorization-matrix-test",
      },
      requestId: "authorization-matrix-test",
      routeKey: "$default",
      stage: "$default",
      time: "01/Jan/2026:00:00:00 +0000",
      timeEpoch: 0,
    },
    body: method === "GET" ? undefined : "{}",
    isBase64Encoded: false,
  } as APIGatewayProxyEventV2;
}

describe("authorization matrix: unauthenticated caller", () => {
  it("finds the protected route surface in handler.ts", () => {
    // Sanity: the parser must actually see the router, otherwise the
    // matrix below would pass vacuously.
    expect(routes.length).toBeGreaterThan(80);
    expect(protectedRoutes.length).toBeGreaterThan(60);
    expect(
      protectedRoutes.some(
        (r) => r.method === "GET" && r.path === "/admin/reports",
      ),
    ).toBe(true);
    expect(
      protectedRoutes.some(
        (r) => r.method === "POST" && r.path === "/me/rewards/redeem",
      ),
    ).toBe(true);
  });

  it.each(protectedRoutes.map((r) => [`${r.method} ${r.path}`, r] as const))(
    "%s rejects an unauthenticated request without 2xx/5xx",
    async (_label, route) => {
      const result = await handler(event(route.method, route.path));
      expect(result.statusCode).toBeGreaterThanOrEqual(400);
      expect(result.statusCode).toBeLessThan(500);
    },
  );
});
