/** Account notices, sent through Resend. Plain text, English only. */

/** Contents of the RESEND secret. */
export interface ResendConfig {
  /** API key (re_...), "sending access" is enough. */
  apiKey?: string;
  /** Sender on a domain verified in Resend, e.g. "Habitt <hello@example.com>". */
  from?: string;
}

/** The contact address in privacy.md. */
const REPLY_TO = "ibrsboy32@proton.me";

export type Notice =
  /** Syncing without Plus stops on `date`. */
  | { kind: "freeEnds"; date: Date }
  /** Syncing stopped, data is deleted on `date`. `hadPlus`: it ran out. */
  | { kind: "ended"; date: Date; hadPlus: boolean }
  /** Again, closer to the deletion. */
  | { kind: "deletion"; date: Date; hadPlus: boolean }
  /** A trial or subscription renews on `date`. */
  | { kind: "renews"; date: Date; trial: boolean };

/** `key` stays the same when the same notice is tried again. */
export type SendEmail = (to: string, notice: Notice, key: string) => Promise<void>;

const day = (date: Date) =>
  date.toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric", timeZone: "Europe/Rome" });

const LOCAL_STAYS =
  "The habits on your phone stay where they are, and backup to Google Drive, iCloud or a file stays free.";
const GOODBYE = "Questions? Just reply to this email.\n\nHabitt";

export function textOf(notice: Notice): { subject: string; text: string } {
  const date = day(notice.date);
  const paragraphs = (...lines: string[]) => ["Hi,", ...lines, GOODBYE].join("\n\n");
  switch (notice.kind) {
    case "freeEnds":
      return {
        subject: `Habitt Sync becomes part of Habitt Plus on ${date}`,
        text: paragraphs(
          `Real-time sync costs money to run, so from ${date} Habitt Sync needs Habitt Plus. To keep syncing, update Habitt and get Habitt Plus in the app.`,
          `If you don't, syncing stops. ${LOCAL_STAYS}`,
        ),
      };
    case "ended":
      return {
        subject: "Habitt Sync is paused",
        text: paragraphs(
          notice.hadPlus
            ? "Your Habitt Plus has ended, so your devices no longer sync."
            : "Habitt Sync is now part of Habitt Plus, so your devices no longer sync.",
          `We keep your synced data on our servers until ${date} and then delete it. Get Habitt Plus in the app before that and syncing continues where it stopped.`,
          LOCAL_STAYS,
        ),
      };
    case "deletion":
      return {
        subject: `Your synced Habitt data will be deleted on ${date}`,
        text: paragraphs(
          `Habitt Sync is paused because you don't have Habitt Plus. We delete your synced data from our servers on ${date}. To keep it, get Habitt Plus in the app before then.`,
          LOCAL_STAYS,
        ),
      };
    case "renews":
      return {
        subject: notice.trial
          ? `Your Habitt Plus trial ends on ${date}`
          : `Your Habitt Plus renews on ${date}`,
        text: paragraphs(
          notice.trial
            ? `Your free trial of Habitt Plus ends on ${date}. After that your subscription starts and the store charges you.`
            : `Your Habitt Plus subscription renews on ${date} and the store charges you for the next period.`,
          "You don't have to do anything to keep it. If you don't want it, cancel at least 24 hours before:",
          "App Store: https://apps.apple.com/account/subscriptions\nGoogle Play: https://play.google.com/store/account/subscriptions",
        ),
      };
  }
}

export function resendSender({ apiKey, from }: ResendConfig): SendEmail {
  return async (to, notice, key) => {
    if (!apiKey || !from) throw new Error("The RESEND secret is not set");
    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
        "Idempotency-Key": key,
      },
      body: JSON.stringify({ from, to: [to], reply_to: REPLY_TO, ...textOf(notice) }),
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new Error(`Resend answered ${response.status}`);
    // well below the limit on requests per second
    await new Promise((resolve) => setTimeout(resolve, 250));
  };
}
