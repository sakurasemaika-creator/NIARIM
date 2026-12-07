import { afterEach, describe, expect, it, vi } from "vitest";
import { moderationConfig } from "../src/lib/moderation";
import { resendMailSender, resendSender, SERVICE_MAIL_HEADERS } from "../src/lib/moderationNotify";

// The site's Email Worker stores mail sent to support@ and contact@ for the
// admin page, but skips the mail this backend sends itself (report notices
// to support@, notices to authors) by this header.
describe("service mail origin header", () => {
  afterEach(() => vi.restoreAllMocks());

  function captureResend() {
    const bodies: Record<string, unknown>[] = [];
    vi.spyOn(globalThis, "fetch").mockImplementation(async (_url, init) => {
      bodies.push(JSON.parse(String(init?.body)));
      return new Response("{}", { status: 200 });
    });
    return bodies;
  }

  it("marks report notices and author notices as service mail", async () => {
    const bodies = captureResend();
    const config = { ...moderationConfig(), notifyTo: "admin@example.com" };
    expect(await resendSender("re_test", config)({ subject: "通報", text: "本文" })).toBe(true);
    expect(await resendMailSender("re_test", config)({ to: "author@example.com", subject: "お知らせ", text: "本文" }))
      .toBe(true);
    expect(bodies).toHaveLength(2);
    for (const body of bodies) {
      expect(body.headers).toEqual({ "X-Niarim-Origin": "moderation-notice" });
    }
    expect(SERVICE_MAIL_HEADERS).toEqual({ "X-Niarim-Origin": "moderation-notice" });
  });
});
