// Fixed test vectors for Habitt Sync's key formats, computed with Node's own
// crypto so the Dart code is checked against an independent implementation.
// Formats: openspec/changes/add-habitt-sync/design.md (Phase 1 notes).
// Run `node test/fixtures/habitt_sync_vectors.mjs` and compare with
// habitt_sync_vectors.dart.
import crypto from "node:crypto";

const range = (start, n) => Buffer.from(Array.from({ length: n }, (_, i) => (start + i) & 255));
const enc = (...fields) =>
  Buffer.concat(fields.flatMap((f) => {
    const b = Buffer.isBuffer(f) ? f : Buffer.from(f, "utf8");
    const len = Buffer.alloc(4);
    len.writeUInt32BE(b.length);
    return [len, b];
  }));
const sha = (b) => crypto.createHash("sha256").update(b).digest();
const hkdf = (ikm, salt, info, len = 32) => Buffer.from(crypto.hkdfSync("sha256", ikm, salt, info, len));
const gcm = (key, nonce, clear, aad) => {
  const c = crypto.createCipheriv("aes-256-gcm", key, nonce);
  c.setAAD(aad);
  const ct = Buffer.concat([c.update(clear), c.final()]);
  return { ciphertext: ct.toString("base64"), tag: c.getAuthTag().toString("base64") };
};
const priv = (oid, seed) =>
  crypto.createPrivateKey({
    key: Buffer.concat([Buffer.from(`302e020100300506032b65${oid}04220420`, "hex"), seed]),
    format: "der",
    type: "pkcs8",
  });
const pub = (k) => crypto.createPublicKey(k).export({ format: "der", type: "spki" }).subarray(-32);
const x = (seed) => priv("6e", seed);
const ed = (seed) => priv("70", seed);

const uid = "user-1";
const sid = "session-1";

// Key bundle: dk 00.., ikEnc 20.., ikSig 40.., key version 1
const dk = range(0x00, 32), ikEnc = range(0x20, 32), ikSig = range(0x40, 32);
const pubEnc = pub(x(ikEnc)), pubSig = pub(ed(ikSig));
const keySig = crypto.sign(null, enc("habitt-public-keys-v1", uid, "1", pubEnc), ed(ikSig));

// Recovery Code from entropy 60..6f
const entropy = range(0x60, 16);
const B32 = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
const check = sha(Buffer.concat([Buffer.from("habitt-recovery-check-v1"), entropy])).subarray(0, 1);
const bits = [...Buffer.concat([entropy, check])].map((b) => b.toString(2).padStart(8, "0")).join("") + "0000";
const code = bits.match(/.{5}/g).map((b) => B32[parseInt(b, 2)]).join("").match(/.{4}/g).join("-");

const bundleJson = Buffer.from(JSON.stringify({
  bundleVersion: 1, keyVersion: 1, dk: dk.toString("base64"),
  ikEncPriv: ikEnc.toString("base64"), ikSigPriv: ikSig.toString("base64"),
}));
const salt = range(0x80, 16), nonce = range(0x90, 12);
const recovery = gcm(hkdf(entropy, salt, `habitt-recovery-v1:${uid}`), nonce, bundleJson, enc(uid, "keyRecovery", "1"));

// Pairing: A's seed a0.., B's seed c0.., QR secret e0..
const a = x(range(0xa0, 32)), b = x(range(0xc0, 32)), qrSecret = range(0xe0, 16);
const pubA = pub(a), pubB = pub(b);
const ecdh = crypto.diffieHellman({ privateKey: a, publicKey: crypto.createPublicKey(b) });
const transcript = (mode) => sha(enc("habitt-pair-v1", mode, uid, sid, pubA, pubB));
const digits = (hkdf(ecdh, transcript("code"), "habitt-pair-digits-v1", 8).readBigUInt64BE() % 1000000n)
  .toString().padStart(6, "0");

console.log({
  pubEnc: pubEnc.toString("base64"),
  pubSig: pubSig.toString("base64"),
  keySig: keySig.toString("base64"),
  recoveryCode: code,
  recoveryCiphertext: recovery.ciphertext,
  recoveryTag: recovery.tag,
  pubA: pubA.toString("base64"),
  pubB: pubB.toString("base64"),
  sharedSecret: ecdh.toString("base64"),
  commitment: sha(enc("habitt-pair-commit-v1", uid, sid, pubB)).toString("base64"),
  transcriptCode: transcript("code").toString("base64"),
  digits,
  pairKeyCode: hkdf(ecdh, transcript("code"), "habitt-pair-key-v1").toString("base64"),
  pairKeyQr: hkdf(Buffer.concat([ecdh, qrSecret]), transcript("qr"), "habitt-pair-key-v1").toString("base64"),
});
