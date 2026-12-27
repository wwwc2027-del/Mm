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

## Live Supabase snapshot — read-only, 2026-12-27

- Project `yxmgswnywqimaekfsbhe` is `ACTIVE_HEALTHY` on PostgreSQL 17.12. No database write, migration, Edge Function deployment, or Auth setting change was made.
- Production migration ledger reports 107 applied migrations. The current Git tree contains 39 migration SQL files total (15 under root `supabase/migrations/`, 24 under `refine-ui-pilot/supabase/migrations/`). The source file set does not match the deployed ledger one-to-one by filename/version. This is a migration-history reconciliation blocker: do not run `db push`, `migration repair`, or apply any migration until every deployed version is mapped to its exact SQL source or explicitly marked unrecoverable/renamed.
- The repository tree has a nested `refine-ui-pilot/supabase/config.toml`, but no root-level `supabase/config.toml` was found in the inspected tree. The two migration directories must not be combined or run from an assumed working directory.
- Nine Edge Functions are active in production. Exact source matches were confirmed for `erp-admin-users` v54, `erp-effective-permissions` v7, `erp-visitor-link` v1, `erp-user-launch-link` v2, `erp-license-status` v1, and `erp-owner-license-admin` v1.
- Production `erp-owner-numeric-login` v5 differs from the repository copy: live code allows both `https://ofuq-erp.onrender.com` and `https://ofuq-erp.pages.dev`, and explicitly rejects an inactive owner access row. The repository copy allows only Render and does not include the same active-state rejection. Keep the live behavior as the preservation baseline; do not redeploy the stale repository copy.
- Production `erp-ai-assistant` v9 differs from the repository copy: the repository adds a service-role workspace/license-active check, while the live v9 source does not contain that block. Do not assume the repository source is what is serving production. Review the behavioral/security difference before any deployment.
- Production `erp-send-email` v7 is active but its source file is absent from the current Git tree. Its exact deployed `index.ts` was preserved in `recovery/live-edge-functions/2026-12-27/erp-send-email/index.ts`.
- Exact deployed snapshots were also preserved separately (not in a deployable Supabase functions path): `recovery/live-edge-functions/2026-12-27/erp-owner-numeric-login/index.ts` and `recovery/live-edge-functions/2026-12-27/erp-ai-assistant/index.ts`. These are recovery references, not deployment instructions. No literal API key or JWT token was found in the three snapshots.
- Current Security Issues report shows 16 warnings for authenticated execution of SECURITY DEFINER functions and a warning that leaked-password protection is disabled. The 16 RPC warnings are not, by themselves, proof of an exploit: each intended RPC must be checked for explicit identity, workspace, branch, and action authorization. Do not revoke grants indiscriminately; preserve intended user-facing RPCs and separately review their bodies/ACLs.
- The live public table inventory reports RLS enabled on all returned public tables. The active dataset includes 563 chart-of-accounts rows, 3 receipt headers, 0 payment headers, 0 stock-issue headers, 1 journal header with 2 lines, 1 workspace, and 1 branch. These counts are a snapshot only, not a functional test.
- Auth leaked-password protection was only observed as disabled; it was not enabled or changed in this audit.

## Production source snapshots and parity

| Function | Live version | verify_jwt | Repository parity |
|---|---:|---:|---|
| `erp-admin-users` | 54 | false | Exact match |
| `erp-effective-permissions` | 7 | true | Exact match |
| `erp-visitor-link` | 1 | false | Exact match |
| `erp-user-launch-link` | 2 | false | Exact match |
| `erp-license-status` | 1 | true | Exact match |
| `erp-owner-license-admin` | 1 | true | Exact match |
| `erp-owner-numeric-login` | 5 | false | Different; live snapshot preserved |
| `erp-ai-assistant` | 9 | true | Different; live snapshot preserved |
| `erp-send-email` | 7 | true | Missing from repository; live snapshot preserved |

## Newly preserved production artifacts

- `recovery/live-edge-functions/2026-12-27/erp-owner-numeric-login/index.ts` — production v5 snapshot.
- `recovery/live-edge-functions/2026-12-27/erp-ai-assistant/index.ts` — production v9 snapshot.
- `recovery/live-edge-functions/2026-12-27/erp-send-email/index.ts` — production v7 snapshot.
- These files live under `recovery/`, outside `supabase/functions/`, so they are not deployable by normal Supabase CLI discovery.

## PR #73 — current production re-check

