import assert from 'node:assert/strict';
import { capture, fillKeycloakLogin, newContext, withBrowser } from './browser.mjs';

const app = 'http://localhost:4200';
const api = 'http://localhost:8888';

function apiResponse(page, method, path) {
  return page.waitForResponse(response => response.url() === api + path && response.request().method() === method);
}

async function login(page, username, password, screenshot) {
  await page.goto(app);
  await page.getByRole('button', { name: 'Connexion', exact: true }).waitFor();
  await page.getByRole('navigation').getByRole('link', { name: 'Clients', exact: true }).click();
  await page.locator('#username').waitFor();
  const authorization = new URL(page.url());
  assert.equal(authorization.origin, 'http://localhost:8080');
  assert.equal(authorization.searchParams.get('client_id'), 'tp5-angular');
  assert.equal(authorization.searchParams.get('response_type'), 'code');
  assert.equal(authorization.searchParams.get('code_challenge_method'), 'S256');
  assert.ok(authorization.searchParams.get('code_challenge'));
  if (screenshot) {
    await capture(page, '13_angular_login_keycloak');
  }

  const customers = apiResponse(page, 'GET', '/customers');
  await fillKeycloakLogin(page, username, password);
  await page.waitForURL(app + '/customers');
  assert.equal((await customers).status(), 200);
  await page.getByText(username, { exact: true }).waitFor();
  await page.getByRole('row', { name: /Salma Amrani/ }).waitFor();
}

async function editEntry(page, resource, type, details) {
  const name = 'Validation Playwright';
  await page.getByRole('button', { name: resource === '/customers' ? 'Ajouter un client' : 'Ajouter un produit' }).click();
  await page.getByLabel('Nom', { exact: true }).fill(name);
  await page.getByLabel(type).fill(details);
  const create = apiResponse(page, 'POST', resource);
  await page.getByRole('button', { name: 'Enregistrer' }).click();
  const created = await create;
  assert.equal(created.status(), 201);
  const { id } = await created.json();
  const row = page.getByRole('row', { name: new RegExp(name) });
  await row.waitFor();

  const remove = apiResponse(page, 'DELETE', resource + '/' + id);
  await row.getByRole('button', { name: 'Supprimer ' + name }).click();
  assert.equal((await remove).status(), 204);
  await row.waitFor({ state: 'detached' });
}

async function logout(page) {
  await page.getByRole('button', { name: 'Déconnexion' }).click();
  await page.waitForURL(app + '/');
  await page.getByRole('button', { name: 'Connexion', exact: true }).waitFor();
  await page.getByRole('navigation').getByRole('link', { name: 'Clients', exact: true }).click();
  await page.locator('#username').waitFor();
  assert.equal(new URL(page.url()).origin, 'http://localhost:8080');
}

await withBrowser(async browser => {
  const userContext = await newContext(browser);
  const userPage = await userContext.newPage();
  await login(userPage, 'user1', 'Tp5-User1-demo!', true);
  assert.equal(await userPage.getByRole('button', { name: /Ajouter|Supprimer/ }).count(), 0);
  await capture(userPage, '14_angular_user');
  await userPage.getByRole('navigation').getByRole('link', { name: 'Produits' }).click();
  await userPage.getByRole('row', { name: /Clavier compact/ }).waitFor();
  assert.equal(await userPage.getByRole('button', { name: /Ajouter|Supprimer/ }).count(), 0);
  await logout(userPage);
  await userContext.close();
  console.log('user1 : connexion Keycloak avec PKCE, consultation des deux listes, puis déconnexion et nouvelle demande de connexion.');

  const adminContext = await newContext(browser);
  const adminPage = await adminContext.newPage();
  await login(adminPage, 'admin1', 'Tp5-Admin1-demo!', false);
  await adminPage.getByRole('button', { name: 'Ajouter un client' }).waitFor();
  await adminPage.getByRole('button', { name: 'Supprimer Salma Amrani' }).waitFor();
  await capture(adminPage, '15_angular_admin');
  await editEntry(adminPage, '/customers', 'Adresse e-mail', 'playwright@example.test');
  await adminPage.getByRole('navigation').getByRole('link', { name: 'Produits' }).click();
  await adminPage.getByRole('row', { name: /Clavier compact/ }).waitFor();
  await editEntry(adminPage, '/products', 'Prix (MAD)', '12.50');
  await logout(adminPage);
  await adminContext.close();
  console.log('admin1 : ajout (201) et suppression (204) dans les deux listes, puis déconnexion et nouvelle demande de connexion.');
});
