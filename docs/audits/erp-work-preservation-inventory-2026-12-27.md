# Ofuq ERP — preservation inventory

Snapshot date: 2026-12-27 (UTC). Inventory recorded on isolated work branch. No merge, deploy, production migration, or production data mutation was performed.

## Repository anchors
- Repository: wwwc2027-del/Mm — https://github.com/wwwc2027-del/Mm
- Default branch `main`: `54e7f5d2098272e385e7085eb9213e6bd56b3efc`
- Development branch `refine-ui-pilot`: `b45c35de2c5742374ab90a932ab07e9e899cb71c`
- Isolated work branch before inventory update: `8690dbe0f06a93e8d0dde389077c81a82376e24d`.
- Branches: 92; PRs: 86; merged (merged_at present): 78; open: 7; closed without merge: 1.

## Ancestry findings
- PR #62 / IASGLT005 merged at `3ee563211acace2520329bd0437aba200c7af60c`. It is an ancestor of `refine-ui-pilot` HEAD `b45c35de2c5742374ab90a932ab07e9e899cb71c`; 44 commits followed it. Payment voucher is therefore present in this development branch history.
- The audit branch is based on `refine-ui-pilot` and its earlier five commits changed only the audit report.
- `main` and `refine-ui-pilot` diverge: 515 commits ahead on refine, 18 behind main, common ancestor `faff5b40c33d204f0609a69b1832e723df1df98b`. Do not merge/reset without full reconciliation.
- The `merge_commit_sha` field can be populated even for an open PR in this API response. Merge status in this ledger is determined by `merged_at`, not that field.

## Open PRs (not merged)
- #1 — Add isolated Refine UI pilot for Ofuq ERP; base=`main`; head=`refine-ui-pilot`; branch tip=`b45c35de2c5742374ab90a932ab07e9e899cb71c`; https://github.com/wwwc2027-del/Mm/pull/1
- #2 — إضافة واجهات كلاسيكية لشاشتي الأرصدة الافتتاحية وسندات الصرف; base=`main`; head=`classic-finance-screens`; branch tip=`27f2b7701cf6f73bd684022ddc87c8b1c75e44a8`; https://github.com/wwwc2027-del/Mm/pull/2
- #7 — Add unified Ofuq ERP integrations status hub; base=`refine-ui-pilot`; head=`feature/build-a-unified-ofuq-erp-integrations`; branch tip=`af4e256f9074832013763c6c38be4f5d20f62dde`; https://github.com/wwwc2027-del/Mm/pull/7
- #45 — Build isolated system administration UI; base=`refine-ui-pilot`; head=`feature/admin-permissions-ui-isolated`; branch tip=`12da3d9f9bb07be88e73ff9a63b7adcf27c813c0`; https://github.com/wwwc2027-del/Mm/pull/45
- #73 — Tighten stock balance and movement read permissions; base=`refine-ui-pilot`; head=`security/stock-read-permission-tightening`; branch tip=`61c6e24f71fe28654a118cd12ebed89d230fab46`; https://github.com/wwwc2027-del/Mm/pull/73
- #74 — Add owner-issued one-time login link for user 1004; base=`refine-ui-pilot`; head=`feature/one-time-login-link-user-1004`; branch tip=`2f1dd044725280ebfd93ce44043bd9adad14b5b1`; https://github.com/wwwc2027-del/Mm/pull/74
- #79 — Add secure one-time 30-second guest link; base=`refine-ui-pilot`; head=`feature/one-time-guest-link`; branch tip=`00c746043f14d498c5c037ebfdefed7cf1f6efbb`; https://github.com/wwwc2027-del/Mm/pull/79

## Closed without merge
- #46 — Safe integration of PR #45 changes (preserve login and IASINVT003); base=`refine-ui-pilot`; head=`integration/pr-45-safe-merge`; branch tip=`c45be53cb1fe5e4781a4470ec9487dee14c8b538`; https://github.com/wwwc2027-del/Mm/pull/46

