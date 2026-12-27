# Ofuq ERP integration branch — feature reconciliation matrix

Snapshot: 2026-12-27 UTC  
Integration branch: `integration/ofuq-erp-reconcile-2026-12-27`  
Base: `refine-ui-pilot` at `b45c35de2c5742374ab90a932ab07e9e899cb71c`

## Operating rules

- This is an isolated preparation branch only. Do not merge to `main`, `refine-ui-pilot`, Render, or Cloudflare Pages without explicit approval.
- Preserve every source branch and commit until reconciliation, build, and acceptance tests pass.
- Do not modify login, platform-owner identity/bootstrap/password, IASINVT003 posting logic, production data, production RLS, or production migrations during this preparation phase.
- Treat browser/local cache and `localStorage` as non-authoritative; verify server persistence and workspace/branch scoping.
- A full-screen page, an in-page modal, and a separate browser window are three different behaviors. Do not label one as another.

## Verified application layout

| Area | Evidence | Finding | Required handling |
|---|---|---|---|
| Legacy root app on `main` | `main:index.html`, blob `b78cbdc0f5e80ee84086559806e365d103b59f8f`, 534,177 chars | Contains the 18-commit IASINVT003 Onyx Pro sequence, including final hardening commit `54e7f5d2098272e385e7085eb9213e6bd56b3efc`. | Preserve as a source line; compare function-by-function before porting. |
| Root app on `refine-ui-pilot` | `refine-ui-pilot:index.html`, blob `0263f7516fc0eb23f9346cb7b5da4210f020699d`, 464,424 chars | Older root-level copy; does not contain IASGLT004/IASGLT005 identifiers in its literal text. | Do not assume this root file is the current classic ERP UI. |
| Nested classic ERP app | `refine-ui-pilot:refine-ui-pilot/index.html`, blob `f93808af38ab0f03f6079cf4d69141d3ff5530d0`, 1,003,239 chars | Contains IASINVT003, IASGLT004, IASGLT005, `openVoucherModal`, and three `window.open` occurrences. | This is the strongest current source for the integrated classic voucher UI; inspect exact popup use before changing it. |
| Refine React pilot | `refine-ui-pilot/src/*`, PR #1 | Separate React/Refine read-only pilot. `src/main.tsx` blocks create/update/delete/custom writes. PR #1 remains open/draft and its description says not deployed. | Keep distinct from the classic ERP monolith; do not make it the production replacement without a separate approved migration plan. |

## Voucher window behavior

The nested classic ERP source defines `openVoucherModal(cfg)`. It hides existing children under `#view`, appends a `.gl-voucher-modal-host`, and pushes the screen onto an in-page stack. This is an in-page modal/full-workspace host, not proof that IASGLT004 or IASGLT005 opens in a new browser window.

The three `window.open` occurrences must be inspected individually; at least one confirmed occurrence is the second-print-form flow for IASINVT003. It is not evidence that receipt/payment vouchers open as separate browser windows.

Preserve:
- IASGLT004 receipt tables, sequences, permissions, journal integration, post/unpost logic.
- IASGLT005 payment tables, sequences, permissions, journal integration, post/unpost logic.
- Separate permission checks and workspace/branch ownership.
- The user's desired independent-window behavior as a distinct UI requirement, to be implemented only after session, popup-blocker, refresh, mobile, and authorization tests are designed.

## IASINVT003 source reconciliation

The 18 commits on `main` absent from `refine-ui-pilot` form the documented Onyx Pro hardening line. The nested classic ERP app contains an extensive IASINVT003 implementation, including save, post, unpost, readiness, cost, and permission references. Similar identifiers alone do not prove code equivalence.

Before changing IASINVT003:
1. Compare the final main implementation against the nested classic implementation by named functions and SQL RPC contracts.
2. Preserve atomic posting, stock-balance locks, no-negative-stock checks, duplicate prevention, reversal-cycle handling, and separate unpost permission.
3. Run the isolated mobile smoke suite from `test/playwright-iasinvt003`; remember it checks direct route/login gate/refresh/errors only and does not exercise authenticated save/post/unpost.
4. Do not edit the screen or production schema in this reconciliation branch until the comparison and test plan are reviewed.

## Security and account administration

| Work | Current evidence | Status |
|---|---|---|
| Owner reserved number `900000001` | Current nested auth provider calls `erp-owner-numeric-login` for this number; owner-specific migration/function files exist. | Preserve; do not reset or modify credentials. |
| IASADM user administration prototype PR #45 | Isolated test Supabase project `uvozbdhhxfepehfoybly`; PR notes say bootstrap/CRUD/permission read-back and browser/mobile tests were blocked or unverified. | Do not merge wholesale or point it at production. |
| User 1004 one-time login PR #74 | Open, not deployed, no verified live login tests. | Keep disabled until owner-only issuance, expiry, one-use, and password-login fallback tests pass. |
| Stock read permissions PR #73 | Open security draft; PR description records unintended reads of 563 chart-of-accounts rows and an active branch by user 1. | Reproduce and fix on disposable DB branch; no production migration now. |
| Guest link PR #79 | Open and implements 30-second guest viewing window. | Conflicts with later user direction; do not merge or revive as-is. |
| One-time visitor/user-launch migrations | Present in nested migration folder, timestamps 2026-12-24. | Verify exact expiry and one-use behavior against latest requirements before enabling. |

## Preserved automated test assets

- `test/playwright-iasinvt003`: mobile Chromium smoke tests only; unauthenticated route, login gate, refresh, page errors, same-origin 5xx. No record mutations and no real handset test.
- `playwright-setup`: IASGLT004 layout/login measurements; requires dedicated non-owner `ERP_TEST_USER` and `ERP_TEST_PASSWORD` secrets. Does not mutate ERP records.
- Neither suite is integrated into the current `refine-ui-pilot` tree. Do not claim end-to-end posting/accounting tests have passed.
- PR #7 integrations status panel says its build was not yet run. PR #2 is classic finance screen styling and must be compared against current receipt/payment screens before reuse.

## Next work gates

1. Build a function-level IASINVT003 comparison (main final hardening vs nested classic app); no source change until equivalence/gaps are clear.
2. Map IASGLT004/IASGLT005 data and UI actions, including whether a true separate browser window is required and how the session is shared.
3. Reconcile migration histories and deployed database state read-only; do not apply production migrations.
4. Reproduce PR #73 RLS findings on a disposable database branch and draft least-privilege policies with regression cases.
5. Test user administration only against its dedicated test project; preserve owner access.
6. Integrate the preserved Playwright suites into a dedicated non-production validation workflow only after reviewing secrets and targets.
7. Produce a final diff and acceptance report before any merge/deployment request.

## Explicitly not done

- No code from `main` has been copied into this branch yet.
- No pull request has been merged or closed.
- No SQL migration has been applied.
- No production data, login, owner credentials, Render, or Cloudflare settings have been changed.
- No build or browser test has been run by this reconciliation branch.
