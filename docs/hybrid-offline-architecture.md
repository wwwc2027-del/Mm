# Hybrid Offline Architecture — Ofuq ERP

## Goal
Prepare Ofuq ERP for hybrid operation: cloud-first when connected, with a branch-local server and durable offline operation during WAN outages, followed by controlled synchronization. This document is a design baseline only; it does not change production behavior.

## Verified baseline (2026-12-24)
- Production database is Supabase Postgres 17 in eu-west-1 and is ACTIVE_HEALTHY.
- The web app already registers a service worker and has a PWA manifest.
- The current service worker caches only the same-origin app shell. The Supabase JS client is loaded from jsDelivr, so a first-time/offline cold start is not self-contained.
- The app stores a working copy in localStorage and synchronizes JSONB module payloads through save_erp_module_data / save_erp_modules_atomic.
- Cloud synchronization uses updated_at/version checks and blocks conflicting writes, preserving a local conflict snapshot. It does not merge conflicting edits.
- The Android WebView app requires INTERNET permission; the README says sign-in and Supabase access require internet.
- No dedicated public-schema sync/offline/device/queue tables or sync/offline/idempotency routines were found in the initial read-only schema inspection.
- Critical operational vouchers also use dedicated Supabase tables/RPCs; localStorage module sync is not a substitute for their transactional behavior.

## Non-negotiable safety boundaries
- Do not change login/authentication flows as part of the initial offline foundation.
- Do not change IASINVT003, its routes, schema, posting, unposting, permissions, or UI.
- Do not change shared routing, permissions, or production database schema in the foundation phase.
- Do not deploy or merge to production without explicit approval.
- Never expose service-role keys or secrets in web/Android clients.
- Offline actions must never be shown as finally posted until the server confirms the atomic posting transaction.

## Target topology
1. Cloud control plane: current Supabase Auth, Postgres, RLS, Edge Functions, and audit remain authoritative.
2. Branch-local node: a secured on-prem server running a local API and local database; client devices connect over the company LAN.
3. Client offline store: IndexedDB for web/PWA and a durable local store for Android, scoped by workspace, branch, user, and device.
4. Sync coordinator: durable outbox/inbox, idempotency keys, ordered event delivery, retry/backoff, server acknowledgements, conflict quarantine, and audit correlation.
5. Cloud relay: authenticated, server-to-server synchronization with device registration, scoped credentials, encryption, and revocation.

## Data and transaction rules
- Assign every offline-created operation a globally unique operation_id/idempotency key and immutable device_id, workspace_id, branch_id, actor_id, created_at, and schema_version.
- Keep offline drafts and pending-post requests separate from authoritative posted records.
- On reconnect, replay operations in deterministic order; the server validates permissions, accounting period, sequence allocation, stock availability, account mappings, and business rules inside database transactions.
- The server must deduplicate repeated operation_ids and return the original result for retries.
- If an operation cannot be accepted, quarantine it with a human-readable reason; never silently overwrite newer cloud data.
- Concurrent stock/finance posting from multiple disconnected sites cannot be guaranteed to succeed simultaneously. Define branch ownership/reservation rules and reject or resolve collisions explicitly.
- Use server-issued official document numbers, or formally reserved non-overlapping number ranges per branch/device; local provisional numbers must be visibly marked provisional.
- Preserve audit history for creation, local edits, queued posting, sync attempts, acceptance/rejection, and reversal.

## Delivery phases
### Phase 0 — Read-only assessment (current)
Inventory app entry points, PWA cache behavior, Android packaging, auth/session behavior, existing RPCs, RLS, voucher data models, and deployment pipeline. Produce a dependency map and risk register.

### Phase 1 — Isolated offline foundation (non-production)
Add a dedicated local persistence/outbox abstraction and sync status model in a feature branch. Cache all required app assets and pinned dependencies locally. Add connectivity handling and a visible state model: Online, Local-only, Syncing, Conflict, Rejected. Do not enable offline financial posting yet.

### Phase 2 — Local server and device identity
Package a local API/database service with secure setup, backups, TLS on LAN, device registration/revocation, health checks, and update/rollback procedures. Validate installation on a test server before production use.

### Phase 3 — Safe sync protocol
Implement authenticated, idempotent push/pull endpoints, cursor-based change feeds, conflict quarantine, retry/backoff, schema versioning, and reconciliation reports. Test duplicate delivery, interrupted sync, simultaneous edits, clock drift, and restore.

### Phase 4 — Module-by-module offline enablement
Start with low-risk reference data and drafts. Then enable operational transactions one module at a time. Financial and inventory posting require server-validated atomic replay and explicit acceptance/rejection; never optimistic final posting.

### Phase 5 — Pilot and acceptance
Pilot one branch and a small set of devices. Test WAN outage, LAN outage, device loss, server restart, duplicate replay, concurrent stock issue, accounting period closure, backup/restore, permission revocation, and reconciliation. Only then consider wider rollout.

## Acceptance criteria
- A cold start works with WAN disconnected after the app has been installed and provisioned.
- Authorized users can access only locally provisioned data within their workspace/branch scope.
- Pending work survives browser/app restart and local server restart.
- Every operation is applied at most once in the authoritative cloud database.
- No voucher is displayed as officially posted until the cloud/local authority has committed it and the result is acknowledged.
- Conflicts and rejected operations are visible and recoverable without data loss.
- Backup/restore and device revocation are tested.
- Existing cloud-only behavior remains unchanged until the user explicitly approves a production rollout.

## Open deployment inputs (needed before physical installation)
- Number of branches and approximate concurrent users per branch.
- Whether every branch needs its own local server or only headquarters.
- Preferred server operating system and available hardware/network/UPS.
- Expected maximum offline duration and whether multiple branches may post the same inventory/accounting scope while disconnected.