## Complete PR ledger
- #1 | OPEN | Add isolated Refine UI pilot for Ofuq ERP | base=`main` | head=`refine-ui-pilot` | tip=`b45c35de2c5742374ab90a932ab07e9e899cb71c` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/1
- #2 | OPEN | إضافة واجهات كلاسيكية لشاشتي الأرصدة الافتتاحية وسندات الصرف | base=`main` | head=`classic-finance-screens` | tip=`27f2b7701cf6f73bd684022ddc87c8b1c75e44a8` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/2
- #3 | MERGED | IASINVT003: فتح استعراض السند في شاشة مستقلة كاملة | base=`main` | head=`iasinvt003-fullscreen-voucher` | tip=`cbffdcac5ac8a624137ec12eff9d886d942d97ba` | merged_at=2026-12-17T22:04:08Z | https://github.com/wwwc2027-del/Mm/pull/3
- #4 | MERGED | IASINVT003: استكمال واجهة أمر الصرف المخزني بأسلوب كلاسيكي | base=`main` | head=`iasinvt003-classic-complete` | tip=`849c3187f73663ee89443d866cd3815156d457f8` | merged_at=2026-12-17T22:15:58Z | https://github.com/wwwc2027-del/Mm/pull/4
- #5 | MERGED | IASINVT003: استكمال نموذج السند الكامل وشريط العمليات | base=`main` | head=`iasinvt003-voucher-editor-polish` | tip=`b562aa6aa3698d6a0bfd06bbf667f601c96c094c` | merged_at=2026-12-17T22:16:37Z | https://github.com/wwwc2027-del/Mm/pull/5
- #6 | MERGED | Integrate secure Resend email into Ofuq ERP pilot | base=`refine-ui-pilot` | head=`feature/resend-email` | tip=`eebf607d2c332afe1552339fe3747aa41dcbfcd8` | merged_at=2026-12-17T23:20:43Z | https://github.com/wwwc2027-del/Mm/pull/6
- #7 | OPEN | Add unified Ofuq ERP integrations status hub | base=`refine-ui-pilot` | head=`feature/build-a-unified-ofuq-erp-integrations` | tip=`af4e256f9074832013763c6c38be4f5d20f62dde` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/7
- #8 | MERGED | Apply Onyx Pro classic layout to IASINVT003 | base=`main` | head=`feature/iasinvt003-onyx-pro-layout` | tip=`44972360e875c53b4868be1be8b98b2f20cc24ce` | merged_at=2026-12-17T23:39:24Z | https://github.com/wwwc2027-del/Mm/pull/8
- #9 | MERGED | Harden IASINVT003 editor workflow | base=`main` | head=`feature/iasinvt003-editor-safety` | tip=`107eab7a1f4aa7cc3ff1b55ed509d2b4d1d41092` | merged_at=2026-12-17T23:49:09Z | https://github.com/wwwc2027-del/Mm/pull/9
- #10 | MERGED | Match IASINVT003 to Onyx Pro reference screen | base=`main` | head=`feature/iasinvt003-reference-layout` | tip=`0bfba2e4e1406b216eb59a6e420ca6af92de6151` | merged_at=2026-12-18T00:00:20Z | https://github.com/wwwc2027-del/Mm/pull/10
- #11 | MERGED | Correct IASINVT003 Onyx Pro form layout | base=`main` | head=`feature/iasinvt003-reference-layout-fix` | tip=`8b32ba5c4ec24c2bc0e8e94ec6a7283ce1fdbf32` | merged_at=2026-12-18T00:04:05Z | https://github.com/wwwc2027-del/Mm/pull/11
- #12 | MERGED | Finalize IASINVT003 Onyx Pro screen layout and review | base=`main` | head=`feature/iasinvt003-final-reference-review` | tip=`46e7595b5044a524b7c382b81fe802b21f4c7f67` | merged_at=2026-12-18T00:06:58Z | https://github.com/wwwc2027-del/Mm/pull/12
- #13 | MERGED | Fix IASINVT003 full-screen mobile Onyx Pro layout | base=`main` | head=`fix/iasinvt003-fullscreen-mobile` | tip=`375abcec0ed41f3e7b28d6a6c55f46d2c49bbc37` | merged_at=2026-12-18T00:15:22Z | https://github.com/wwwc2027-del/Mm/pull/13
- #14 | MERGED | Rebuild IASINVT003 as full Onyx Pro voucher screen | base=`main` | head=`feature/iasinvt003-onyx-voucher-rebuild` | tip=`b82cedc47b1a565bce1214895a805ee7d376a96f` | merged_at=2026-12-18T00:32:12Z | https://github.com/wwwc2027-del/Mm/pull/14
- #15 | MERGED | Harden IASINVT003 posting and polish voucher layout | base=`main` | head=`fix/iasinvt003-safe-ui-polish` | tip=`0197f34ef91ae405b829ab9f7bd3c2239dd34e9e` | merged_at=2026-12-18T09:34:50Z | https://github.com/wwwc2027-del/Mm/pull/15
- #16 | MERGED | Deploy IASINVT003 Onyx Pro voucher in Render pilot | base=`refine-ui-pilot` | head=`fix/iasinvt003-render-sync` | tip=`5c2e40d5ecc32895e74ccf444bd266bb12b6dafe` | merged_at=2026-12-18T09:37:19Z | https://github.com/wwwc2027-del/Mm/pull/16
- #17 | MERGED | Fix IASINVT003 Onyx header and toolbar responsiveness | base=`refine-ui-pilot` | head=`fix/iasinvt003-header-toolbar-mobile` | tip=`4184b9f695a202d47dc59a82302c326625952741` | merged_at=2026-12-18T09:47:26Z | https://github.com/wwwc2027-del/Mm/pull/17
- #18 | MERGED | تحسين كثافة نموذج IASINVT003 على الهاتف | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-density` | tip=`4c51fbc8f93a9bebbbbc188b8446e6d35c1bb4d8` | merged_at=2026-12-18T09:53:02Z | https://github.com/wwwc2027-del/Mm/pull/18
- #19 | MERGED | إظهار الفرع والمستخدم في ترويسة IASINVT003 للهاتف | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-header-meta` | tip=`fa4368b035dca840bd9147e160bc86fccd1dc41a` | merged_at=2026-12-18T09:56:00Z | https://github.com/wwwc2027-del/Mm/pull/19
- #20 | MERGED | تحسين تمرير جدول أصناف IASINVT003 على الهاتف | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-table-scroll` | tip=`5f098898f09c9de317ceab6ef451270b6a869fa1` | merged_at=2026-12-18T09:58:16Z | https://github.com/wwwc2027-del/Mm/pull/20
- #21 | MERGED | تمييز زر الحذف باللون الأحمر في IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-button-danger` | tip=`a6016429567fe6f9af44016df4023101552c83ad` | merged_at=2026-12-18T10:00:46Z | https://github.com/wwwc2027-del/Mm/pull/21
- #22 | MERGED | تثبيت رقم الصنف وترقيم السطر أثناء تمرير جدول IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-sticky-item-columns` | tip=`0d4cc88f3430ade9fd72c8ca58d9730ff43ee287` | merged_at=2026-12-18T10:02:08Z | https://github.com/wwwc2027-del/Mm/pull/22
- #23 | MERGED | Fix IASINVT003 delete button red styling | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-red-final` | tip=`2cc9b5efb64077a3623a4a9c10307e3e9c3bfe0e` | merged_at=2026-12-18T10:05:06Z | https://github.com/wwwc2027-del/Mm/pull/23
- #24 | MERGED | Keep IASINVT003 delete override inside HTML document | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-red-final-placement` | tip=`e5ff9f8ad647ba0c35a9aac6849a1126f6ada994` | merged_at=2026-12-18T10:05:33Z | https://github.com/wwwc2027-del/Mm/pull/24
- #25 | MERGED | Set IASINVT003 delete button red directly | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-button-inline-red` | tip=`d4728a94fdb5a06a090656977401a21af1ac20ac` | merged_at=2026-12-18T10:08:49Z | https://github.com/wwwc2027-del/Mm/pull/25
- #26 | MERGED | Refine IASINVT003 Onyx Pro voucher layout and toolbar | base=`refine-ui-pilot` | head=`iasinvt003-onyx-field-toolbar-refinement` | tip=`5d2ef0b7f9d35f3d72409b1df7813dd681930b34` | merged_at=2026-12-18T10:12:42Z | https://github.com/wwwc2027-del/Mm/pull/26
- #27 | MERGED | Correct IASINVT003 RTL field order | base=`refine-ui-pilot` | head=`iasinvt003-rtl-grid-order-correction` | tip=`e8aba53a151cce19873915d92764fe433cc6d779` | merged_at=2026-12-18T10:15:06Z | https://github.com/wwwc2027-del/Mm/pull/27
- #28 | MERGED | Fix IASINVT003 mobile form and footer layout | base=`refine-ui-pilot` | head=`iasinvt003-mobile-screenshot-correction` | tip=`34ad2df6ab8ed9179f02e82b8713f64c05f836bd` | merged_at=2026-12-18T10:19:05Z | https://github.com/wwwc2027-del/Mm/pull/28
- #29 | MERGED | Improve IASINVT003 mobile toolbar touch targets | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-toolbar-touch` | tip=`46bff5f9937a9cbb08bbb148931561990863e03e` | merged_at=2026-12-18T12:26:08Z | https://github.com/wwwc2027-del/Mm/pull/29
- #30 | MERGED | Fix IASINVT003 mobile layout from screenshot review | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-layout-from-review` | tip=`cc47b15d30fe16ca2f1990836b1ad174346ddc25` | merged_at=2026-12-18T13:02:35Z | https://github.com/wwwc2027-del/Mm/pull/30
- #31 | MERGED | Remove excess top gap in IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-top-gap` | tip=`e983a5e1b7aa6daf561ba45176e555c0a8d67658` | merged_at=2026-12-18T13:03:32Z | https://github.com/wwwc2027-del/Mm/pull/31
- #32 | MERGED | Improve IASINVT003 mobile toolbar, fields, grid and footer | base=`refine-ui-pilot` | head=`fix/iasinvt003-final-mobile-usability` | tip=`9ac8a6d19e980d797297089f92bfbe9b093db760` | merged_at=2026-12-18T13:06:23Z | https://github.com/wwwc2027-del/Mm/pull/32
- #33 | MERGED | Remove unused mobile whitespace in IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-mobile-blank-space` | tip=`07e1bee368b28a6e36484cb397f97d6bf7caffa4` | merged_at=2026-12-18T13:32:06Z | https://github.com/wwwc2027-del/Mm/pull/33
- #34 | MERGED | Remove wasted space below IASINVT003 total on mobile | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-mobile-total-gap` | tip=`fe10209236e18a8e798a4d90c3299e2a6956625c` | merged_at=2026-12-18T13:47:28Z | https://github.com/wwwc2027-del/Mm/pull/34
- #35 | MERGED | Stop IASINVT003 mobile toolbar from creating blank blue area | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-toolbar-no-blank` | tip=`6898179d263e895bfe2b1d1bcb0e30ba4232c0dc` | merged_at=2026-12-18T13:50:38Z | https://github.com/wwwc2027-del/Mm/pull/35
- #36 | MERGED | Keep IASINVT003 voucher clear of right toolbar on mobile | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-toolbar-clearance` | tip=`b52815882f7b7e5f3e8127dee51a4aa588d7be80` | merged_at=2026-12-18T13:53:07Z | https://github.com/wwwc2027-del/Mm/pull/36
- #37 | MERGED | Complete IASINVT003 valuation and accounting integration | base=`refine-ui-pilot` | head=`feature/iasinvt003-valuation-ledger` | tip=`5ccc7b6dc2d05242a1518509911dc8fab08265f6` | merged_at=2026-12-18T20:44:12Z | https://github.com/wwwc2027-del/Mm/pull/37
- #38 | MERGED | Build hierarchical chart of accounts from uploaded Excel | base=`refine-ui-pilot` | head=`feature/chart-of-accounts-tree` | tip=`6de89337fdf489333b99bf8b9a1bdb5c2771e32b` | merged_at=2026-12-18T20:56:39Z | https://github.com/wwwc2027-del/Mm/pull/38
- #39 | MERGED | Repair missing parent node in chart of accounts | base=`refine-ui-pilot` | head=`fix/chart-of-accounts-hierarchy` | tip=`4db01b6d60d39c841f5b195b9459acd70f261462` | merged_at=2026-12-18T21:04:39Z | https://github.com/wwwc2027-del/Mm/pull/39
- #40 | MERGED | Keep repaired chart nodes non-postable | base=`refine-ui-pilot` | head=`fix/chart-structural-node-posting-guard` | tip=`db3ebb09897e640ee305b01d34db7a3b2206821d` | merged_at=2026-12-18T21:05:51Z | https://github.com/wwwc2027-del/Mm/pull/40
- #41 | MERGED | Activate Supabase-backed chart of accounts | base=`refine-ui-pilot` | head=`feature/chart-of-accounts-live-table` | tip=`e7a0b1b00652e07d50a4bbed39a92fa2552d7f27` | merged_at=2026-12-18T21:34:05Z | https://github.com/wwwc2027-del/Mm/pull/41
- #42 | MERGED | Remove obsolete IASINVT003 opening balance handler | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-legacy-opening-balance` | tip=`851c89ac8457293cfd650f540eabd38980cf4399` | merged_at=2026-12-18T21:53:47Z | https://github.com/wwwc2027-del/Mm/pull/42
- #43 | MERGED | Add blue classic admin tree with live search | base=`refine-ui-pilot` | head=`feat/ofuq-blue-admin-tree` | tip=`5733c0f3f9461cf43aeea0ce1f08155298beba95` | merged_at=2026-12-18T22:16:23Z | https://github.com/wwwc2027-del/Mm/pull/43
- #44 | MERGED | Tone down admin tree blue palette | base=`refine-ui-pilot` | head=`fix/muted-admin-tree-colors` | tip=`a2762d51e592e64dd2d85faf25f3fb1b98604e7f` | merged_at=2026-12-18T22:18:45Z | https://github.com/wwwc2027-del/Mm/pull/44
- #45 | OPEN | Build isolated system administration UI | base=`refine-ui-pilot` | head=`feature/admin-permissions-ui-isolated` | tip=`12da3d9f9bb07be88e73ff9a63b7adcf27c813c0` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/45
- #46 | CLOSED / NOT MERGED | Safe integration of PR #45 changes (preserve login and IASINVT003) | base=`refine-ui-pilot` | head=`integration/pr-45-safe-merge` | tip=`c45be53cb1fe5e4781a4470ec9487dee14c8b538` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/46
- #47 | MERGED | Add protected platform owner licensing, company POS quotas and flexible permissions | base=`refine-ui-pilot` | head=`integration/owner-license-rbac-safe` | tip=`60c9f256def01e164d5e164b888c5518957007b1` | merged_at=2026-12-19T20:52:39Z | https://github.com/wwwc2027-del/Mm/pull/47
- #48 | MERGED | Owner-only company licensing, POS quotas and protected RBAC | base=`integration/pr-45-safe-merge` | head=`integration/owner-license-rbac-safe` | tip=`60c9f256def01e164d5e164b888c5518957007b1` | merged_at=2026-12-19T20:52:29Z | https://github.com/wwwc2027-del/Mm/pull/48
- #49 | MERGED | Fix one-time platform-owner bootstrap during numeric login | base=`integration/pr-45-safe-merge` | head=`fix/owner-bootstrap-login-gate` | tip=`36653717bf93579bbcc746d0372f8476e94253f5` | merged_at=2026-12-19T20:52:28Z | https://github.com/wwwc2027-del/Mm/pull/49
- #50 | MERGED | Restrict legacy IASINVT003 opening-balance RPCs to admins | base=`integration/pr-45-safe-merge` | head=`fix/iasinvt003-opening-balance-rbac` | tip=`766a41086a8d75bed81b368d4a705e802dff26ee` | merged_at=2026-12-19T20:14:05Z | https://github.com/wwwc2027-del/Mm/pull/50
- #51 | MERGED | IASINVT003: show unit cost, line amount and printable totals | base=`refine-ui-pilot` | head=`fix/iasinvt003-cost-amount-print` | tip=`1e50df25d90e404f140fab147c85f4a93e7e0c7e` | merged_at=2026-12-19T21:02:58Z | https://github.com/wwwc2027-del/Mm/pull/51
- #52 | MERGED | Enable protected numeric login for platform owner | base=`refine-ui-pilot` | head=`feature/platform-owner-numeric-login` | tip=`a7984537515a11db0f32cec0199c9669d07d56a2` | merged_at=2026-12-19T21:50:02Z | https://github.com/wwwc2027-del/Mm/pull/52
- #53 | MERGED | Fix platform owner login on classic Onyx screen | base=`refine-ui-pilot` | head=`fix/owner-login-classic-screen` | tip=`1fc835639cba4439e093452279a16db93159e91d` | merged_at=2026-12-19T21:57:26Z | https://github.com/wwwc2027-del/Mm/pull/53
- #54 | MERGED | Show exact platform owner login failure reason | base=`refine-ui-pilot` | head=`fix/owner-login-show-server-error` | tip=`37f1c69c63945602260f20eab03515bf9858f993` | merged_at=2026-12-19T22:00:25Z | https://github.com/wwwc2027-del/Mm/pull/54
- #55 | MERGED | Complete user permissions management screen | base=`refine-ui-pilot` | head=`feature/complete-user-permissions-screen` | tip=`c34122356a2a6d8d288dba82c43fa3f8e33d0118` | merged_at=2026-12-19T22:48:20Z | https://github.com/wwwc2027-del/Mm/pull/55
- #56 | MERGED | Add Android APK build for Ofuq ERP | base=`refine-ui-pilot` | head=`android-apk-build` | tip=`264eaf3dfaf50c6052ff512211c111732c095b81` | merged_at=2026-12-20T16:36:15Z | https://github.com/wwwc2027-del/Mm/pull/56
- #57 | MERGED | Fix IASGLT004 toolbar vertical spacing | base=`refine-ui-pilot` | head=`fix/iasglt004-toolbar-fill` | tip=`5501b3908c1cbda9fc0af056e3ae6099e205b286` | merged_at=2026-12-21T23:23:04Z | https://github.com/wwwc2027-del/Mm/pull/57
- #58 | MERGED | Match IASGLT004 toolbar colors to IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasglt004-toolbar-colors` | tip=`0dcbf2f9242f65433a7c56c2e000bd45aaeed64b` | merged_at=2026-12-21T23:26:25Z | https://github.com/wwwc2027-del/Mm/pull/58
- #59 | MERGED | Apply final IASGLT004 toolbar colors | base=`refine-ui-pilot` | head=`fix/iasglt004-toolbar-colors-final` | tip=`a6bc00870b69b7979d389d87555e0b446ab0285a` | merged_at=2026-12-22T00:02:27Z | https://github.com/wwwc2027-del/Mm/pull/59
- #60 | MERGED | Match IASGLT004 toolbar colors to IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasglt004-match-stock-palette` | tip=`c136f26abca0ec83771fbb826f6a3e52005b43b2` | merged_at=2026-12-22T00:05:31Z | https://github.com/wwwc2027-del/Mm/pull/60
- #61 | MERGED | Use exact IASINVT003 button palette on receipt voucher | base=`refine-ui-pilot` | head=`fix/iasglt004-use-exact-stock-button-palette` | tip=`f7af1a9d90682144b64fa85eecdbb262cf5e1818` | merged_at=2026-12-22T00:08:17Z | https://github.com/wwwc2027-del/Mm/pull/61
- #62 | MERGED | Add full-screen IASGLT005 payment voucher cloned from IASGLT004 | base=`refine-ui-pilot` | head=`feature/iasglt005-payment-voucher` | tip=`39c48b2ca99680bd06ba3f1a2516fdd6acc1e37d` | merged_at=2026-12-22T06:07:01Z | https://github.com/wwwc2027-del/Mm/pull/62
- #63 | MERGED | Fix IASGLT005 payment voucher menu routing | base=`refine-ui-pilot` | head=`fix/iasglt005-menu-route` | tip=`2544ab1b9899ab07b970b8ad04cacba62311f479` | merged_at=2026-12-22T23:24:14Z | https://github.com/wwwc2027-del/Mm/pull/63
- #64 | MERGED | Fix IASADM005 main menu view permissions | base=`refine-ui-pilot` | head=`fix/iasadm005-main-menu-permissions` | tip=`c018462321bc3d6de1e6379adcf45b9abc49a334` | merged_at=2026-12-24T14:57:29Z | https://github.com/wwwc2027-del/Mm/pull/64
- #65 | MERGED | Fix IASADM005 main menu permissions list | base=`refine-ui-pilot` | head=`fix/iasadm005-show-all-main-menu-items` | tip=`0b57dc0f3b9ceb9fe2ca6445b65256668c26904f` | merged_at=2026-12-24T15:05:17Z | https://github.com/wwwc2027-del/Mm/pull/65
- #66 | MERGED | Allow platform owner to enforce permissions on admin accounts | base=`refine-ui-pilot` | head=`feature/platform-owner-admin-permission-control` | tip=`88e3f0cb19403f2c98bde36409f769fec072d829` | merged_at=2026-12-24T16:04:45Z | https://github.com/wwwc2027-del/Mm/pull/66
- #67 | MERGED | فصل شاشة إنشاء وتفعيل المستخدمين | base=`refine-ui-pilot` | head=`fix/user-activation-screen` | tip=`52479fee6a3ffeb376fcf084e6e2844b2ad82089` | merged_at=2026-12-24T16:39:07Z | https://github.com/wwwc2027-del/Mm/pull/67
- #68 | MERGED | استكمال نموذج إنشاء المستخدم | base=`refine-ui-pilot` | head=`fix/user-activation-form-completion` | tip=`6d559925c779ded56725336031ee56ffb2948402` | merged_at=2026-12-24T16:52:24Z | https://github.com/wwwc2027-del/Mm/pull/68
- #69 | MERGED | Fix create/activate users menu routing | base=`refine-ui-pilot` | head=`fix/create-activate-users-menu-route` | tip=`d6f27bd94f98b762218bf63256580544abe1a49d` | merged_at=2026-12-24T16:57:18Z | https://github.com/wwwc2027-del/Mm/pull/69
- #70 | MERGED | Open create and activate users in a separate popup screen | base=`refine-ui-pilot` | head=`fix/create-activate-users-popup` | tip=`6a053ada27ff30ced7e91844b7c19cf790ba9291` | merged_at=2026-12-24T17:02:26Z | https://github.com/wwwc2027-del/Mm/pull/70
- #71 | MERGED | Require at least six numeric digits for new user passwords | base=`refine-ui-pilot` | head=`fix/new-user-password-six-digits` | tip=`08450d7f55ab47e3602a9c593146340160727975` | merged_at=2026-12-24T17:12:13Z | https://github.com/wwwc2027-del/Mm/pull/71
- #72 | MERGED | Enforce main menu group permissions for ERP users | base=`refine-ui-pilot` | head=`fix/main-menu-permission-enforcement` | tip=`130cb96b749f330dfa9fc46bf46b8366a92c0c3a` | merged_at=2026-12-24T17:25:06Z | https://github.com/wwwc2027-del/Mm/pull/72
- #73 | OPEN | Tighten stock balance and movement read permissions | base=`refine-ui-pilot` | head=`security/stock-read-permission-tightening` | tip=`61c6e24f71fe28654a118cd12ebed89d230fab46` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/73
- #74 | OPEN | Add owner-issued one-time login link for user 1004 | base=`refine-ui-pilot` | head=`feature/one-time-login-link-user-1004` | tip=`2f1dd044725280ebfd93ce44043bd9adad14b5b1` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/74
- #75 | MERGED | Hide technical details in journal screen errors | base=`refine-ui-pilot` | head=`fix/hide-journal-technical-errors` | tip=`8448e28789315ca1a9529ae41232775052722960` | merged_at=2026-12-24T18:16:55Z | https://github.com/wwwc2027-del/Mm/pull/75
- #76 | MERGED | Fix and audit ERP menu navigation | base=`refine-ui-pilot` | head=`fix/help-home-navigation` | tip=`96f8e23923005e9909b60f2dbb8674a82622ebf1` | merged_at=2026-12-24T18:29:06Z | https://github.com/wwwc2027-del/Mm/pull/76
- #77 | MERGED | Show only user number in ERP identity labels | base=`refine-ui-pilot` | head=`fix/display-user-number-only` | tip=`e8f5fbc81e243c8e1c9c75cf746744b2eb597f12` | merged_at=2026-12-24T18:33:13Z | https://github.com/wwwc2027-del/Mm/pull/77
- #78 | MERGED | Show only the system administrator login error message | base=`refine-ui-pilot` | head=`fix/login-error-user-message` | tip=`964351bce70bd5462046a9d738e18bd8be29dc91` | merged_at=2026-12-24T18:36:12Z | https://github.com/wwwc2027-del/Mm/pull/78
- #79 | OPEN | Add secure one-time 30-second guest link | base=`refine-ui-pilot` | head=`feature/one-time-guest-link` | tip=`00c746043f14d498c5c037ebfdefed7cf1f6efbb` | merged_at=none | https://github.com/wwwc2027-del/Mm/pull/79
- #80 | MERGED | Add isolated single-use 10-second visitor preview | base=`refine-ui-pilot` | head=`feature/single-use-visitor-link` | tip=`0dfe7ce0a57bd038cacde10d9a5acb8b312a76ed` | merged_at=2026-12-24T19:15:06Z | https://github.com/wwwc2027-del/Mm/pull/80
- #81 | MERGED | إضافة رابط دخول مؤقت لمرة واحدة للمستخدم 1 | base=`refine-ui-pilot` | head=`feature/user1-one-time-launch-link` | tip=`e715ee447ecc8f01d4810b53822e1be600508c5a` | merged_at=2026-12-24T19:45:24Z | https://github.com/wwwc2027-del/Mm/pull/81
- #82 | MERGED | Fix IASADM005 permission saving across the full catalog | base=`refine-ui-pilot` | head=`fix/iasadm005-dynamic-permission-catalog` | tip=`9a285f815c72b80196b686c60b95ecd95c12f2ec` | merged_at=2026-12-24T20:10:13Z | https://github.com/wwwc2027-del/Mm/pull/82
- #83 | MERGED | إضافة تحديث داخلي بالسحب دون إنهاء الجلسة | base=`refine-ui-pilot` | head=`fix/internal-pull-refresh` | tip=`3898fa07d09e101966274dbec31120579732d839` | merged_at=2026-12-24T20:26:00Z | https://github.com/wwwc2027-del/Mm/pull/83
- #84 | MERGED | تطبيق التحديث بالسحب في نسخة ERP المنشورة | base=`refine-ui-pilot` | head=`fix/pull-refresh-rendered-root` | tip=`b39e4b5d8653fdb85544e2e4d1bd33cddd20dc7f` | merged_at=2026-12-24T20:27:47Z | https://github.com/wwwc2027-del/Mm/pull/84
- #85 | MERGED | استعادة نسخة الدخول المستقرة مؤقتاً | base=`refine-ui-pilot` | head=`hotfix/restore-login-after-refresh` | tip=`3c269378887a93a6255c4a9a1eddef009fe36689` | merged_at=2026-12-24T20:32:19Z | https://github.com/wwwc2027-del/Mm/pull/85
- #86 | MERGED | إصلاح التحديث بالسحب مع الحفاظ على جلسة الدخول | base=`refine-ui-pilot` | head=`fix/pull-refresh-preserve-session` | tip=`7461804b20ee1834bbda47ecb822f36badfc85cc` | merged_at=2026-12-24T20:43:15Z | https://github.com/wwwc2027-del/Mm/pull/86

