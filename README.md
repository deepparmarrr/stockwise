# StockWise

**Manage Stock. Grow Business.**

StockWise is an enterprise-grade Android inventory and point-of-sale (POS) application built with Flutter and Cloud Firestore. It was developed as a comprehensive Database Management System (DBMS) laboratory project demonstrating ACID transactions, referential rules, immutable audit logging, composite indexing, and multi-tenant role-based security on a real-time cloud database.

---

### 🎓 Academic Submission Details
- **Student Name:** **Deep Parmar**
- **Enrollment Number:** **260023146007**
- **College / Institute:** **Ahmedabad Institute of Technology (AIT)**
- **College Website:** [https://www.aitindia.in/](https://www.aitindia.in/)
- **Course / Subject:** Database Management Systems (DBMS Lab Mini-Project)
- **Official Master Project Report:** [📄 **Download Project Report (PDF)**](StockWise_Project_Report.pdf) | [📝 **Download Project Report (Word .docx)**](StockWise_Project_Report.docx) | [📖 Read Online Report (Markdown)](docs/REPORT.md)

---

## Download

Get the latest APK from the **[Releases](../../releases/latest)** page, open it on your phone and allow "Install unknown apps" when asked.

## Features

| Area | What it does |
|---|---|
| Authentication | Email/password sign-up and login, password reset, persistent session, Admin and Staff roles |
| Products | Create, edit, archive, search, filter by category, unique SKU per business |
| Categories and suppliers | Add, edit, archive, search |
| Purchases | Multi-item purchase from a supplier; stock increases atomically |
| Sales (POS) | Cart with multiple items; prices read from the database; stock can never go negative |
| Inventory | In Stock / Low Stock / Out of Stock status, stock-in, stock-out, adjustments, full movement history |
| Dashboard and reports | Live totals, revenue, inventory value, low-stock alerts, sales and purchase reports |
| Notifications | In-app alerts for low stock, out of stock, sales, purchases and adjustments |

## How the database stays correct

- **Transactions:** every sale, purchase and stock adjustment is one Firestore transaction. It either fully succeeds or fully rolls back.
- **Idempotency keys:** a repeated tap or retry cannot create a duplicate sale or purchase.
- **Audit trail:** each stock change writes an immutable `stock_movements` record.
- **Business isolation:** every document carries a `businessId`, and Firestore Security Rules only allow members of that business to read or write it. Staff cannot do admin-only actions.

Firestore is a NoSQL document database, not a relational SQL one. The logical relational design (nine normalised tables, up to 3NF) is mapped onto these collections: `businesses`, `users`, `categories`, `products`, `suppliers`, `purchases`, `purchase_items`, `sales`, `sale_items`, `stock_movements`, `notifications`.

## Tech stack

Flutter (Material 3), Riverpod, GoRouter, Firebase Auth, Cloud Firestore, fl_chart, GitHub Actions.

## Project layout

```
lib/
  core/        theme, router, providers, Firestore repository, shared widgets
  features/    auth, home, dashboard, products, masters (categories/suppliers),
               purchases, sales, inventory, reports, notifications, profile
test/          unit tests
tool/          scripts that generate and patch the Android project in CI
firestore.rules, firestore.indexes.json, firebase.json
.github/workflows/   CI, APK build, release, Firebase deploy
```

## Firebase setup (one time)

1. In the [Firebase console](https://console.firebase.google.com) open your project.
2. **Authentication → Sign-in method:** enable **Email/Password**.
3. **Firestore Database:** create a database (production mode).
4. Publish the rules and indexes: either paste `firestore.rules` into the Rules tab, or run the **Firebase Deploy** workflow.
5. Add the repository secret **`GOOGLE_SERVICES_JSON`**: the base64 text of your `google-services.json` (`base64 -w0 google-services.json`). The build sets its package name to `com.stockwise.inventory`.

If the app signs in but stays on a loading screen, step 3 or 4 is usually missing.

## Build the APK

- **Automatically:** every push to `main` runs the *Android APK Build* workflow. Download `stockwise-apk` from the run's Artifacts.
- **Release:** push a tag such as `v1.0.0` and the *Release* workflow tests, builds and attaches the APK to a GitHub Release.

```
git tag v1.0.1
git push origin v1.0.1
```

- **Locally:** install Flutter, run `bash tool/setup_android.sh` once (needs `GOOGLE_SERVICES_JSON` set), then `flutter build apk --release`.

## Signing note

Release builds use the debug signing key unless you add your own keystore. That is fine for demos and installing on your own phone, but not for the Play Store.

## Tests

```
flutter pub get
flutter analyze
flutter test
```

## Limitations

- Business logic runs in the client inside Firestore transactions (no paid Cloud Functions needed), so security depends on the Firestore rules.
- Push notifications (FCM) are not implemented; notifications are in-app.
