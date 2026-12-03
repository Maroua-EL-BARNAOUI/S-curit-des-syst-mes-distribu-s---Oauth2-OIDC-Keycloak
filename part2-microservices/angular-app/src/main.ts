import { Component, inject } from '@angular/core';
import { HttpInterceptorFn, provideHttpClient, withInterceptors } from '@angular/common/http';
import { bootstrapApplication } from '@angular/platform-browser';
import {
  CanActivateFn, Router, RouterLink, RouterLinkActive, RouterOutlet, Routes, provideRouter,
} from '@angular/router';
import Keycloak from 'keycloak-js';
import { provideKeycloak } from 'keycloak-angular';
import { from, switchMap } from 'rxjs';

import { HomeComponent } from './home.component';
import { API_ORIGIN, CatalogComponent } from './catalog.component';

const realmRolesGuard: CanActivateFn = async (route, state) => {
  const keycloak = inject(Keycloak);
  const router = inject(Router);
  if (!keycloak.authenticated) {
    await keycloak.login({ redirectUri: new URL(state.url, window.location.origin).href });
    return false;
  }

  const allowedRoles: string[] = route.data['roles'];
  return allowedRoles.some(role => keycloak.hasRealmRole(role))
    || router.createUrlTree(['/'], { queryParams: { acces: 'refuse' } });
};

const gatewayBearerInterceptor: HttpInterceptorFn = (request, next) => {
  const keycloak = inject(Keycloak);
  if (new URL(request.url, window.location.origin).origin !== API_ORIGIN || !keycloak.authenticated) {
    return next(request);
  }

  return from(keycloak.updateToken(30)).pipe(switchMap(() =>
    next(request.clone({ setHeaders: { Authorization: `Bearer ${keycloak.token}` } })),
  ));
};

const routes: Routes = [
  { path: '', component: HomeComponent },
  {
    path: 'customers', component: CatalogComponent, canActivate: [realmRolesGuard],
    data: { resource: 'customers', roles: ['USER', 'ADMIN'] },
  },
  {
    path: 'products', component: CatalogComponent, canActivate: [realmRolesGuard],
    data: { resource: 'products', roles: ['USER', 'ADMIN'] },
  },
  { path: '**', redirectTo: '' },
];

@Component({
  selector: 'app-root',
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  template: `
    <header class="topbar">
      <div class="frame navigation">
        <a class="brand" routerLink="/">
          <span class="brand-mark" aria-hidden="true">TP</span>
          <span>Catalogue des services</span>
        </a>
        <nav aria-label="Navigation principale">
          <a routerLink="/" routerLinkActive="active" [routerLinkActiveOptions]="{ exact: true }">Accueil</a>
          <a routerLink="/customers" routerLinkActive="active">Clients</a>
          <a routerLink="/products" routerLinkActive="active">Produits</a>
        </nav>
        <div class="session">
          @if (keycloak.authenticated) {
            <span class="identity">{{ keycloak.tokenParsed?.preferred_username }}</span>
            <button class="button secondary" type="button" (click)="logout()">Déconnexion</button>
          } @else {
            <button class="button" type="button" (click)="login()">Connexion</button>
          }
        </div>
      </div>
    </header>
    <main class="frame">
      <router-outlet />
    </main>
  `,
})
class AppComponent {
  protected readonly keycloak = inject(Keycloak);

  protected login(): void {
    void this.keycloak.login({ redirectUri: window.location.href });
  }

  protected logout(): void {
    void this.keycloak.logout({ redirectUri: window.location.origin + '/' });
  }
}

bootstrapApplication(AppComponent, {
  providers: [
    provideRouter(routes),
    provideHttpClient(withInterceptors([gatewayBearerInterceptor])),
    provideKeycloak({
      config: { url: 'http://localhost:8080', realm: 'tp5-realm', clientId: 'tp5-angular' },
      initOptions: { onLoad: 'check-sso', pkceMethod: 'S256', checkLoginIframe: false },
    }),
  ],
}).catch(error => console.error('Impossible de démarrer le catalogue', error));