## Complete branch ledger
- `android-apk-build` — `264eaf3dfaf50c6052ff512211c111732c095b81`
- `classic-finance-screens` — `27f2b7701cf6f73bd684022ddc87c8b1c75e44a8`
- `feat/ofuq-blue-admin-tree` — `5733c0f3f9461cf43aeea0ce1f08155298beba95`
- `feature/admin-permissions-ui-isolated` — `12da3d9f9bb07be88e73ff9a63b7adcf27c813c0`
- `feature/build-a-unified-ofuq-erp-integrations` — `af4e256f9074832013763c6c38be4f5d20f62dde`
- `feature/chart-of-accounts-live-table` — `e7a0b1b00652e07d50a4bbed39a92fa2552d7f27`
- `feature/chart-of-accounts-tree` — `6de89337fdf489333b99bf8b9a1bdb5c2771e32b`
- `feature/complete-user-permissions-screen` — `c34122356a2a6d8d288dba82c43fa3f8e33d0118`
- `feature/hybrid-offline-foundation` — `94f725062ac4a1e87098b33bedc6c32bb8a1252b`
- `feature/iasglt005-payment-voucher` — `39c48b2ca99680bd06ba3f1a2516fdd6acc1e37d`
- `feature/iasinvt003-editor-safety` — `107eab7a1f4aa7cc3ff1b55ed509d2b4d1d41092`
- `feature/iasinvt003-final-reference-review` — `46e7595b5044a524b7c382b81fe802b21f4c7f67`
- `feature/iasinvt003-onyx-pro-layout` — `44972360e875c53b4868be1be8b98b2f20cc24ce`
- `feature/iasinvt003-onyx-voucher-rebuild` — `b82cedc47b1a565bce1214895a805ee7d376a96f`
- `feature/iasinvt003-reference-layout` — `0bfba2e4e1406b216eb59a6e420ca6af92de6151`
- `feature/iasinvt003-reference-layout-fix` — `8b32ba5c4ec24c2bc0e8e94ec6a7283ce1fdbf32`
- `feature/iasinvt003-valuation-ledger` — `5ccc7b6dc2d05242a1518509911dc8fab08265f6`
- `feature/one-time-guest-link` — `00c746043f14d498c5c037ebfdefed7cf1f6efbb`
- `feature/one-time-login-link-user-1004` — `2f1dd044725280ebfd93ce44043bd9adad14b5b1`
- `feature/platform-owner-admin-permission-control` — `88e3f0cb19403f2c98bde36409f769fec072d829`
- `feature/platform-owner-numeric-login` — `a7984537515a11db0f32cec0199c9669d07d56a2`
- `feature/resend-email` — `eebf607d2c332afe1552339fe3747aa41dcbfcd8`
- `feature/single-use-visitor-link` — `0dfe7ce0a57bd038cacde10d9a5acb8b312a76ed`
- `feature/user1-one-time-launch-link` — `e715ee447ecc8f01d4810b53822e1be600508c5a`
- `fix/chart-of-accounts-hierarchy` — `4db01b6d60d39c841f5b195b9459acd70f261462`
- `fix/chart-structural-node-posting-guard` — `db3ebb09897e640ee305b01d34db7a3b2206821d`
- `fix/create-activate-users-menu-route` — `d6f27bd94f98b762218bf63256580544abe1a49d`
- `fix/create-activate-users-popup` — `6a053ada27ff30ced7e91844b7c19cf790ba9291`
- `fix/display-user-number-only` — `e8f5fbc81e243c8e1c9c75cf746744b2eb597f12`
- `fix/help-home-navigation` — `96f8e23923005e9909b60f2dbb8674a82622ebf1`
- `fix/hide-journal-technical-errors` — `8448e28789315ca1a9529ae41232775052722960`
- `fix/iasadm005-dynamic-permission-catalog` — `9a285f815c72b80196b686c60b95ecd95c12f2ec`
- `fix/iasadm005-main-menu-permissions` — `c018462321bc3d6de1e6379adcf45b9abc49a334`
- `fix/iasadm005-show-all-main-menu-items` — `0b57dc0f3b9ceb9fe2ca6445b65256668c26904f`
- `fix/iasglt004-match-stock-palette` — `c136f26abca0ec83771fbb826f6a3e52005b43b2`
- `fix/iasglt004-toolbar-colors` — `0dcbf2f9242f65433a7c56c2e000bd45aaeed64b`
- `fix/iasglt004-toolbar-colors-final` — `a6bc00870b69b7979d389d87555e0b446ab0285a`
- `fix/iasglt004-toolbar-fill` — `5501b3908c1cbda9fc0af056e3ae6099e205b286`
- `fix/iasglt004-use-exact-stock-button-palette` — `f7af1a9d90682144b64fa85eecdbb262cf5e1818`
- `fix/iasglt005-menu-route` — `2544ab1b9899ab07b970b8ad04cacba62311f479`
- `fix/iasinvt003-cost-amount-print` — `1e50df25d90e404f140fab147c85f4a93e7e0c7e`
- `fix/iasinvt003-delete-button-danger` — `a6016429567fe6f9af44016df4023101552c83ad`
- `fix/iasinvt003-delete-button-inline-red` — `d4728a94fdb5a06a090656977401a21af1ac20ac`
- `fix/iasinvt003-delete-red-final` — `2cc9b5efb64077a3623a4a9c10307e3e9c3bfe0e`
- `fix/iasinvt003-delete-red-final-placement` — `e5ff9f8ad647ba0c35a9aac6849a1126f6ada994`
- `fix/iasinvt003-final-mobile-usability` — `9ac8a6d19e980d797297089f92bfbe9b093db760`
- `fix/iasinvt003-fullscreen-mobile` — `375abcec0ed41f3e7b28d6a6c55f46d2c49bbc37`
- `fix/iasinvt003-header-toolbar-mobile` — `4184b9f695a202d47dc59a82302c326625952741`
- `fix/iasinvt003-mobile-density` — `4c51fbc8f93a9bebbbbc188b8446e6d35c1bb4d8`
- `fix/iasinvt003-mobile-header-meta` — `fa4368b035dca840bd9147e160bc86fccd1dc41a`
- `fix/iasinvt003-mobile-layout-from-review` — `cc47b15d30fe16ca2f1990836b1ad174346ddc25`
- `fix/iasinvt003-mobile-table-scroll` — `5f098898f09c9de317ceab6ef451270b6a869fa1`
- `fix/iasinvt003-mobile-toolbar-clearance` — `b52815882f7b7e5f3e8127dee51a4aa588d7be80`
- `fix/iasinvt003-mobile-toolbar-no-blank` — `6898179d263e895bfe2b1d1bcb0e30ba4232c0dc`
- `fix/iasinvt003-mobile-toolbar-touch` — `46bff5f9937a9cbb08bbb148931561990863e03e`
- `fix/iasinvt003-opening-balance-rbac` — `766a41086a8d75bed81b368d4a705e802dff26ee`
- `fix/iasinvt003-remove-legacy-opening-balance` — `851c89ac8457293cfd650f540eabd38980cf4399`
- `fix/iasinvt003-remove-mobile-blank-space` — `07e1bee368b28a6e36484cb397f97d6bf7caffa4`
- `fix/iasinvt003-remove-mobile-total-gap` — `fe10209236e18a8e798a4d90c3299e2a6956625c`
- `fix/iasinvt003-remove-top-gap` — `e983a5e1b7aa6daf561ba45176e555c0a8d67658`
- `fix/iasinvt003-render-sync` — `5c2e40d5ecc32895e74ccf444bd266bb12b6dafe`
- `fix/iasinvt003-safe-ui-polish` — `0197f34ef91ae405b829ab9f7bd3c2239dd34e9e`
- `fix/iasinvt003-sticky-item-columns` — `0d4cc88f3430ade9fd72c8ca58d9730ff43ee287`
- `fix/internal-pull-refresh` — `3898fa07d09e101966274dbec31120579732d839`
- `fix/login-error-user-message` — `964351bce70bd5462046a9d738e18bd8be29dc91`
- `fix/main-menu-permission-enforcement` — `130cb96b749f330dfa9fc46bf46b8366a92c0c3a`
- `fix/muted-admin-tree-colors` — `a2762d51e592e64dd2d85faf25f3fb1b98604e7f`
- `fix/new-user-password-six-digits` — `08450d7f55ab47e3602a9c593146340160727975`
- `fix/owner-bootstrap-login-gate` — `36653717bf93579bbcc746d0372f8476e94253f5`
- `fix/owner-login-classic-screen` — `1fc835639cba4439e093452279a16db93159e91d`
- `fix/owner-login-show-server-error` — `37f1c69c63945602260f20eab03515bf9858f993`
- `fix/pull-refresh-preserve-session` — `7461804b20ee1834bbda47ecb822f36badfc85cc`
- `fix/pull-refresh-rendered-root` — `b39e4b5d8653fdb85544e2e4d1bd33cddd20dc7f`
- `fix/user-activation-form-completion` — `6d559925c779ded56725336031ee56ffb2948402`
- `fix/user-activation-screen` — `52479fee6a3ffeb376fcf084e6e2844b2ad82089`
- `hotfix/restore-login-after-refresh` — `3c269378887a93a6255c4a9a1eddef009fe36689`
- `iasinvt003-classic-complete` — `849c3187f73663ee89443d866cd3815156d457f8`
- `iasinvt003-fullscreen-voucher` — `cbffdcac5ac8a624137ec12eff9d886d942d97ba`
- `iasinvt003-mobile-screenshot-correction` — `34ad2df6ab8ed9179f02e82b8713f64c05f836bd`
- `iasinvt003-onyx-field-toolbar-refinement` — `5d2ef0b7f9d35f3d72409b1df7813dd681930b34`
- `iasinvt003-rtl-grid-order-correction` — `e8aba53a151cce19873915d92764fe433cc6d779`
- `iasinvt003-voucher-editor-polish` — `b562aa6aa3698d6a0bfd06bbf667f601c96c094c`
- `integration/owner-license-rbac-safe` — `60c9f256def01e164d5e164b888c5518957007b1`
- `integration/pr-45-safe-merge` — `8dd8367941b6305f468bcb43d0c82735aeceedc2`
- `main` — `54e7f5d2098272e385e7085eb9213e6bd56b3efc`
- `playwright-setup` — `f165edbe27de23c2b7d71130733bd66543421a59`
- `refine-ui-pilot` — `b45c35de2c5742374ab90a932ab07e9e899cb71c`
- `render-classic-ui` — `81c219f30642fcf9f557fcae5390d89ae2320eac`
- `sama-1` — `9c648c86509ac0b9812479f197f4f0343b9b3d3c`
- `security/stock-read-permission-tightening` — `61c6e24f71fe28654a118cd12ebed89d230fab46`
- `test/playwright-iasinvt003` — `c533907135fa2ac690b766dc845d8152fd19ae45`
- `work/erp-server-posting-hardening` — `01f8429fdc551f3c77ae91f73e10b71202834989`

