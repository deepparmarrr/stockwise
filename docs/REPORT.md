# StockWise: Cloud-Native Inventory & POS Management System
## Database Management System (DBMS) Project Report

<div align="center">

<img src="./assets/ait_logo.png" alt="Ahmedabad Institute of Technology" width="220"/>

### **Ahmedabad Institute of Technology (AIT)**
**Affiliated with Gujarat Technological University (GTU)**  
**Website:** [https://www.aitindia.in/](https://www.aitindia.in/)

---

### **Department of Computer Engineering / Information Technology**
**Academic Mini-Project Submission — Semester IV / V**

**Subject:** Database Management Systems (DBMS Lab)  
**Project Title:** StockWise — Real-Time Cloud Inventory, Audit Trail & POS System  

| Student Name | Enrollment Number | Role |
| :--- | :--- | :--- |
| **Deep Parmar** | **260023146007** | Lead Developer & System Architect |

**Repository:** [https://github.com/deepparmarrr/stockwise](https://github.com/deepparmarrr/stockwise)  
**Download PDF Report (10 Pages):** [StockWise_Project_Report.pdf](./StockWise_Project_Report.pdf)  
**Download Word Document (.docx):** [StockWise_Project_Report.docx](./StockWise_Project_Report.docx)

---

</div>

## Executive Summary

**StockWise** is a production-grade enterprise inventory management and point-of-sale (POS) mobile application engineered with Flutter (Material 3) and Google Cloud Firestore. Designed as a comprehensive Database Management System (DBMS) laboratory project, StockWise bridges traditional Relational Database Management Systems (RDBMS) principles (3NF normalization, ACID transaction guarantees, referential integrity, and idempotency) with scalable NoSQL document architectures.

The system enforces strict multi-tenant isolation, real-time optimistic locking, idempotent mutation safeguards, zero-negative-stock validation, automated audit trail logging (`stock_movements`), and granular role-based access control (RBAC).

---

## 1. Project Overview & Institutional Information

- **Student Name:** Deep Parmar
- **Enrollment Number:** 260023146007
- **Institution:** Ahmedabad Institute of Technology (AIT)
- **Institution Portal:** [https://www.aitindia.in/](https://www.aitindia.in/)
- **Academic Mentor / Faculty:** Department of Computer Engineering / IT
- **Official Repository:** `https://github.com/deepparmarrr/stockwise`

### Problem Statement
Small-to-medium retail and wholesale enterprises consistently struggle with stock-outs, inventory shrinkage, manual reconciliations, and race conditions during simultaneous sales transactions. Traditional standalone desktop database solutions fail to provide multi-device cloud synchronization, offline caching, and instant alerts.

### Proposed Solution
StockWise solves this via a cloud-native Flutter client coupled to an atomic Firestore database back-end featuring:
- Sub-second transactional commits with multi-document atomic operations.
- Fine-grained audit logging tracking every SKU modification.
- Multi-tenant business segregation secured by server-side declarative security rules.
- Fast, reactive Material Design 3 POS checkout interface.

---

## 2. Database Architecture & Entity Relationship (ER) Model

The underlying logical architecture is normalized up to Third Normal Form (3NF) and mapped into 11 isolated collections under tenant-specific scoping:

1. `businesses` — Master enterprise configuration and metadata.
2. `users` — Authentication credentials, tenant mapping, and RBAC roles (`admin`, `staff`).
3. `categories` — Product taxonomies.
4. `suppliers` — Vendor profiles and procurement contacts.
5. `products` — SKU specifications, pricing tiers, and stock thresholds.
6. `purchases` — Supplier procurement transaction headers.
7. `purchase_items` — Detailed items associated with purchases.
8. `sales` — Customer order headers, invoices, and totals.
9. `sale_items` — Itemized order lines with snapshot pricing.
10. `stock_movements` — Append-only immutable ledger recording every stock delta (`PURCHASE`, `SALE`, `ADJUSTMENT_IN`, `ADJUSTMENT_OUT`).
11. `notifications` — Event-driven business alerts (low stock, stock out, large orders).

### System ER & Collection Architecture Diagram

<div align="center">
  <img src="./assets/schema_er_diagram.png" alt="StockWise Database ER and Architecture Diagram" width="850"/>
</div>

---

## 3. ACID Guarantees & Transactional Integrity

### Atomicity & Consistency
Every POS checkout and procurement event executes inside a Firestore Transaction (`runTransaction`). In a sale:
1. The inventory balance of each product in the cart is read inside the transaction.
2. The transaction asserts that `product.currentStock >= requestedQuantity`. If insufficient, the transaction fails immediately.
3. The product's `currentStock` is decremented.
4. The `sale` and `sale_item` documents are staged.
5. A `stock_movements` ledger entry is appended with before/after quantities and user ID.
6. All writes commit simultaneously. If any write or precondition fails, the entire transaction aborts without side effects.

### Idempotency Keys
Network retries or rapid double-taps by a cashier could produce duplicate charges or ledger corruption. StockWise incorporates client-generated UUID idempotency keys on every transaction header. Duplicate incoming keys are recognized and rejected prior to inventory mutation.

---

## 4. Application User Interface & System Modules

### Module 1: Secure Authentication & Role-Based Access Control
- **Features:** Firebase Auth integration, Email/Password verification, persistent tokens, role provisioning (`Admin` vs `Staff`).
- **Screenshots:**

| Login Portal | Registration & Enterprise Setup |
| :---: | :---: |
| <img src="./assets/screen_01_login.png" alt="Login Screen" width="380"/> | <img src="./assets/screen_02_register.png" alt="Register Screen" width="380"/> |

---

### Module 2: Executive Dashboard & Live Inventory Analytics
- **Features:** Real-time business metrics, live stock valuation, total revenue, low-stock warnings, and immediate quick-actions.
- **Screenshot:**

<div align="center">
  <img src="./assets/screen_03_dashboard.png" alt="Executive Dashboard" width="450"/>
</div>

---

### Module 3: Catalog & Master Product Management
- **Features:** Global SKU search, category filter chips, dynamic stock badges (`In Stock`, `Low Stock`, `Out of Stock`), purchase vs. selling price calculation.
- **Screenshot:**

<div align="center">
  <img src="./assets/screen_04_products.png" alt="Product Catalog Management" width="450"/>
</div>

---

### Module 4: Point of Sale (POS) & Checkout Engine
- **Features:** Fast-tap item add, interactive cart drawer, tap-to-type decimal quantity updates, instant subtotal/tax computing, and atomic checkout.
- **Screenshot:**

<div align="center">
  <img src="./assets/screen_05_pos.png" alt="Point of Sale Module" width="450"/>
</div>

---

### Module 5: Stock Movement Audit Trail & Real-Time Adjustments
- **Features:** Immutable ledger logging, filter by movement type (`PURCHASE`, `SALE`, `ADJUSTMENT`), manual stock reconciliation with mandatory reason codes.
- **Screenshot:**

<div align="center">
  <img src="./assets/screen_06_inventory.png" alt="Inventory Audit Trail" width="450"/>
</div>

---

### Module 6: Business Intelligence, Reporting & User Profile
- **Features:** Sales trends, inventory turnover, gross profit margin calculation, enterprise staff directory, and profile management.
- **Screenshots:**

| Financial & Sales Analytics | Profile & Store Configuration |
| :---: | :---: |
| <img src="./assets/screen_07_reports.png" alt="Reports & Analytics" width="380"/> | <img src="./assets/screen_08_profile.png" alt="Profile Screen" width="380"/> |

---

## 5. Security Model & Declarative Firestore Rules

All data access is gated by Firestore Security Rules running on Google Cloud infrastructure:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function isAuthenticated() {
      return request.auth != null;
    }
    function belongsToBusiness(bizId) {
      return isAuthenticated() &&
        request.auth.token.businessId == bizId;
    }
    function isAdmin(bizId) {
      return belongsToBusiness(bizId) &&
        request.auth.token.role == 'admin';
    }

    match /businesses/{businessId}/{document=**} {
      allow read: if belongsToBusiness(businessId);
      allow write: if isAdmin(businessId);
    }
  }
}
```

---

## 6. Verification & Automated Quality Assurance

The StockWise codebase was verified using continuous integration and automated test suites:
- **Flutter Analyzer:** `flutter analyze` completed with **0 issues found**.
- **Unit & Transaction Tests:** 13 unit tests passed across models, transactions, repository mappings, and state providers.
- **Continuous Integration:** GitHub Actions workflow builds the production Android APK (`app-release.apk`) automatically on push.

---

## 7. Submission Details & Acknowledgments

| Detail | Information |
| :--- | :--- |
| **Submitted By** | **Deep Parmar** |
| **Enrollment No.** | **260023146007** |
| **College** | **Ahmedabad Institute of Technology (AIT)** |
| **College Portal** | [https://www.aitindia.in/](https://www.aitindia.in/) |
| **GitHub Repository** | [https://github.com/deepparmarrr/stockwise](https://github.com/deepparmarrr/stockwise) |
| **Official PDF Report** | [docs/StockWise_Project_Report.pdf](./StockWise_Project_Report.pdf) (10 Pages) |

---
*Created for the DBMS Laboratory Project requirement at Ahmedabad Institute of Technology (AIT).*
