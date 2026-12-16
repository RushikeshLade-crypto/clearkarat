# ClearKarat

A gold ledger shared by the jeweller and the karigar, which both of them approve. Every gold handover gets a QR challan, and every entry needs approval from the other party. Once an entry is approved, nobody can quietly change it.

```
backend/   Laravel 12 REST API (PHP 8.2+), PostgreSQL or SQLite
web/       React + TypeScript jeweller dashboard (Vite)
mobile/    Flutter karigar app (Android / iOS)
```

---

## Quick start (about 10 minutes)

You need PHP 8.2+, Composer, Node 20+ and Flutter 3.35+.

**1. API**

```bash
cd backend
./setup.sh                 # Windows: powershell -ExecutionPolicy Bypass -File setup.ps1
php artisan serve --host=0.0.0.0 --port=8000
```

`setup.sh` downloads the Laravel 12 skeleton and merges ClearKarat's files on top. It then installs Sanctum, creates the tables, loads the demo data and runs the tests.

**2. Web dashboard**

```bash
cd web
npm install
npm run dev                # http://localhost:5173
```

The dashboard calls the API at `http://localhost:8000/api`. To use a different address, copy `.env.example` to `.env` and change it there.

**3. Mobile app**

```bash
cd mobile
./setup.sh                 # flutter create + permissions + pub get + tests
flutter run
```

On the Android emulator, keep the server as `http://10.0.2.2:8000/api`. On a real phone, open "Server address" on the login screen and enter `http://<your-laptop-ip>:8000/api`. The phone and the laptop must be on the same Wi-Fi.

**Demo logins** (password `password` for all)

| Who | Phone |
|---|---|
| Jeweller: Prakash Kulkarni, Shree Ganesh Jewellers | 9000000001 |
| Karigar: Ramesh Sonar (Marathi) | 9000000002 |
| Karigar: Suresh Pawar (Marathi) | 9000000003 |
| Karigar: Anil Karmakar (Hindi) | 9000000004 |

---

## The 3-minute demo script

The seed data is set up for this flow. It includes a bridal order due in 8 days, a bangles order due in 3 days that's at risk, and one pending return.

1. **Web, jeweller:** Open the dashboard. It shows the fine gold outstanding with karigars, each karigar's balance and the orders at risk.
2. **Web:** Click **+ New gold entry** and type or say *"Ramesh la 50 gram 22 carat dila"*. The form fills itself. Send it for approval, and a QR challan appears.
3. **Mobile, Ramesh (9000000002):** Open the **Scan** tab, scan the challan on the laptop screen and tap **Approve**. The jeweller's dashboard updates.
4. **Web:** Open Anil's pending return. A warning shows that the wastage claimed is above the agreed amount. Approve it.
5. **Web:** Open an approved entry. There is no edit button, only **Request correction**. Ask to correct the weight.
6. **Mobile:** The correction request appears under **Entries → For you** (the tab shows a red count). The karigar taps **Agree**. The balance updates, and the original entry stays in the history marked as "Corrected".
7. **Web → Karigars → Ramesh → Verify ledger chain:** It shows ✓ All entries verified.
8. **Monthly settlement:** Shows the closing balance and a settlement proposal for each karigar.
9. **Offline, optional:** Turn on airplane mode on the phone and record a return. It's saved on the phone. Turn data back on and it syncs.

---

## How the trust model works

| Guarantee | How it's enforced |
|---|---|
| No one approves their own entry | `LedgerService::assertApprover`. The creator can't approve. |
| Approved entries never change | 1) A guard on the Eloquent model, and 2) **a database trigger** (PostgreSQL and SQLite) that blocks any UPDATE or DELETE on sealed columns, even through raw SQL. |
| Tampering is detectable | Each approved entry stores `sha256(prev_hash \| canonical_json(entry))`, chained per jeweller–karigar pair. `GET /api/ledger/verify` recomputes the chain. |
| Corrections are mutual | An amendment request must be approved by the other party. Approval creates a **reversal** plus a **corrected entry**, and the original stays in the history. |
| No rounding disputes | All weights are stored as **integer milligrams**. Fine gold = gross × fineness / 1000, rounded half-up. |
| Fair wastage | Every order has an agreed wastage %, fixed before any gold moves. Returns that claim more are flagged at approval time and in the monthly settlement. |
| Offline entries never duplicate | Each offline entry carries a `client_uuid`. `/sync/push` is idempotent. |

---

## Feature status