## Protected workstreams
- Owner/login: reserved owner number `900000001`; preserve owner identity, bootstrap, password and login routes.
- IASINVT003: preserve screen, posting/unposting and inventory protections; no edits during consolidation.
- IASGLT004 and IASGLT005: preserve distinct voucher identities, sequences, permissions, posting/reversal and data.
- Preserve RLS, workspace/branch scoping, server-side permission checks, audit trail and atomic posting.
- No production migrations or deployment during recovery.

## Recovery sequence
1. Inspect each branch's full diff against its correct ancestor; do not merge tips blindly.
2. Classify changes: merged/current, unique-needed, superseded, conflicting, or unverified.
3. Build a clean integration branch from the approved base and carry only verified unique work.
4. Keep original branches/commits intact until tests pass.
5. Test auth/session, phone/desktop, menu/permissions, RLS/RPC, voucher posting/reversal idempotency, accounting/inventory consistency, and preview deployment before release.

## Scope note
- This is a preservation index, not proof that every branch has been code-reviewed or tested. All 92 branch refs and all 86 PR records fit in the GitHub API page fetched for this snapshot.

## Critical reconciliation findings (must not overlook)

- The `main` branch contains 18 commits absent from `refine-ui-pilot`. All 18 are the IASINVT003 Onyx Pro/full-screen/hardening sequence from 2026-12-17/18. The compare diff is concentrated in root `index.html` (+1135/-73 relative to the common ancestor) and `sw.js`, plus the IASINVT003 workflow. These commits include the original separate-screen work, mobile layout corrections, cache invalidation, and final hardening commit `54e7f5d2098272e385e7085eb9213e6bd56b3efc`. Keep this sequence as a protected source of truth for IASINVT003; do not assume the nested pilot copy replaces it.
- Conversely, `refine-ui-pilot` has 515 commits not in `main`, including the isolated Refine app, owner/licensing/RBAC work, user administration, IASGLT005, visitor/user-launch links, and later permission work. Neither branch is a complete replacement for the other. Reconcile file-by-file and preserve both histories.
- The active development tree at `refine-ui-pilot` HEAD `b45c35de2c5742374ab90a932ab07e9e899cb71c` contains 134 tracked tree entries, including 39 SQL migration files, 13 Edge Function source files, 7 HTML files, and one IASGLT004 baseline snapshot. No test/spec/playwright-named files were found in that tree scan. This is a source inventory only, not proof of runtime health.
- PR #45 is an isolated system-administration prototype. Its own description says it used test Supabase project `uvozbdhhxfepehfoybly`, and its bootstrap/CRUD/permission read-back and browser/mobile tests were blocked or unverified. Keep it separate until those gates pass; do not merge it wholesale into production.
- PR #73 is a security-critical draft: its description records that user 1 could read 563 chart-of-accounts rows and an active branch under current production RLS. The proposed migration is not applied. Validate exact policies and branch model on a disposable Supabase branch before any production migration.
- PR #74 (user 1004 one-time magic link) is not deployed and has no live login tests; do not enable until owner-only issuance, expiry, second-use rejection, and preservation of password login are tested.
- PR #79 implements a 30-second guest viewing window. This conflicts with the user's later instruction to cancel the 30-second guest session and retain the 10-second login-input timeout; do not merge or revive it as-is. PR #80/#81 are separate merged one-time 10-second visitor/user-launch flows and should be checked against the latest one-use requirements.
- PR #7 is an integrations status panel; its own description says build not yet run. PR #2 is display-only classic finance styling for opening balances/payment screens and remains open on `main`; inspect against current IASGLT004/IASGLT005 before reuse.
- PR #46 is closed without merge metadata, but its branch is an ancestor of the current development branch. Treat its selective integration as already represented in subsequent history, not as a separate unmerged change to cherry-pick.

