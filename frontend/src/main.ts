import { Component } from '@angular/core';
import { bootstrapApplication } from '@angular/platform-browser';
import { HttpClient, provideHttpClient } from '@angular/common/http';
import { CommonModule } from '@angular/common';

interface MenuItem { id: number; name: string; price: number; }

// Food photos (Unsplash) shown per menu item id
const PHOTOS: Record<number, string> = {
  1: 'https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=70',
  2: 'https://images.unsplash.com/photo-1550547660-d9450f859349?auto=format&fit=crop&w=800&q=70',
  3: 'https://images.unsplash.com/photo-1645112411341-6c4fd023714a?auto=format&fit=crop&w=800&q=70',
};
const FALLBACK = 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=70';
const TAGS: Record<number, string> = { 1: 'Italian · Bestseller', 2: 'Fast Food · Veg', 3: 'Italian · Creamy' };

@Component({
  selector: 'app-root', standalone: true, imports: [CommonModule],
  template: `
  <nav class="nav">
    <div class="brand"><span class="logo">CE</span> Campus <b>Eats</b></div>
    <div class="loc">📍 KIET Campus, Ghaziabad</div>
    <div class="cart-pill">🛒 {{ cartCount() }} items · ₹{{ cartTotal() }}</div>
  </nav>

  <header class="hero">
    <div class="hero-inner">
      <h1>Hungry? We deliver in <span>30 minutes</span></h1>
      <p>Fresh pizzas, burgers and pasta from the campus kitchen, straight to your hostel.</p>
      <div class="chips"><span>⚡ Fast delivery</span><span>🥗 Pure veg options</span><span>⭐ 4.5 rated</span></div>
    </div>
  </header>

  <main class="wrap">
    <div class="section-head">
      <h2>Today's menu</h2>
      <span class="live" [class.down]="!menu.length">{{ menu.length ? '● Live from Kubernetes backend' : '● Connecting…' }}</span>
    </div>

    <p class="error" *ngIf="error">{{ error }}</p>

    <section class="grid">
      <article class="card" *ngFor="let item of menu">
        <div class="photo" [style.backgroundImage]="'url(' + photo(item.id) + ')'">
          <span class="offer">20% OFF</span>
        </div>
        <div class="body">
          <div class="row">
            <h3>{{ item.name }}</h3>
            <span class="rating">4.{{ 3 + (item.id % 3) }} ★</span>
          </div>
          <p class="tag">{{ tag(item.id) }}</p>
          <div class="row bottom">
            <strong>₹{{ item.price }}</strong>
            <div class="qty" *ngIf="qty(item.id); else addBtn">
              <button (click)="dec(item)">−</button><span>{{ qty(item.id) }}</span><button (click)="inc(item)">+</button>
            </div>
            <ng-template #addBtn><button class="add" (click)="inc(item)">ADD</button></ng-template>
          </div>
        </div>
      </article>
    </section>
  </main>

  <div class="checkout" *ngIf="cartCount()">
    <div><b>{{ cartCount() }} item(s)</b> · ₹{{ cartTotal() }} <small>+ free delivery</small></div>
    <button (click)="placeOrder()" [disabled]="placing">{{ placing ? 'Placing…' : 'Place demo order →' }}</button>
  </div>

  <div class="toast" *ngIf="message" [class.fail]="failed">
    <span class="tick">{{ failed ? '!' : '✓' }}</span>
    <div><b>{{ failed ? 'Order failed' : message }}</b><small *ngIf="orderId">Order ID: {{ orderId }} · saved in MySQL</small></div>
    <button (click)="message=''">×</button>
  </div>

  <footer>Campus Eats · Angular + Spring Boot + MySQL on Kubernetes</footer>
  `,
})
class AppComponent {
  menu: MenuItem[] = [];
  cart = new Map<number, { item: MenuItem; qty: number }>();
  message = ''; orderId = ''; error = ''; failed = false; placing = false;

  constructor(private http: HttpClient) {
    this.http.get<MenuItem[]>('/api/menu').subscribe({
      next: data => this.menu = data,
      error: () => this.error = 'Backend unavailable — could not load the menu.',
    });
  }

  photo(id: number) { return PHOTOS[id] ?? FALLBACK; }
  tag(id: number) { return TAGS[id] ?? 'Chef special'; }
  qty(id: number) { return this.cart.get(id)?.qty ?? 0; }
  inc(item: MenuItem) { const c = this.cart.get(item.id); this.cart.set(item.id, { item, qty: (c?.qty ?? 0) + 1 }); }
  dec(item: MenuItem) { const c = this.cart.get(item.id); if (!c) return; c.qty > 1 ? c.qty-- : this.cart.delete(item.id); }
  cartCount() { let n = 0; this.cart.forEach(c => n += c.qty); return n; }
  cartTotal() { let t = 0; this.cart.forEach(c => t += c.qty * c.item.price); return t; }

  placeOrder() {
    const items: any[] = [];
    this.cart.forEach(c => items.push({ id: c.item.id, name: c.item.name, price: c.item.price, qty: c.qty }));
    this.placing = true;
    this.http.post<any>('/api/orders', { items }).subscribe({
      next: data => { this.failed = false; this.message = data.message; this.orderId = data.orderId; this.cart.clear(); this.placing = false; },
      error: () => { this.failed = true; this.message = 'x'; this.orderId = ''; this.placing = false; },
    });
  }
}
bootstrapApplication(AppComponent, { providers: [provideHttpClient()] }).catch(console.error);
