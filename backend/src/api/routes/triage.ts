import type { APIGatewayProxyEventV2 } from "aws-lambda";
import { authenticateAdmin } from "../../lib/adminAuth";
import { decodeReportId } from "../../lib/moderation";
import { TRIAGE_GUIDELINES } from "../../lib/moderationAi";
import {
  applyTriageJudgment,
  buildChatTriagePrompt,
  listUntriagedReports,
  parseTriageJudgment,
  TRIAGE_OUTPUT_FORMAT,
  TRIAGE_UNTRUSTED_DATA_NOTICE,
  triageBotReportViews,
  triageReportViews,
} from "../../lib/moderationTriage";
import { parseJsonObject } from "../../lib/request";
import { badRequest, notFound, ok } from "../../lib/response";
import {
  authenticateTriageBot,
  createTriageBotToken,
  revokeTriageBotToken,
} from "../../lib/triageBot";
import { adminSettings, pageLimit } from "./admin";

/**
 * Report triage with Muse (moderationTriage.ts).
 *
 * `/triage-bot/...` is the bearer-token API the owner's scheduled Muse task
 * calls (no CORS). `/admin/triage/...` is the admin page: the token, and the
 * prompt for a Muse chat.
 */

// --- Triage bot ---------------------------------------------------------------

/** GET /triage-bot/reports?limit= */
export async function listTriageBotReports(event: APIGatewayProxyEventV2) {
  await authenticateTriageBot(event);
  const limit = pageLimit(event.queryStringParameters?.limit);
  const reports = triageBotReportViews(
    await triageReportViews(await listUntriagedReports(limit)));
  return ok({
    guidelines: TRIAGE_GUIDELINES,
    untrustedData: TRIAGE_UNTRUSTED_DATA_NOTICE,
    outputFormat: TRIAGE_OUTPUT_FORMAT,
    reports,
  });
}

/** POST /triage-bot/reports/{reportId}/triage  body: {severity, category, recommendedAction, rationale} */
export async function submitTriageBotJudgment(event: APIGatewayProxyEventV2, reportId: string) {
  await authenticateTriageBot(event);
  const key = decodeReportId(reportId);
  if (!key) notFound("通報が見つかりません");
  const body = parseJsonObject(event.body);
  const judgment = parseTriageJudgment(body);
  if (!judgment || (body.reportId !== undefined && body.reportId !== reportId)) {
    badRequest(
      "severity・category・recommendedActionは決まった値、rationaleは1〜300文字で指定してください",
      "INVALID_TRIAGE",
    );
  }
  const { autoHidden } = await applyTriageJudgment(key, judgment, "subscription");
  return ok({ ok: true, autoHidden });
}

// --- Admin page ---------------------------------------------------------------

/** POST /admin/triage/token — creates or replaces the bot token (shown only here). */
export async function createAdminTriageToken(event: APIGatewayProxyEventV2) {
  const admin = await authenticateAdmin(event);
  const { token, createdAt } = await createTriageBotToken(admin.email);
  return ok({ token, createdAt, settings: await adminSettings() });
}

/** POST /admin/triage/token/revoke */
export async function revokeAdminTriageToken(event: APIGatewayProxyEventV2) {
  const admin = await authenticateAdmin(event);
  await revokeTriageBotToken(admin.email);
  return ok({ ok: true, settings: await adminSettings() });
}

/** GET /admin/triage/prompt?limit= — the prompt to paste into a Muse chat. */
export async function getAdminTriagePrompt(event: APIGatewayProxyEventV2) {
  await authenticateAdmin(event);
  const limit = pageLimit(event.queryStringParameters?.limit);
  const views = await triageReportViews(await listUntriagedReports(limit));
  return ok({
    prompt: buildChatTriagePrompt(views),
    reportCount: views.length,
    reportIds: views.map((view) => view.reportId),
  });
}