| # | Feature | Status |
|---|---|---|
| 1 | Digital gold ledger (issue, return, purity, fine gold, wastage, balances) | ✅ Built |
| 2 | Mutual approval and locked entries, with amendment flow | ✅ Built (DB triggers tested on PostgreSQL 16 and SQLite) |
| 3 | QR challans (generate, print, scan to approve) | ✅ Built |
| 4 | Voice/text → draft entry | ✅ Rule-based parser for English, Hindi and Marathi, in Latin or Devanagari script. Speech-to-text uses the phone's or Chrome's built-in engine (mr-IN / hi-IN). **Not yet:** photo/OCR input, and Bhashini or LLM parsing. `AiController` returns the same output shape, so either can be swapped in. |
| 5 | Multilingual | ✅ Mobile UI in English, Hindi, Hinglish and Marathi, picked on first launch. Notifications in English, Hindi and Marathi (Hinglish users get Hindi). Web dashboard is English only. |
| 6 | Monthly reconciliation and settlement proposal | ✅ Built (proposal only; neither party signs the statement yet) |
| 7 | Wedding-deadline risk | ✅ Rule-based, with a reason shown for each risk level |
| 8 | Karigar trust profile | ✅ Built from mutually approved records only. The karigar controls whether it's public. |
| 9 | Offline mobile | ✅ SQLite outbox and read cache, with auto-sync every 30 s and on resume |
| 10 | Analytics dashboard | ✅ Built |
| – | Push notifications | ⚠️ In-app notifications work, and the apps poll for them. The backend FCM sender works once `FCM_CREDENTIALS` is set. The Flutter app needs `firebase_messaging` and a Firebase project before it can receive pushes. |
| – | Auth | ⚠️ Phone + password (Sanctum tokens). New karigars start with the password `karigar123`. Use OTP login in production. |

---

## Tests

```bash
cd backend
php tests/standalone/run.php      # 63 checks on the core rules, no Laravel needed
php artisan test                  # full API flow: approve, amend, tamper detection, sync, voice
cd ../mobile && flutter test
```

`tests/Feature/GoldFlowTest.php` runs the demo flow through the API. It also checks that a direct SQL update on an approved row is blocked, and that the chain check catches the change if someone drops the trigger.

## Using PostgreSQL

Edit `backend/.env`:

```
DB_CONNECTION=pgsql
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=clearkarat
DB_USERNAME=postgres
DB_PASSWORD=secret
```

Then run `php artisan migrate:fresh --seed`.

---

## API reference

All routes are under `/api` and need `Authorization: Bearer <token>`, except login and register.

| Method | Path | Purpose |
|---|---|---|
| POST | `/auth/login` | `{phone, password}` → `{token, user}` |
| POST | `/auth/register` | New jeweller or karigar |
| GET/PATCH | `/me` | Profile, language, `fcm_token`, `profile_public` |
| GET | `/dashboard` | Totals, balances, pending counts, orders at risk, recent activity |
| GET/POST | `/partners` | Karigars (for a jeweller) or jewellers (for a karigar), with balances. POST adds a karigar. |
| GET | `/karigars/{id}/profile` | Trust profile |
| GET/POST | `/jobs` | Customer orders with an agreed wastage %. `?status=open&risk=high,overdue` |
| GET | `/jobs/{id}` | Order with its entries |
| PATCH | `/jobs/{id}/status` | `open`, `completed` or `cancelled` |
| GET/POST | `/transactions` | List (`?needs_my_action=1`, `status`, `type`, `partner_id`) or create (`type`, `karigar_id`/`jeweller_id`, `gross_weight_g`, `purity`, `wastage_g`, `job_order_id`, `submit`) |
| GET/PATCH/DELETE | `/transactions/{id}` | View; edit or delete a draft |
| POST | `/transactions/{id}/submit` · `/withdraw` · `/approve` · `/reject` | State changes |
| POST | `/transactions/{id}/amendments` | Request a correction to an approved entry |
| GET | `/amendments` | `?needs_my_action=1` |
| POST | `/amendments/{id}/approve` · `/reject` | Respond to a correction |
| GET | `/scan/{qr}` | Open an entry from its QR payload |
| GET | `/ledger/verify?partner_id=` | Recompute the hash chain |
| GET | `/reconciliation?month=2026-12` | Statements and settlement proposals |
| POST | `/ai/parse` | `{text}` → draft entry |
| POST/GET | `/sync/push` · `/sync/pull?since=` | Offline sync |
| GET/POST | `/notifications` · `/notifications/read` | In-app notifications |

Errors come back as `422 {"message": "..."}` with a plain-language reason, such as *"You recorded this entry, so the other party must approve it."*

---

## Code map

```
backend/app/Domain/            Framework-free rules (unit-tested standalone)
  Weight.php                   mg maths, fine gold, % of weight
  Purity.php                   karat ↔ fineness
  TransactionStatus.php        draft → pending → approved / rejected
  LedgerHasher.php             hash chain + verification
  DraftParser.php              voice/text → draft (en / hi / mr)
  ReconciliationCalculator.php monthly statement + proposal
  DeadlineRisk.php             wedding-deadline rules
backend/app/Services/LedgerService.php   create / approve / amend / seal: the only write path
backend/database/migrations/...protect_approved_transactions.php   DB immutability triggers
web/src/components/EntryForm.tsx         voice entry + QR challan
web/src/components/TransactionDrawer.tsx approve / reject / correction flow
mobile/lib/offline.dart                  SQLite outbox, cache, sync, UUIDs
mobile/lib/screens/scan.dart             QR scanning
mobile/lib/theme.dart                    colours and theme (blue header, gold accent, red/green gave/got)
mobile/lib/screens/khata.dart            home: gold held, waiting count, partners, orders with deadline risk
mobile/lib/screens/party.dart            one partner's khata with Gave / Got buttons and seal check
mobile/lib/screens/entries.dart          For you (approve) / All entries / unsynced queue
mobile/lib/screens/report.dart           monthly hisaab and settlement proposal
mobile/lib/screens/more.dart             profile, language, tools grid
```
