# Society Desk

Native Flutter society administration prototype with local SQLite storage. The first screen is the society list. No credentials or remote connections are required. Use fictional data only. Any person using this Windows profile can access the local records.

## Windows

Extract the entire release ZIP and run society_desk.exe. Keep data, DLLs and the executable together. The database lives at %LOCALAPPDATA%\SocietyDesk\society_desk.db. Back it up with the app closed. Demo data is inserted only on first creation.

To build from source use Flutter with Dart 3.14.2 or compatible, Visual Studio Desktop development with C++ and a Windows SDK.

~~~powershell
flutter pub get
flutter run -d windows
flutter test
dart analyze lib test integration_test
flutter build windows --release
~~~

The project CMake checks for a damaged SDK 26100 Windows.h header and uses local 22621 includes in that case. It does not change the system SDK.

## Walkthrough

1. Choose Demo Cedar Heights using the name or arrow. The dashboard opens with one sample ticket and four inactive members. Select Society returns to the list and clears the active scope.
2. Open Society, Buildings, Cedar Tower, Wings, A, Flat Details. Select a flat to inspect its linked people and charges. New societies need buildings, wings, flats, charges and allocations. Settings includes a setup checklist and Bill Posting.
3. Open Billing and Bill Generation for April 2026. Preview four bills of INR 3,000. Confirm posting. Reports includes Bill Register, Member Outstanding and Trial Balance.
4. Open a bill and record a receipt. Use INR 3,000 for A101 and INR 1,500 for A102. Outstanding becomes INR 7,500. Reverse the second receipt from Receipt Register to bring it to INR 9,000. Download Center uses the system print dialog for individual documents.
5. Select another society or year. Masters belong to the society. Transactions are scoped to its April–March financial year.

## Web (https://login.udiservice.com)

Target hosted website: **https://login.udiservice.com**

The app uses conditional storage wiring (`lib/data/storage.dart`):
- Desktop/mobile (`lib/data/storage_io.dart`) continues to use SQLite via `lib/data/local.dart`.
- Web (`lib/data/storage_web.dart`) uses browser `localStorage` under key `society_desk.societies.v1` (with an in-memory fallback if storage is blocked), seeded with demo data on first load.

Run locally or build the static bundle to merge and host at `https://login.udiservice.com`:

~~~powershell
flutter run -d chrome
flutter build web --release
~~~

Deploy the contents of `build/web/` to the web root of `https://login.udiservice.com` (configure SPA fallback to `index.html` if deep-linking routes). If hosting under a subpath instead of the domain root, pass `--base-href /your-path/`.

Note: Browser `localStorage` is per-browser demo storage without backend sync or authentication. Before production rollout on `https://login.udiservice.com`, swap `openRepository()` in `lib/data/storage.dart` to the authenticated backend API adapter.

## Architecture and Java migration

- lib/presentation contains Flutter screens, routing, input and document formatting.
- lib/application/workspace.dart holds selection and dispatches operations through SocietyRepository.
- lib/domain contains Dart entities, the repository contract, commands, validation and accounting rules. Monetary amounts use integer paise.
- lib/data/local.dart implements the contract using sqflite on Android and iOS and sqflite_common_ffi on Windows. Schema v1 stores one versioned JSON aggregate per society. Writes reload it in a transaction, compare revision, apply a command and commit atomically. This suits a small single-user prototype.
- lib/main.dart wires the adapter. A Java REST client should implement all, create and execute and replace the local adapter at startup. Map commands to authenticated endpoints using society ID, FY, expected revision and an idempotency key. Server code should independently validate permissions, recompute totals, enforce uniqueness and commit the journal. Replace local batch prediction with a server preview before multi-user use. No backend, sync or live-site import is enabled.

## Scope

See [functional results](QA-Results.md) for the 156 case records and [finding retests](BUG-FIX-REPORT.md) for the 33 source findings. The source has changed since earlier release bundles. Build from this checkout to test the fixes.

The local ledger supports signed openings, effective-date billing, oldest-first receipt allocation, member notes, statement matching and dated corrections. Year End Closing is a demonstration. Confirm retained surplus, open items and interest treatment with the accountant before using these rules in production. The reminder screen only previews text.

Local users and staff records do not authenticate anyone or restrict society access. Do not deploy this build with personal or financial records. Java authorization, tenant-scoped persistence, approved tax and statutory outputs, backup/restore and delivery integrations are still required.

For a Windows walkthrough with an isolated in-memory database run `flutter test --no-pub integration_test/app_test.dart -d windows -r expanded`. The regular test suite also uses a temporary SQLite file for reopen checks. Neither test path requires production credentials.
