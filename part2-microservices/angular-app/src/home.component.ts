import { Component, inject } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';

@Component({
  imports: [RouterLink],
  template: `
    <section class="hero">
      <h1>Catalogue des services</h1>
      <p>Consultez les clients et les produits avec votre compte Keycloak.</p>
      @if (accessDenied) {
        <p class="error" role="alert">Votre compte ne dispose pas du rôle requis.</p>
      }
    </section>
    <div class="directories">
      <a class="directory" routerLink="/customers">
        <h2>Clients</h2>
        <p>Consulter les noms et adresses e-mail des clients.</p>
      </a>
      <a class="directory" routerLink="/products">
        <h2>Produits</h2>
        <p>Consulter les articles et leurs prix.</p>
      </a>
    </div>
  `,
})
export class HomeComponent {
  protected readonly accessDenied = inject(ActivatedRoute).snapshot.queryParamMap.get('acces') === 'refuse';
}
