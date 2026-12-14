# Ecommerce app (Flutter)

Android and iOS app for the `ecommerce` Laravel store. Everything the shopper sees (the
home page sections and their order, banners, categories, products, prices, stock, filters,
and the theme colours and fonts) is loaded from the store's backend. Changes made in the
website admin show up in the app without a new release.

## Run

```bash
# Demo mode: built-in sample catalogue, no backend needed
flutter run

# Against the store backend
flutter run --dart-define=API_BASE_URL=https://your-store.com/api/v1
```

On an Android emulator, reach a local XAMPP server with
`--dart-define=API_BASE_URL=http://10.0.2.2/ecommerce/public/api/v1`, adjusting the path
to match your setup. For a phone on the same Wi‑Fi, use the PC's LAN IP instead.

## Tests

```bash
flutter test
```

`test/responsive_test.dart` walks through every screen at 320×640, 390×844, 820×1180 and
1366×1024, and at 1.3× text size. Any layout overflow fails the test.

## Layout by screen size

| Width | Navigation | Listing filters | Product page |
|---|---|---|---|
| < 600 (phones) | Bottom tab bar | Bottom sheet | Stacked, sticky add-to-cart bar |
| 600–1023 (tablet portrait) | Navigation rail | Bottom sheet | Gallery and buy panel side by side |
| ≥ 1024 (tablet landscape) | Extended rail with labels | Fixed side panel | Gallery and buy panel side by side |

## Structure (MVVM with repositories)

```
lib/
  config/dependencies.dart      API URL (--dart-define) and app-wide providers
  data/
    services/                   HTTP client, offline demo backend, on-device storage
    mappers/                    The only place that knows the API's JSON field names
    repositories/               Store data (API), cart, wishlist, recently viewed (on device)
  domain/models/                Immutable models used by the UI
  routing/                      Routes, router, website-link to app-route mapping
  ui/
    core/                       Theme (built from admin colours), breakpoints, shared widgets
    shell/                      Bottom bar or navigation rail
    features/<feature>/         view_models/ + views/
```

## Backend API used (`ecommerce/routes/api.php`)

| Endpoint | Purpose |
|---|---|
| `GET /api/v1/config` | Store name, logo, currency, store facts, theme colours and fonts |
| `GET /api/v1/home` | Admin-ordered home sections (hero, categories, collections, promo, reviews, …) |
| `GET /api/v1/categories` | Category tree with product counts |
| `GET /api/v1/categories/{slug}` | Category listing with the website's filters and sort |
| `GET /api/v1/search?q=` | Search with the same filters |
| `GET /api/v1/products/{slug}` | Product detail: variants, combinations, prices, specs, related products |
| `GET /api/v1/products/cards?ids=1,2` | Current cards for the wishlist and recently viewed |
| `GET /api/v1/products/{id}/reviews` | Paginated reviews |

## Sign-in and checkout

- **Sign-in:** the app offers whichever methods the admin enabled (email + password, mobile OTP) and
  follows the same steps as the website: verify email, enter OTP, complete profile. The server
  returns a Laravel Sanctum token, which is stored in the Android Keystore or iOS Keychain.
  Checkout, orders and addresses ask the shopper to sign in first, then return them to where they were.
- **Checkout:** the cart on the device is sent to the server, which re-prices it and applies the
  website's stock rules. Address, delivery quote, coupons and offers, gift wrap, COD (with OTP when
  required) and placing the order all use the website's own controllers.
- **Payments:**

| Gateway | In the app | Confirmed by |
|---|---|---|
| Razorpay | `razorpay_flutter` native checkout | signature + Razorpay API check on the server |
| Cashfree | `flutter_cashfree_pg_sdk` | server asks Cashfree for the order status |
| PhonePe (v2) | `phonepe_payment_sdk` | server status check (needs **Merchant ID** in PhonePe settings) |
| Stripe | `flutter_stripe` Payment Sheet (PaymentIntent) | server PaymentIntent check + `payment_intent.*` webhooks |
| PayPal | PayPal's own approval page in-app (PayPal has no official Flutter SDK) | server capture |

  The app never decides an order is paid. The server always checks with the gateway, and the website's
  webhooks also settle payments if the app is closed mid-payment. If an SDK can't be used with the
  current settings (for example PhonePe v1), the app falls back to the gateway's hosted page.
  Cancelled or failed payments can be retried on the same order.

Demo mode: any email with a 6+ character password signs in, every OTP is `123456`, coupon
`WELCOME10` gives 10% off, and payments use a demo confirm sheet.

## Platform setup for payments (already done in this repo)

- Android: `MainActivity` extends `FlutterFragmentActivity`, AppCompat themes, `minSdk` 23,
  ProGuard rules for Stripe and Razorpay, and UPI app `<queries>`.
- iOS: URL scheme `ecommerceapp` and UPI/wallet `LSApplicationQueriesSchemes` in `Info.plist`.
  On the Mac, set `platform :ios, '13.0'` in `ios/Podfile` (Stripe needs iOS 13), then run `pod install`.

## More features (same rules as the website)

| Feature | Where in the app | Backend |
|---|---|---|
| Size/colour and specification filters | Listing filter panel | `variants[...]`, `spec[...]` like the website |
| Search suggestions while typing | Search tab | `GET search/suggest` |
| Cart and wishlist in the account | Everywhere (synced after sign-in, merged from guest) | `cart`, `cart/merge`, `wishlist`, `wishlist/merge` |
| Product page: size guide, video, PIN code check, bought together, bundles, reviews (read and write), back-in-stock alert, flash sale countdown, compare | Product page | `products/{slug}`, `delivery-check`, `reviews`, `stock-alerts` |
| Flash sale page and home section | Home, `/flash-sale` | `flash-sale` |
| Compare up to 4 products | Product page, Account → Compare | `compare?ids=` |
| Currency switcher | Account → Currency (when the admin enables more than one) | `currencies`, `currency` |
| Profile, password, WhatsApp offers | Account → Profile | `PUT me`, `PUT me/password` |
| Cancel order, return items | Order detail | `orders/{n}/cancel`, `returns` |
| Support tickets with chat | Account → Help & support | `tickets…` |
| Refer & earn | Account → Refer & earn | `referral` |

## Not built yet

Google sign-in in the app (server endpoint ready; needs OAuth client ids), photos on reviews and
ticket replies, exchanges (returns only for now), changing email/phone and deleting the account
from the app (available on the website), blog/FAQ/CMS pages (open in the browser), push notifications.
