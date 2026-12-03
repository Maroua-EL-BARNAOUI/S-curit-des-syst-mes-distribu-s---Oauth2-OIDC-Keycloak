import assert from 'node:assert/strict';
import { capture, fillKeycloakLogin, newContext, withBrowser } from './browser.mjs';

const { TP5_CONSOLE_USER, TP5_CONSOLE_PASSWORD } = process.env;
assert.ok(TP5_CONSOLE_USER && TP5_CONSOLE_PASSWORD, 'Renseignez les identifiants de console dans l’environnement.');

await withBrowser(async browser => {
  const context = await newContext(browser);
  const page = await context.newPage();
  const link = name => page.getByRole('link', { name, exact: true });

  await page.goto('http://localhost:8080/admin/');
  await fillKeycloakLogin(page, TP5_CONSOLE_USER, TP5_CONSOLE_PASSWORD);
  await page.getByText('19.0.3', { exact: true }).waitFor();
  await capture(page, '01_keycloak_demarrage');

  await page.getByRole('button', { name: 'Master', exact: true }).click();
  await page.getByText(/^tp5-realm$/i).click();
  await link('Realm settings').click();
  await page.getByText('OpenID Endpoint Configuration', { exact: true }).waitFor();
  await capture(page, '02_realm_tp5');

  await page.getByText('Tokens', { exact: true }).click();
  await page.getByText('Access Token Lifespan', { exact: true }).waitFor();
  await capture(page, '10_token_lifespan_settings');

  await page.locator('a[href$="/realm-settings/sessions"]').click();
  await page.getByText('SSO Session Idle', { exact: true }).waitFor();
  await capture(page, '10b_sso_session_settings');

  await link('Clients').first().click();
  await link('tp5-client').click();
  await page.getByText('Direct access grants', { exact: true }).evaluate(label => {
    label.scrollIntoView({ block: 'center', behavior: 'instant' });
  });
  for (const name of ['Standard flow', 'Direct access grants', 'Service accounts roles']) {
    const option = page.getByRole('checkbox', { name, exact: true });
    assert.ok(await option.isChecked(), `Le flux ${name} doit être actif.`);
    const bounds = await option.boundingBox();
    assert.ok(bounds && bounds.y >= 0 && bounds.y + bounds.height < 900, `Le flux ${name} doit être visible.`);
  }
  await capture(page, '03_client_tp5_client');

  for (const [username, file] of [['user1', '04_utilisateurs_roles'], ['admin1', '04b_admin1_roles']]) {
    await link('Users').first().click();
    await link(username).click();
    await page.getByText('Role mapping', { exact: true }).click();
    await page.getByText('USER', { exact: true }).waitFor();
    if (username === 'admin1') {
      await page.getByText('ADMIN', { exact: true }).waitFor();
    }
    await capture(page, file);
  }

  await context.close();
});
