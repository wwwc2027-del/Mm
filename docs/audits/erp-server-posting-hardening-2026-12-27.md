# ERP server posting and security audit checkpoint

Date: 2026-12-27
Repository: wwwc2027-del/Mm
Branch: work/erp-server-posting-hardening
Baseline: b45c35de2c5742374ab90a932ab07e9e899cb71c
Supabase project: yxmgswnywqimaekfsbhe

## Scope and safety

Read-only inspection only. No production SQL changes, migrations, deployments, authentication changes, or IASINVT003 changes were made during this audit.

## Verified findings

1. The live Supabase project is ACTIVE_HEALTHY (Postgres 17.12).
2. The database migration history includes the atomic module-save, module concurrency protection, IASINVT003 atomic posting/unposting, receipt/payment workflows, and permission hardening migrations.
3. The live `save_erp_modules_atomic(uuid,jsonb,jsonb)` function is SECURITY INVOKER. It checks authenticated identity, limits module keys, validates JSON object payloads, and uses expected `updated_at` versions to reject concurrent overwrites. The `erp_module_data` RLS policies separately enforce module view/create/edit/delete/post/unpost permission checks.
4. Important limitation: atomic persistence of client-supplied module snapshots is not the same as server-side business validation of an invoice posting. The current purchase and sales invoice posting logic in `index.html` calculates journal lines, stock moves, costs, and posted flags in the browser, then calls the atomic module-save routine. A modified client could attempt to submit a fabricated but permission-authorized module payload unless business invariants are enforced separately on the server.
5. Purchase invoice posting currently validates supplier, posting accounts, positive quantities/costs, detail total vs invoice amount, duplicate journal number, journal balance, and weighted-average cost in browser code. It then appends stock movements and a journal and saves accounting/stores/purchases together.
6. Sales invoice posting currently validates customer, item quantities/prices, available stock (including aggregated repeated item lines), recomputed invoice total, duplicate journal number, account leaf/nature/currency checks, journal balance, cost of goods sold, and stock movements in browser code. It then saves accounting/stores/sales together.
7. Supabase Security Advisor reports seven RLS-enabled tables with no policies: `erp_document_sequences`, `erp_platform_control`, `erp_user_groups`, `erp_user_launch_links`, `erp_visitor_links`, `iasglt004_receipt_sequences`, and `iasglt005_payment_sequences`. Read-only privilege inspection showed no direct `anon` or `authenticated` table grants for these tables; most are restricted to service_role/postgres. This is not evidence of public exposure. Keep them closed unless a documented access path requires otherwise.
8. Security Advisor reports 16 SECURITY DEFINER functions executable by authenticated users. Inspection confirmed `anon` cannot execute the reviewed functions. The authenticated-executable functions are intended RPCs, but must be individually checked for identity, workspace/branch scoping, permission checks, locked search_path, and safe input validation before changing grants or security mode. Do not blanket-revoke or convert them to SECURITY INVOKER.
9. Performance Advisor also reports RLS initplan, multiple permissive policy, duplicate-index, and unused-index notices. These are follow-up optimization items, not reasons for immediate production changes.

## Next implementation plan (branch only)

1. Map the exact JSON payload structures and the purchase/sales return workflows, including how warehouse identity and inventory quantities are represented.
2. Design dedicated server-side posting RPCs that derive the workspace from authorized membership, lock the relevant module rows/items, revalidate the source invoice and account mappings, recalculate totals/costs, reject duplicate posting cycles, and update the required module payloads atomically with expected-version checks.
3. Add idempotency and uniqueness protections for source document + posting cycle; ensure the journal debits equal credits and inventory cannot go negative under concurrent posting.
4. Keep unposting as a separate permission and implement auditable reversal semantics; never delete posted journals or movements.
5. Add SQL-level tests for duplicate requests, concurrent posting, insufficient stock, invalid account mapping, cross-workspace access, unbalanced journals, stale versions, and rollback on any failure.
6. Integrate the RPC calls into the UI only after the server contract and tests are reviewed.
7. Do not alter login, owner bootstrap, IASINVT003, production migrations, or deployment configuration as part of this workstream without a separate explicit approval.

## Return workflow findings

- Sales and purchase returns are also posted in the browser through `postReturn(kind,id)`, then saved as a multi-module atomic snapshot. The browser checks the source invoice is posted, the return quantity against the remaining source quantity, and (for purchase returns) current stock; it creates the reversal journal and stock movement locally.
- Sales returns restore stock and reverse revenue/customer balance plus COGS/inventory using the stored return cost. Purchase returns remove stock, reduce supplier balance and inventory, and recalculate the item's weighted-average cost in the browser.
- The return quantity limit, current stock check, and return journal uniqueness therefore also need server-side locking and validation. A concurrent return or altered client payload must not over-return an invoice or remove unavailable stock.
- Return settlements are a separate workflow and must be included in the later end-to-end test matrix so refund/collection totals cannot exceed the posted return balance.

## Outstanding verification