- PR #73 is not safe to merge verbatim. Its old description says user 1 could read all 563 chart rows and the branch row. A fresh read-only RLS simulation using user 1's actual auth UUID on 2026-12-27 returned 0 rows for `chart_of_accounts`, `erp_branches`, `iasglt004_receipts`, `iasglt005_payments`, `stock_balances`, `stock_movements`, `erp_module_data`, and `erp_workspaces`. Therefore those two original exposure claims are stale against the current production state.
- Current live `chart_accounts_read_permission` policy allows `accounts.view OR accounting.view`, which is newer than the PR #73 SQL (which would replace it with `accounts.view` only). Do not apply that older policy verbatim; it could remove valid accounting access.
- Current live `erp_branches_iasglt004_scoped_read` policy requires `a.branch_id = erp_branches.id`, so a NULL branch assignment does not expose branch rows. The policy does not explicitly require `erp_branches.is_active = true`; review whether inactive branch visibility should also be denied.
- A remaining branch-scope weakness is confirmed in both live helpers `private.iasglt004_can` and `private.iasglt005_can`: they accept `(a.branch_id is null OR a.branch_id = p_branch)`. User 1 currently has `branch_id = NULL`; a simulated call returned `iasglt005_can(...,'view') = true` and `has_stock_issue_permission(...,'stock_issue_view') = true`. This is not proof that payment rows are currently exposed (the table currently has zero rows), but it means a branch-unassigned user with payment permission can pass the helper for a supplied branch ID.
- Recommended narrow fix to validate: require non-null `p_workspace` and `p_branch`, then require active membership with `a.branch_id = p_branch` in both receipt and payment helpers. Preserve the platform-owner bypass. Keep the current `accounts.view OR accounting.view` chart policy. Do not claim stock branch isolation: `stock_balances` and `stock_movements` currently have no branch identifier, as PR #73 itself notes.
- No production changes were made. The proposed Supabase development branch `erp-reconcile-security-test-2026-12-27` was not created because Supabase requires cost approval. The quoted compute cost is USD $0.01344 per hour; user approval is required before creating it.

## IASINVT003 function-level comparison — main vs nested classic app

- The root `main:index.html` and nested `refine-ui-pilot/index.html` are not interchangeable copies. The root `main` implementation has `inventoryIssueSave` and `inventoryIssuePost` but lacks the nested app's `inventoryIssueUnpost` function; the root delete flow has no matching explicit `inventoryIssueCan('stock_issue_delete')` guard, and its toolbar builder does not derive action availability from granular `stock_issue_*` permissions.
- The nested classic app includes permission checks for create/edit/delete/print/post in `inventoryIssueShell`, checks `stock_issue_post` in `inventoryIssuePost`, calls `get_stock_issue_readiness` before posting, and implements `inventoryIssueUnpost` through `unpost_stock_issue_order` with the distinct `stock_issue_unpost` permission.
- Both versions call `save_stock_issue_order` and `post_stock_issue_order`, but the nested implementation contains more complete UI/server readiness and unpost controls. Do not overwrite the nested implementation with root `main:index.html` just because main has the 18 Onyx Pro commits.
- Reconciliation rule: preserve the 18-commit main UI lineage as historical visual reference, but keep the nested implementation's later permission and unpost behavior as the stronger functional baseline unless a function-by-function diff proves a specific main-only visual correction is missing. IASINVT003 remains excluded from edits in this phase.

## Render deployment snapshot and Cloudflare readiness

- Render service `ofuq-erp` (`srv-dci4t856e07s73a684sg`) is configured as a static site from repository `wwwc2027-del/Mm`, branch `refine-ui-pilot`, root directory `refine-ui-pilot/`, build `npm install && npm run build`, publish directory `dist`, auto-deploy enabled.
- Render currently reports the service as suspended by billing. Its latest live deploy is commit `82b5bdbd83081c2bdacb292560aca49c3edcd753` from 2026-12-24. The current `refine-ui-pilot` HEAD `b45c35de2c5742374ab90a932ab07e9e899cb71c` is two commits ahead: `1dec14405f5f6f3904c06765c5d07459516a180a` (IASADM005 catalog/permission alignment) and `b45c35de...` (numeric owner login from Cloudflare Pages). No resume, redeploy, or configuration change was made.
- Render's configured root directory is the nested `refine-ui-pilot/` folder. Its `index.html` is the classic 1 MB Arabic ERP monolith (13 script tags, no React root element, no `src/main.tsx` reference). The React/Refine source under `src/` is not directly mounted by that HTML file. Do not mistake the React read-only prototype source for the running ERP UI.
- The current `refine-ui-pilot` SQL file `20261226010000_align_chart_and_manual_journal_permissions.sql` is byte-for-byte the same SQL statement as the production migration ledger entry `20261226170640_align_chart_and_manual_journal_permissions`; the differing version strings are a filename/history mismatch, not different SQL content.
- Live `erp-owner-numeric-login` v5 explicitly allows both Render and `https://ofuq-erp.pages.dev`; however live `erp-visitor-link` v1 and `erp-user-launch-link` v2 still set CORS origin only to `https://ofuq-erp.onrender.com`. If Cloudflare Pages is the browser origin, visitor and user-launch link requests may fail CORS until those functions are updated and deployed through an approved release.
- Do not resume Render or trigger a deploy during this reconciliation. The service is suspended for billing and the user has not approved a deployment.
