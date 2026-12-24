import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { SendMailOptions } from "nodemailer";
import { gmailSender, Notice } from "../src/emails";

const CONFIG = { user: "habitt@example.com", appPassword: "abcd efgh ijkl mnop" };
const NOTICE: Notice = { kind: "ended", date: new Date(Date.UTC(2027, 1, 9)), hadPlus: true };

function fake(fail?: { code?: string; response?: string }) {
  const tried: SendMailOptions[] = [];
  return {
    tried,
    sendMail: async (message: SendMailOptions) => {
      tried.push(message);
      if (fail) throw Object.assign(new Error("raw answer about a@b.c"), fail);
    },
  };
}

describe("gmailSender", () => {
  it("sends the notice from the account, with replies to the contact address", async () => {
    const transport = fake();
    await gmailSender(CONFIG, transport)("a@b.c", NOTICE, "key");
    const [message] = transport.tried;
    assert.deepEqual(message.from, { name: "Habitt", address: CONFIG.user });
    assert.equal(message.to, "a@b.c");
    assert.match(String(message.replyTo), /@/);
    assert.equal(message.subject, "Habitt Sync is paused");
    assert.match(String(message.text), /9 February 2027/);
  });

  it("fails without the secret", async () => {
    await assert.rejects(gmailSender({})("a@b.c", NOTICE, "key"), /GMAIL secret/);
  });

  for (const fail of [
    { code: "EAUTH", response: "535-5.7.8 Username and Password not accepted" },
    { code: "EENVELOPE", response: "550 5.4.5 Daily user sending limit exceeded" },
  ]) {
    it(`stops trying after ${fail.response}`, async () => {
      const transport = fake(fail);
      const send = gmailSender(CONFIG, transport);
      await assert.rejects(send("a@b.c", NOTICE, "1"));
      await assert.rejects(send("d@e.f", NOTICE, "2"));
      assert.equal(transport.tried.length, 1);
    });
  }

  it("goes on after one bad address, and keeps it out of the error", async () => {
    const transport = fake({ code: "EENVELOPE", response: "550 5.1.1 a@b.c does not exist" });
    const send = gmailSender(CONFIG, transport);
    await assert.rejects(send("a@b.c", NOTICE, "1"), (err: Error) => !err.message.includes("a@b.c"));
    await assert.rejects(send("d@e.f", NOTICE, "2"));
    assert.equal(transport.tried.length, 2);
  });
});