- Complete inspection of all 16 SECURITY DEFINER function bodies and their grants.
- Inspect exact sales/purchase return data shapes and current posting/unposting behavior.
- Confirm the repository branch head and CI status before implementation commits.
- Build isolated tests without applying migrations to the production project.


## Additional SECURITY DEFINER review (2026-12-27)

The follow-up review inspected permission helpers and stock-opening / stock-issue routines:

- The reviewed public permission-management functions `erp_save_user_permissions` and `erp_save_group_permissions` are not executable by `anon` or `authenticated`; their ACLs show postgres/service_role only. The user-permission function checks that the supplied actor is the configured platform owner, but because the RPC is not exposed to authenticated clients this supplied actor parameter is not directly user-spoofable through the public API. Keep this grant boundary intact.
- `private.has_stock_issue_permission` derives the actor from `auth.uid()`, checks active workspace membership, supports explicit per-user/group grants, and is executable by authenticated users only within the private schema's intended call path. It uses an empty search_path and schema-qualified object references.
- `save_stock_issue_order` is executable by authenticated users and checks `auth.uid()`, workspace-scoped create/edit permissions, rejects client-supplied posted=true, and writes the header/items in one transaction. It is separate from the client-side invoice posting path; do not change it in this workstream.
- `set_stock_balance_opening` and `set_stock_opening_valuation` are authenticated-executable SECURITY DEFINER routines. Both derive the user from `auth.uid()` and check `private.can_manage_stock_issues`; the latter locks the balance row and prevents valuation changes after non-opening movements. The helper `can_manage_stock_issues` allows the explicit `stock_issue_manage_accounts` permission in addition to owner/workspace-owner/unrestricted-admin paths. This permission mapping should be checked against the intended authorization matrix before any change; no grant or function was changed.
- Trigger functions such as reserved-owner-number enforcement, audit immutability, module-change audit, and stock-issue contiguous numbering are not directly executable by anon/authenticated. They are trigger-only and should not be treated as user-callable RPC endpoints.
- All inspected SECURITY DEFINER routines used an explicit search_path setting; routines using `public, pg_temp` keep pg_temp last. Continue the remaining function-by-function review rather than blanket-changing SECURITY DEFINER or grants.

No production changes were made. This review is observational and does not establish that every edge case has passed runtime tests.


## SECURITY DEFINER inventory reconciliation

A complete catalog query on 2026-12-27 found 26 SECURITY DEFINER functions in the public schema (not 16). The earlier figure of 16 refers to the Security Advisor finding set, not the full public-schema catalog; the audit wording should not be interpreted as the total count. Across the full catalog, `anon` has no EXECUTE privilege on any of the 26. Authenticated EXECUTE is present only on intended user-facing RPCs (including stock issue, receipt/payment, manual journal, and inventory setup routines); trigger-only and administrative permission-write functions are not granted to authenticated. All 26 have explicit function-level search_path settings. The remaining review should prioritize each authenticated RPC's workspace derivation, permission key, row locking, and input validation.

One authorization-matrix item is flagged for product-owner review, not immediate code change: `set_stock_balance_opening` and `set_stock_opening_valuation` use `private.can_manage_stock_issues`, whose current logic includes the dedicated `stock_issue_manage_accounts` permission. Confirm whether that permission is intended to authorize opening-balance creation and valuation, or whether separate inventory-opening permissions are required. No change was made because changing this mapping could affect live inventory workflows.


## Branch-scope review of live RPCs (2026-12-27)

- `iasglt004_receipt_action` derives workspace/branch/year from the locked receipt row for existing documents, checks active `erp_user_access` membership for that workspace and either global or matching branch access, validates that the branch belongs to the workspace and is active, then calls the action-specific permission helper. This is a sound scope pattern for existing receipt operations.
- `manage_manual_journal` locks and derives the workspace from an existing journal row and checks action-specific manual-journal permissions. However, the helper `private.has_manual_journal_permission` accepts only a workspace ID and action; the reviewed function does not visibly validate that a supplied `branch_id` belongs to that workspace or that the caller is assigned to that branch. For new and edited journals, this should be closed by server-side branch ownership and membership checks before writing. This is a confirmed review finding; no production change was made.
- The same manual-journal routine correctly recomputes debit/credit totals from submitted lines, requires a positive balanced journal, verifies active/postable chart accounts within the workspace, and locks an existing journal row. However, the post/unpost actions should be separately reviewed for branch-level authorization and reversal idempotency.
- `post_stock_issue_order` and `unpost_stock_issue_order` derive workspace from the locked order and call dedicated post/unpost permission helpers. Posting locks relevant stock balance rows and rejects insufficient/unvalued stock; unposting requires a reason, verifies the original journal/movements, checks for later stock movements, creates a reversal journal and restores stock. Preserve this workflow and its permission separation; IASINVT003 remains out of scope for edits.
- The receipt action uses a cycle-specific reversal journal and rejects an existing reversal for that cycle. It restores the receipt to draft after unposting. This is a useful reference pattern for future invoice posting RPCs.
- Important remaining test: confirm that journal reversal and branch checks remain correct under concurrent calls and branch reassignment. Read-only source inspection is not a substitute for runtime tests.

