import { createRequire } from "node:module";
import { resolve } from "node:path";

export function loadPlaywright() {
  const loaders = [createRequire(import.meta.url), createRequire(resolve(process.cwd(), "package.json"))];
  for (const load of loaders) {
    try { return load("playwright"); } catch (error) {
      if (error.code !== "MODULE_NOT_FOUND") throw error;
    }
  }
  throw new Error("Playwright is missing from this Skill and the active project. Use an available browser tool or request dependency installation.");
}

export async function launchChromium(chromium) {
  return chromium.launch({ headless: true });
}
