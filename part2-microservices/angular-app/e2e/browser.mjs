import { mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';
import { chromium } from 'playwright';

const imageDirectory = fileURLToPath(new URL('../../../docs/img/', import.meta.url));

export async function withBrowser(run) {
  await mkdir(imageDirectory, { recursive: true });
  const browser = await chromium.launch();
  try {
    await run(browser);
  } finally {
    await browser.close();
  }
}

export function newContext(browser) {
  return browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2 });
}

export async function capture(page, name, options = {}) {
  await page.screenshot({ path: join(imageDirectory, name + '.png'), ...options });
}

export async function fillKeycloakLogin(page, username, password) {
  await page.locator('#username').fill(username);
  await page.locator('#password').fill(password);
  await page.locator('#kc-login').click();
}