## Next reconciliation order

1. Preserve the `main` IASINVT003 commits and compare them with the copy/route on `refine-ui-pilot`; resolve this without changing login or posting behavior.
2. Keep `refine-ui-pilot` owner/RBAC, user admin, IASGLT004/IASGLT005, and link work intact; map every PR merge commit to current files.
3. Resolve PR #73's confirmed RLS exposure in an isolated database branch with tests, without applying production migrations yet.
4. Validate PR #45 only in its dedicated test project and do not transfer its admin UI wholesale.
5. Review #2/#7/#74 and explicitly reject or supersede #79's 30-second guest behavior according to the latest user requirement.

## Test and validation assets found outside the active branch

- Branch `test/playwright-iasinvt003` contains a mobile Chromium/Pixel 7 smoke suite for the IASINVT003 direct route, login gate, refresh, browser errors, and same-origin 5xx responses. It explicitly does not authenticate or create/edit/post/unpost/delete ERP records, and it is not a physical Android test.
- Branch `playwright-setup` contains an IASGLT004 Playwright harness for login and toolbar/layout measurements. It requires dedicated non-owner `ERP_TEST_USER` and `ERP_TEST_PASSWORD` Actions secrets; it does not mutate ERP records. Its branch is separate from `refine-ui-pilot` and should be preserved as test assets.
- These test branches are not integrated into `refine-ui-pilot` (branch comparisons show unique test/workflow files). The active `refine-ui-pilot` tree itself has no test/spec/playwright-named files. Do not conclude that posting, reversal, accounting, permission, or synchronization workflows have passed end-to-end tests.
- The IASGLT004 layout test previews button sizing by applying inline browser styles only; it does not commit that sizing change into the ERP source.

