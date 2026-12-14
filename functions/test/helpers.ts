import { readFileSync } from "node:fs";
import { resolve } from "node:path";

export const PROJECT_ID = "demo-habitt";
export const BUCKET = `${PROJECT_ID}.appspot.com`;

/** Repo root (tests are compiled to functions/lib/test). */
const REPO_ROOT = resolve(__dirname, "..", "..", "..");

export function readRules(file: "firestore.rules" | "storage.rules"): string {
  return readFileSync(resolve(REPO_ROOT, file), "utf8");
}

export function hostAndPort(envVar: string): { host: string; port: number } {
  const value = process.env[envVar];
  if (!value) {
    throw new Error(`${envVar} is not set. Run the tests through "npm test" (firebase emulators:exec).`);
  }
  const idx = value.lastIndexOf(":");
  return { host: value.slice(0, idx), port: Number(value.slice(idx + 1)) };
}

export const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

/** Polls until check() returns true or the timeout passes. */
export async function waitFor(check: () => Promise<boolean>, timeoutMs = 20000): Promise<boolean> {
  const end = Date.now() + timeoutMs;
  while (Date.now() < end) {
    if (await check()) return true;
    await sleep(250);
  }
  return false;
}
