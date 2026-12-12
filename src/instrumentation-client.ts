import posthog, { type CaptureResult } from "posthog-js";

/**
 * PostHog web analytics (pageviews, page leaves, clicks).
 * Next.js runs this file once in the browser, before the app hydrates.
 *
 * Privacy choices (many members are minors):
 * - No identify(): every visitor stays anonymous, no person profiles.
 * - No session recording.
 * - Text inside clicked elements is masked, so usernames and post titles
 *   are not sent with click events.
 * - URL fragments and auth-style query params are stripped before sending.
 */

const token = process.env.NEXT_PUBLIC_POSTHOG_PROJECT_TOKEN;
const host = process.env.NEXT_PUBLIC_POSTHOG_HOST;

const SENSITIVE_PARAMS = ["code", "token", "token_hash", "access_token", "refresh_token", "type"];
const URL_PROPS = [
  "$current_url",
  "$referrer",
  "$initial_current_url",
  "$initial_referrer",
  "$session_entry_url",
  "$session_entry_referrer",
  "$prev_pageview_url",
];

function cleanUrl(value: unknown): unknown {
  if (typeof value !== "string" || !/^https?:\/\//.test(value)) return value;
  try {
    const url = new URL(value);
    url.hash = "";
    for (const key of SENSITIVE_PARAMS) url.searchParams.delete(key);
    return url.toString();
  } catch {
    return value;
  }
}

function cleanEvent(event: CaptureResult | null): CaptureResult | null {
  if (!event) return event;
  for (const bag of [event.properties, event.$set, event.$set_once]) {
    if (!bag) continue;
    for (const key of URL_PROPS) {
      if (key in bag) bag[key] = cleanUrl(bag[key]);
    }
  }
  return event;
}

if (token && host) {
  posthog.init(token, {
    api_host: host,
    defaults: "2026-08-30",
    person_profiles: "identified_only",
    disable_session_recording: true,
    mask_all_text: true,
    before_send: cleanEvent,
  });
} else if (process.env.NODE_ENV !== "production") {
  const missing = !token ? "NEXT_PUBLIC_POSTHOG_PROJECT_TOKEN" : "NEXT_PUBLIC_POSTHOG_HOST";
  throw new Error(
    `${missing} variable required by PostHog is missing or un-configured, this causes events to be silently missed. This error stops appearing once ${missing} is configured`,
  );
}
