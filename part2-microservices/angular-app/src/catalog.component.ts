import { CurrencyPipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { FormsModule, NgForm } from '@angular/forms';
import { ActivatedRoute } from '@angular/router';
import Keycloak from 'keycloak-js';
import { firstValueFrom } from 'rxjs';

export const API_ORIGIN = 'http://localhost:8888';

interface Entry {
  id: number;
  name: string;
  email?: string;
  price?: number;
}

@Component({
  imports: [CurrencyPipe, FormsModule],
  template: `
    <section class="section-heading">
      <div>
        <h1>{{ isCustomers ? 'Clients' : 'Produits' }}</h1>
        <p>{{ isCustomers ? 'Répertoire des clients' : 'Catalogue des articles' }}</p>
      </div>
      @if (isAdmin) {
        <button class="button" type="button" (click)="showForm.set(!showForm())">
          {{ isCustomers ? 'Ajouter un client' : 'Ajouter un produit' }}
        </button>
      }
    </section>

    @if (error()) {
      <p class="error" role="alert">{{ error() }}</p>
    }

    @if (isAdmin && showForm()) {
      <form #entryForm="ngForm" (ngSubmit)="add(entryForm)" class="entry-form">
        <label>Nom
          <input required maxlength="120" name="name" [(ngModel)]="name">
        </label>
        @if (isCustomers) {
          <label>Adresse e-mail
            <input required email maxlength="180" type="email" name="email" [(ngModel)]="email">
          </label>
        } @else {
          <label>Prix (MAD)
            <input required type="number" min="0" step="0.01" name="price" [(ngModel)]="price">
          </label>
        }
        <button type="submit" class="button" [disabled]="entryForm.invalid || busy()">Enregistrer</button>
      </form>
    }

    <section class="card" aria-label="Résultats">
      @if (loading()) {
        <p class="table-message" role="status">Chargement…</p>
      } @else if (!entries().length) {
        <p class="table-message">Aucun résultat.</p>
      } @else {
        <table>
          <thead>
            <tr>
              <th scope="col">Nom</th>
              <th scope="col">{{ isCustomers ? 'Adresse e-mail' : 'Prix' }}</th>
              @if (isAdmin) { <th scope="col">Actions</th> }
            </tr>
          </thead>
          <tbody>
            @for (entry of entries(); track entry.id) {
              <tr>
                <th scope="row">{{ entry.name }}</th>
                <td>{{ isCustomers ? entry.email : (entry.price | currency:'MAD':'code') }}</td>
                @if (isAdmin) {
                  <td>
                    <button type="button" class="button danger" [disabled]="busy()"
                      [attr.aria-label]="'Supprimer ' + entry.name" (click)="remove(entry)">Supprimer</button>
                  </td>
                }
              </tr>
            }
          </tbody>
        </table>
      }
    </section>
    @if (!loading() && !error()) {
      <p class="result-count">{{ entries().length }} {{ isCustomers ? 'client(s)' : 'produit(s)' }}</p>
    }
  `,
})
export class CatalogComponent {
  private readonly http = inject(HttpClient);
  private readonly keycloak = inject(Keycloak);
  private readonly resource = inject(ActivatedRoute).snapshot.data['resource'] as 'customers' | 'products';
  private readonly endpoint = `${API_ORIGIN}/${this.resource}`;

  protected readonly isCustomers = this.resource === 'customers';
  protected readonly isAdmin = this.keycloak.hasRealmRole('ADMIN');
  protected readonly entries = signal<Entry[]>([]);
  protected readonly loading = signal(true);
  protected readonly busy = signal(false);
  protected readonly showForm = signal(false);
  protected readonly error = signal('');
  protected name = '';
  protected email = '';
  protected price: number | null = null;

  ngOnInit(): void {
    void this.load();
  }

  private async load(): Promise<void> {
    try {
      this.entries.set(await firstValueFrom(this.http.get<Entry[]>(this.endpoint)));
    } catch (error) {
      this.showError(error);
    } finally {
      this.loading.set(false);
    }
  }

  protected async add(form: NgForm): Promise<void> {
    const name = this.name.trim();
    if (form.invalid || this.busy() || !name) {
      return;
    }

    this.busy.set(true);
    this.error.set('');
    try {
      const body = this.isCustomers ? { name, email: this.email.trim() } : { name, price: this.price };
      const created = await firstValueFrom(this.http.post<Entry>(this.endpoint, body));
      this.entries.update(entries => [...entries, created]);
      this.name = '';
      this.email = '';
      this.price = null;
      this.showForm.set(false);
    } catch (error) {
      this.showError(error);
    } finally {
      this.busy.set(false);
    }
  }

  protected async remove(entry: Entry): Promise<void> {
    this.busy.set(true);
    this.error.set('');
    try {
      await firstValueFrom(this.http.delete(`${this.endpoint}/${entry.id}`));
      this.entries.update(entries => entries.filter(item => item.id !== entry.id));
    } catch (error) {
      this.showError(error);
    } finally {
      this.busy.set(false);
    }
  }

  private showError(error: unknown): void {
    const status = error instanceof HttpErrorResponse ? error.status : undefined;
    if (status === 401) {
      this.error.set('Votre session a expiré. Reconnectez-vous pour continuer.');
    } else if (status === 403) {
      this.error.set('Votre rôle ne permet pas cette opération.');
    } else if (status === 400) {
      this.error.set('Vérifiez les champs saisis.');
    } else {
      this.error.set('Impossible de joindre le service. Réessayez.');
    }
  }
}
