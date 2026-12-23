/** Account notices, sent through a Gmail account. Plain text, English only. */
import { createTransport, SendMailOptions } from "nodemailer";

/** Contents of the GMAIL secret. */
export interface GmailConfig {
  /** The account that sends, e.g. "example@gmail.com". Recipients see it. */
  user?: string;
  /** An app password of that account, not its normal password. */
  appPassword?: string;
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

/** The only part of nodemailer's transport used here. */
interface Transport {
  sendMail(message: SendMailOptions): Promise<unknown>;
}

/**
 * Sends one after another. When Gmail refuses the login or the daily limit is
 * reached, the rest of the run doesn't try again; tomorrow's does.
 */
export function gmailSender({ user, appPassword }: GmailConfig, transport?: Transport): SendEmail {
  let mailer = transport;
  let refused: Error | undefined;
  return async (to, notice, key) => {
    if (!user || !appPassword) throw new Error("The GMAIL secret is not set");
    if (refused) throw refused;
    mailer ??= createTransport({
      host: "smtp.gmail.com",
      port: 465,
      secure: true,
      // Google shows it in groups of four
      auth: { user, pass: appPassword.replace(/\s/g, "") },
      connectionTimeout: 10_000,
      greetingTimeout: 10_000,
      socketTimeout: 20_000,
    });
    try {
      await mailer.sendMail({
        from: { name: "Habitt", address: user },
        to,
        replyTo: REPLY_TO,
        // the same on a retry, so mail apps can drop a duplicate
        messageId: `<${key}@habitt>`,
        ...textOf(notice),
      });
    } catch (err) {
      const { code, response = "" } = err as { code?: string; response?: string };
      // The server's answer can quote the address, so it isn't passed on.
      const limit = /5\.4\.5|4\.7\.0|limit/i.test(response);
      const error = new Error(`Gmail didn't send: ${limit ? "sending limit" : (code ?? "unknown")}`);
      if (limit || code === "EAUTH") refused = error;
      throw error;
    }
  };
}
