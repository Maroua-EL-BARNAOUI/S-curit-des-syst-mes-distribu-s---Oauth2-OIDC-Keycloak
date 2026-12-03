import { readFile } from 'node:fs/promises';
import { capture, newContext, withBrowser } from './browser.mjs';

const recordings = {
  '05_password_grant': 'Password grant',
  '06_jwt_access_token_decode': 'Contenu du jeton d’accès',
  '07_jwt_refresh_token_decode': 'Contenu du jeton de renouvellement',
  '08_refresh_token_grant': 'Refresh token grant',
  '09_client_credentials': 'Client credentials',
  '11_token_expiration_test': 'Durée de vie des jetons',
  '12_api_401_403_200': 'Autorisation sur les API',
};

await withBrowser(async browser => {
  const context = await newContext(browser);
  const page = await context.newPage();

  for (const [name, title] of Object.entries(recordings)) {
    const text = await readFile(new URL('../../../.evidence/' + name + '.txt', import.meta.url), 'utf8');
    await page.setContent(`
      <style>
        body { margin: 0; background: #edf4f4; color: #173437; font: 18px/1.5 'Segoe UI', sans-serif; }
        main { margin: 40px 64px; }
        h1 { margin: 0; font-size: 35px; }
        p { margin: 6px 0 20px; color: #466065; }
        pre { background: #13272a; color: #edf8f5; padding: 24px; border-radius: 9px;
              white-space: pre-wrap; overflow-wrap: anywhere; font: 17px/1.45 Consolas, monospace; }
      </style>
      <main><h1></h1><p>Sortie réelle du script PowerShell · TP5 Keycloak</p><pre></pre></main>
    `);
    await page.locator('h1').evaluate((element, value) => { element.textContent = value; }, title);
    await page.locator('pre').evaluate((element, value) => { element.textContent = value; }, text);
    await capture(page, name, { fullPage: true });
    console.log(name + '.png');
  }

  await context.close();
});