## Follow-on isolated reconciliation branch

- Created `integration/ofuq-erp-reconcile-2026-12-27` from `refine-ui-pilot` HEAD `b45c35de2c5742374ab90a932ab07e9e899cb71c`. It is an isolated preparation branch, not merged or deployed.
- Its initial reconciliation matrix is `docs/reconciliation/ofuq-erp-feature-reconciliation-2026-12-27.md`.
- Read-only Supabase comparison found 107 applied production migrations versus 39 migration SQL files in the current `refine-ui-pilot` tree. Do not run migration push/repair/apply until the full migration ledger is mapped to exact source SQL.
- Exact deployed source snapshots for production Edge Functions `erp-owner-numeric-login` v5, `erp-ai-assistant` v9, and `erp-send-email` v7 are preserved under `recovery/live-edge-functions/2026-12-27/` on the integration branch. Each saved snapshot was re-fetched and verified byte-for-byte against the live deployed source. These are recovery-only files, not deployable function paths.
- Production Edge Function parity was exact for `erp-admin-users` v54, `erp-effective-permissions` v7, `erp-visitor-link` v1, `erp-user-launch-link` v2, `erp-license-status` v1, and `erp-owner-license-admin` v1 at the time of inspection.

## Exact production migration recovery snapshot

- The production `supabase_migrations.schema_migrations` table was read-only inspected and contains 107 unique applied migration versions. Its exact `statements` arrays (416,895 SQL characters) were preserved and re-fetched/verified in `integration/ofuq-erp-reconcile-2026-12-27/recovery/live-migration-ledger-2026-12-27.json` (442,407 bytes, 107 unique versions).
- The archive was scanned for JWT-like tokens, Supabase secret keys, Resend API keys, and obvious hard-coded password/token assignments; zero matches were found. It includes version, name, SQL statements, and rollback arrays as recorded by Supabase. It is recovery material only; do not replay automatically.
- The repository's 39 SQL files do not map one-to-one to the 107 applied versions. The archive now preserves the exact live history so a later reconciliation can restore missing source files without guessing.
- PR #73 was rechecked against current production. The old chart-account/branch exposure claims now return zero rows under a simulated user-1 authenticated role. However, both live voucher permission helpers still allow a NULL assigned branch to match any requested branch; user 1's payment-view helper call returned true. A narrow fix is documented on the integration branch; no production change was made.
- A Supabase disposable development branch was not created because its quoted compute cost is USD $0.01344/hour and requires explicit user approval.

## Render and Cloudflare deployment state recheck

- Render `ofuq-erp` service is configured on branch `refine-ui-pilot`, rootDir `refine-ui-pilot/`, auto-deploy enabled, but is currently suspended by billing. Latest live deploy remains commit `82b5bdbd83081c2bdacb292560aca49c3edcd753`; current branch HEAD is two commits ahead. No resume or deploy was triggered.
- Production owner numeric login v5 allows Render and `ofuq-erp.pages.dev`, while production visitor-link v1 and user-launch-link v2 currently allow only the Render origin in CORS. This is a Cloudflare Pages readiness item; no Edge Function was changed or redeployed.
- The isolated integration branch is `integration/ofuq-erp-reconcile-2026-12-27` (9 commits ahead of `refine-ui-pilot`, 0 behind). Its diff from the base contains only one reconciliation document and four recovery snapshots (three Edge Function source snapshots plus the 107-migration JSON archive); no application code is changed.
- The audit branch remains documentation-only: 12 commits ahead of `refine-ui-pilot`, 0 behind, with two audit documents and no application code changes.