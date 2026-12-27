# Ofuq ERP — preservation inventory

Snapshot date: 2026-12-27 (UTC). Inventory recorded on the isolated work branch. This file does not merge branches, deploy, run migrations, or change production data.

## Repository and branch anchors
- Repository: wwwc2027-del/Mm (https://github.com/wwwc2027-del/Mm)
- Default branch: `main`
- Default branch HEAD: `54e7f5d2098272e385e7085eb9213e6bd56b3efc`
- Development branch `refine-ui-pilot` HEAD: `b45c35de2c5742374ab90a932ab07e9e899cb71c`
- Isolated audit branch: `work/erp-server-posting-hardening` (HEAD before inventory: `8690dbe0f06a93e8d0dde389077c81a82376e24d`).
- Branch count: 92.
- Pull request count: 86; merged: 84; open and not merged: 2; closed and not merged: 0.

## Important ancestry and safety findings
- PR #62 (IASGLT005 payment voucher) merged as `3ee563211acace2520329bd0437aba200c7af60c` into `refine-ui-pilot`. GitHub compare confirms this commit is an ancestor of current `refine-ui-pilot` HEAD (`b45c35de2c5742374ab90a932ab07e9e899cb71c`), with 44 commits after it. It is not missing from that development branch.
- `work/erp-server-posting-hardening` is based on current `refine-ui-pilot` and was ahead by five audit-only commits before this inventory file; compare showed only the audit report changed.
- `main` and `refine-ui-pilot` have diverged (GitHub compare: 515 commits ahead on refine, 18 behind main, common ancestor `faff5b40c33d204f0609a69b1832e723df1df98b`). Do not merge/reset either branch without a full diff and explicit approval.
- Some PRs are still open; others are closed without merge. Neither status proves their branch content is integrated.
- No production deployment, production migration, or production data change was performed during this inventory.

## Open, not-merged pull requests
- PR #1 — Add isolated Refine UI pilot for Ofuq ERP; base=`main`; head=`refine-ui-pilot`; head SHA=`b45c35de2c5742374ab90a932ab07e9e899cb71c`. https://github.com/wwwc2027-del/Mm/pull/1
- PR #45 — Build isolated system administration UI; base=`refine-ui-pilot`; head=`feature/admin-permissions-ui-isolated`; head SHA=`12da3d9f9bb07be88e73ff9a63b7adcf27c813c0`. https://github.com/wwwc2027-del/Mm/pull/45

## Closed without merge

## Complete pull request ledger
- #1 | OPEN / NOT MERGED | Add isolated Refine UI pilot for Ofuq ERP | base=`main` | head=`refine-ui-pilot` | head SHA=`b45c35de2c5742374ab90a932ab07e9e899cb71c` | merge SHA=none | https://github.com/wwwc2027-del/Mm/pull/1
- #2 | MERGED | إضافة واجهات كلاسيكية لشاشتي الأرصدة الافتتاحية وسندات الصرف | base=`main` | head=`classic-finance-screens` | head SHA=`27f2b7701cf6f73bd684022ddc87c8b1c75e44a8` | merge SHA=6ac250a895382064205225680643a381e65f7bb4 | https://github.com/wwwc2027-del/Mm/pull/2
- #3 | MERGED | IASINVT003: فتح استعراض السند في شاشة مستقلة كاملة | base=`main` | head=`iasinvt003-fullscreen-voucher` | head SHA=`cbffdcac5ac8a624137ec12eff9d886d942d97ba` | merge SHA=744d9fb2db97b0e10e2ccd08bd769e75473e725f | https://github.com/wwwc2027-del/Mm/pull/3
- #4 | MERGED | IASINVT003: استكمال واجهة أمر الصرف المخزني بأسلوب كلاسيكي | base=`main` | head=`iasinvt003-classic-complete` | head SHA=`849c3187f73663ee89443d866cd3815156d457f8` | merge SHA=8846a4403768172a8d99d8971184d5e570960078 | https://github.com/wwwc2027-del/Mm/pull/4
- #5 | MERGED | IASINVT003: استكمال نموذج السند الكامل وشريط العمليات | base=`main` | head=`iasinvt003-voucher-editor-polish` | head SHA=`b562aa6aa3698d6a0bfd06bbf667f601c96c094c` | merge SHA=0777fce68b40c7e6cf1c08d2130366865837b06d | https://github.com/wwwc2027-del/Mm/pull/5
- #6 | MERGED | Integrate secure Resend email into Ofuq ERP pilot | base=`refine-ui-pilot` | head=`feature/resend-email` | head SHA=`eebf607d2c332afe1552339fe3747aa41dcbfcd8` | merge SHA=6176ede388136a80eb15e5b54f065ca634a1f52e | https://github.com/wwwc2027-del/Mm/pull/6
- #7 | MERGED | Add unified Ofuq ERP integrations status hub | base=`refine-ui-pilot` | head=`feature/build-a-unified-ofuq-erp-integrations` | head SHA=`af4e256f9074832013763c6c38be4f5d20f62dde` | merge SHA=db9c1566554945901cd16f625df2098e5a29e388 | https://github.com/wwwc2027-del/Mm/pull/7
- #8 | MERGED | Apply Onyx Pro classic layout to IASINVT003 | base=`main` | head=`feature/iasinvt003-onyx-pro-layout` | head SHA=`44972360e875c53b4868be1be8b98b2f20cc24ce` | merge SHA=9a852f6c379ac94088374fd9a03ff273bda1f470 | https://github.com/wwwc2027-del/Mm/pull/8
- #9 | MERGED | Harden IASINVT003 editor workflow | base=`main` | head=`feature/iasinvt003-editor-safety` | head SHA=`107eab7a1f4aa7cc3ff1b55ed509d2b4d1d41092` | merge SHA=021cdfcd6ab00c40db83f1414cb1d9f18ef35aee | https://github.com/wwwc2027-del/Mm/pull/9
- #10 | MERGED | Match IASINVT003 to Onyx Pro reference screen | base=`main` | head=`feature/iasinvt003-reference-layout` | head SHA=`0bfba2e4e1406b216eb59a6e420ca6af92de6151` | merge SHA=96901ea719cf3562b336b9d4dc1975a26d31bf9f | https://github.com/wwwc2027-del/Mm/pull/10
- #11 | MERGED | Correct IASINVT003 Onyx Pro form layout | base=`main` | head=`feature/iasinvt003-reference-layout-fix` | head SHA=`8b32ba5c4ec24c2bc0e8e94ec6a7283ce1fdbf32` | merge SHA=e4fe21d356b4a1d9308aad2744a9581e8da11cb3 | https://github.com/wwwc2027-del/Mm/pull/11
- #12 | MERGED | Finalize IASINVT003 Onyx Pro screen layout and review | base=`main` | head=`feature/iasinvt003-final-reference-review` | head SHA=`46e7595b5044a524b7c382b81fe802b21f4c7f67` | merge SHA=be6f6509a82fea845924a47b2bdc82d49723e1cb | https://github.com/wwwc2027-del/Mm/pull/12
- #13 | MERGED | Fix IASINVT003 full-screen mobile Onyx Pro layout | base=`main` | head=`fix/iasinvt003-fullscreen-mobile` | head SHA=`375abcec0ed41f3e7b28d6a6c55f46d2c49bbc37` | merge SHA=ddca83f0f909d65344e01bc044436574d2ca6572 | https://github.com/wwwc2027-del/Mm/pull/13
- #14 | MERGED | Rebuild IASINVT003 as full Onyx Pro voucher screen | base=`main` | head=`feature/iasinvt003-onyx-voucher-rebuild` | head SHA=`b82cedc47b1a565bce1214895a805ee7d376a96f` | merge SHA=45d8e165b8d82554e0ab71fc2d447735a7fe3f6c | https://github.com/wwwc2027-del/Mm/pull/14
- #15 | MERGED | Harden IASINVT003 posting and polish voucher layout | base=`main` | head=`fix/iasinvt003-safe-ui-polish` | head SHA=`0197f34ef91ae405b829ab9f7bd3c2239dd34e9e` | merge SHA=54e7f5d2098272e385e7085eb9213e6bd56b3efc | https://github.com/wwwc2027-del/Mm/pull/15
- #16 | MERGED | Deploy IASINVT003 Onyx Pro voucher in Render pilot | base=`refine-ui-pilot` | head=`fix/iasinvt003-render-sync` | head SHA=`5c2e40d5ecc32895e74ccf444bd266bb12b6dafe` | merge SHA=4a380bd4172814e7be1c9b6b42992eba2c1df743 | https://github.com/wwwc2027-del/Mm/pull/16
- #17 | MERGED | Fix IASINVT003 Onyx header and toolbar responsiveness | base=`refine-ui-pilot` | head=`fix/iasinvt003-header-toolbar-mobile` | head SHA=`4184b9f695a202d47dc59a82302c326625952741` | merge SHA=557e134fe2460e3195cd5da3028b93eb5db30015 | https://github.com/wwwc2027-del/Mm/pull/17
- #18 | MERGED | تحسين كثافة نموذج IASINVT003 على الهاتف | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-density` | head SHA=`4c51fbc8f93a9bebbbbc188b8446e6d35c1bb4d8` | merge SHA=5d8ff787467d1985d1c46dac7ebc984e213687f0 | https://github.com/wwwc2027-del/Mm/pull/18
- #19 | MERGED | إظهار الفرع والمستخدم في ترويسة IASINVT003 للهاتف | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-header-meta` | head SHA=`fa4368b035dca840bd9147e160bc86fccd1dc41a` | merge SHA=49e1ee47b47422e1656a7b90692a4f0600dc84cb | https://github.com/wwwc2027-del/Mm/pull/19
- #20 | MERGED | تحسين تمرير جدول أصناف IASINVT003 على الهاتف | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-table-scroll` | head SHA=`5f098898f09c9de317ceab6ef451270b6a869fa1` | merge SHA=a3d2f98a529f709a0fa7289c4716aee7f4a2126c | https://github.com/wwwc2027-del/Mm/pull/20
- #21 | MERGED | تمييز زر الحذف باللون الأحمر في IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-button-danger` | head SHA=`a6016429567fe6f9af44016df4023101552c83ad` | merge SHA=da935ed6248ad09236e833861233a4da2ee849c0 | https://github.com/wwwc2027-del/Mm/pull/21
- #22 | MERGED | تثبيت رقم الصنف وترقيم السطر أثناء تمرير جدول IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-sticky-item-columns` | head SHA=`0d4cc88f3430ade9fd72c8ca58d9730ff43ee287` | merge SHA=4713cd58839c32dabc9eb5c6efaa3fcdd07fba3a | https://github.com/wwwc2027-del/Mm/pull/22
- #23 | MERGED | Fix IASINVT003 delete button red styling | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-red-final` | head SHA=`2cc9b5efb64077a3623a4a9c10307e3e9c3bfe0e` | merge SHA=6c8de4e6cec7f1aafd8ebc06ecdac13e1d2274a5 | https://github.com/wwwc2027-del/Mm/pull/23
- #24 | MERGED | Keep IASINVT003 delete override inside HTML document | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-red-final-placement` | head SHA=`e5ff9f8ad647ba0c35a9aac6849a1126f6ada994` | merge SHA=33b740aef979145dbb1ae2e0290c142df7294da4 | https://github.com/wwwc2027-del/Mm/pull/24
- #25 | MERGED | Set IASINVT003 delete button red directly | base=`refine-ui-pilot` | head=`fix/iasinvt003-delete-button-inline-red` | head SHA=`d4728a94fdb5a06a090656977401a21af1ac20ac` | merge SHA=1e5291025d3cb628bf823d70154485cb275c9e1e | https://github.com/wwwc2027-del/Mm/pull/25
- #26 | MERGED | Refine IASINVT003 Onyx Pro voucher layout and toolbar | base=`refine-ui-pilot` | head=`iasinvt003-onyx-field-toolbar-refinement` | head SHA=`5d2ef0b7f9d35f3d72409b1df7813dd681930b34` | merge SHA=d933502eb5bab7798bef91b382d41f378d2e3a87 | https://github.com/wwwc2027-del/Mm/pull/26
- #27 | MERGED | Correct IASINVT003 RTL field order | base=`refine-ui-pilot` | head=`iasinvt003-rtl-grid-order-correction` | head SHA=`e8aba53a151cce19873915d92764fe433cc6d779` | merge SHA=1f864b48818175e7d6a7513f1e9b983619e71d53 | https://github.com/wwwc2027-del/Mm/pull/27
- #28 | MERGED | Fix IASINVT003 mobile form and footer layout | base=`refine-ui-pilot` | head=`iasinvt003-mobile-screenshot-correction` | head SHA=`34ad2df6ab8ed9179f02e82b8713f64c05f836bd` | merge SHA=bba077d00c0c39766f980cd7d798fa78f8a79431 | https://github.com/wwwc2027-del/Mm/pull/28
- #29 | MERGED | Improve IASINVT003 mobile toolbar touch targets | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-toolbar-touch` | head SHA=`46bff5f9937a9cbb08bbb148931561990863e03e` | merge SHA=8fdf234a4559660636146c64d502cf3a19c30fa1 | https://github.com/wwwc2027-del/Mm/pull/29
- #30 | MERGED | Fix IASINVT003 mobile layout from screenshot review | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-layout-from-review` | head SHA=`cc47b15d30fe16ca2f1990836b1ad174346ddc25` | merge SHA=8b71ecdfb2d869a794cc7432a1b059472bfcce47 | https://github.com/wwwc2027-del/Mm/pull/30
- #31 | MERGED | Remove excess top gap in IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-top-gap` | head SHA=`e983a5e1b7aa6daf561ba45176e555c0a8d67658` | merge SHA=cbed3edb50eef62bdaaac1febf3bce477cf08f92 | https://github.com/wwwc2027-del/Mm/pull/31
- #32 | MERGED | Improve IASINVT003 mobile toolbar, fields, grid and footer | base=`refine-ui-pilot` | head=`fix/iasinvt003-final-mobile-usability` | head SHA=`9ac8a6d19e980d797297089f92bfbe9b093db760` | merge SHA=6b1eedec87a83c856e011009891a1a40b6e23cb4 | https://github.com/wwwc2027-del/Mm/pull/32
- #33 | MERGED | Remove unused mobile whitespace in IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-mobile-blank-space` | head SHA=`07e1bee368b28a6e36484cb397f97d6bf7caffa4` | merge SHA=de0ddcc1cdae6d779ee01daf1de0358b7afe92c7 | https://github.com/wwwc2027-del/Mm/pull/33
- #34 | MERGED | Remove wasted space below IASINVT003 total on mobile | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-mobile-total-gap` | head SHA=`fe10209236e18a8e798a4d90c3299e2a6956625c` | merge SHA=91a42ae1213ab0f780cb55c0166246f908250490 | https://github.com/wwwc2027-del/Mm/pull/34
- #35 | MERGED | Stop IASINVT003 mobile toolbar from creating blank blue area | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-toolbar-no-blank` | head SHA=`6898179d263e895bfe2b1d1bcb0e30ba4232c0dc` | merge SHA=a553eddcf39f1a3ed40b078db192f101f1d76a38 | https://github.com/wwwc2027-del/Mm/pull/35
- #36 | MERGED | Keep IASINVT003 voucher clear of right toolbar on mobile | base=`refine-ui-pilot` | head=`fix/iasinvt003-mobile-toolbar-clearance` | head SHA=`b52815882f7b7e5f3e8127dee51a4aa588d7be80` | merge SHA=1b38b02924d020c0cfdd993728897b776601a414 | https://github.com/wwwc2027-del/Mm/pull/36
- #37 | MERGED | Complete IASINVT003 valuation and accounting integration | base=`refine-ui-pilot` | head=`feature/iasinvt003-valuation-ledger` | head SHA=`5ccc7b6dc2d05242a1518509911dc8fab08265f6` | merge SHA=b8364d0e5bf1b47777a01b91ed0e4c95757fde96 | https://github.com/wwwc2027-del/Mm/pull/37
- #38 | MERGED | Build hierarchical chart of accounts from uploaded Excel | base=`refine-ui-pilot` | head=`feature/chart-of-accounts-tree` | head SHA=`6de89337fdf489333b99bf8b9a1bdb5c2771e32b` | merge SHA=e4a46ae8f1985604b4e762527a8f334d21e95b84 | https://github.com/wwwc2027-del/Mm/pull/38
- #39 | MERGED | Repair missing parent node in chart of accounts | base=`refine-ui-pilot` | head=`fix/chart-of-accounts-hierarchy` | head SHA=`4db01b6d60d39c841f5b195b9459acd70f261462` | merge SHA=f188a9f8b73559daf0ee5d509342eaf11aa09f27 | https://github.com/wwwc2027-del/Mm/pull/39
- #40 | MERGED | Keep repaired chart nodes non-postable | base=`refine-ui-pilot` | head=`fix/chart-structural-node-posting-guard` | head SHA=`db3ebb09897e640ee305b01d34db7a3b2206821d` | merge SHA=85b5bc64202bac04d2f7d535a575ee3cd08cd6c3 | https://github.com/wwwc2027-del/Mm/pull/40
- #41 | MERGED | Activate Supabase-backed chart of accounts | base=`refine-ui-pilot` | head=`feature/chart-of-accounts-live-table` | head SHA=`e7a0b1b00652e07d50a4bbed39a92fa2552d7f27` | merge SHA=fcb94b5770dde3021b530f6938fe76e9998cd6fb | https://github.com/wwwc2027-del/Mm/pull/41
- #42 | MERGED | Remove obsolete IASINVT003 opening balance handler | base=`refine-ui-pilot` | head=`fix/iasinvt003-remove-legacy-opening-balance` | head SHA=`851c89ac8457293cfd650f540eabd38980cf4399` | merge SHA=464763bc18a007be5540c7a689cddc1c8336ab9d | https://github.com/wwwc2027-del/Mm/pull/42
- #43 | MERGED | Add blue classic admin tree with live search | base=`refine-ui-pilot` | head=`feat/ofuq-blue-admin-tree` | head SHA=`5733c0f3f9461cf43aeea0ce1f08155298beba95` | merge SHA=44463beffc56e205421de7a5d4516d2d478abc1b | https://github.com/wwwc2027-del/Mm/pull/43
- #44 | MERGED | Tone down admin tree blue palette | base=`refine-ui-pilot` | head=`fix/muted-admin-tree-colors` | head SHA=`a2762d51e592e64dd2d85faf25f3fb1b98604e7f` | merge SHA=79b99b6f8f052c6e7c94e169da05a28da59a79b1 | https://github.com/wwwc2027-del/Mm/pull/44
- #45 | OPEN / NOT MERGED | Build isolated system administration UI | base=`refine-ui-pilot` | head=`feature/admin-permissions-ui-isolated` | head SHA=`12da3d9f9bb07be88e73ff9a63b7adcf27c813c0` | merge SHA=none | https://github.com/wwwc2027-del/Mm/pull/45
- #46 | MERGED | Safe integration of PR #45 changes (preserve login and IASINVT003) | base=`refine-ui-pilot` | head=`integration/pr-45-safe-merge` | head SHA=`c45be53cb1fe5e4781a4470ec9487dee14c8b538` | merge SHA=beb0e029eef7680841b97e6627022e5f214c0fa3 | https://github.com/wwwc2027-del/Mm/pull/46
- #47 | MERGED | Add protected platform owner licensing, company POS quotas and flexible permissions | base=`refine-ui-pilot` | head=`integration/owner-license-rbac-safe` | head SHA=`60c9f256def01e164d5e164b888c5518957007b1` | merge SHA=60c9f256def01e164d5e164b888c5518957007b1 | https://github.com/wwwc2027-del/Mm/pull/47
- #48 | MERGED | Owner-only company licensing, POS quotas and protected RBAC | base=`integration/pr-45-safe-merge` | head=`integration/owner-license-rbac-safe` | head SHA=`60c9f256def01e164d5e164b888c5518957007b1` | merge SHA=60c9f256def01e164d5e164b888c5518957007b1 | https://github.com/wwwc2027-del/Mm/pull/48
- #49 | MERGED | Fix one-time platform-owner bootstrap during numeric login | base=`integration/pr-45-safe-merge` | head=`fix/owner-bootstrap-login-gate` | head SHA=`36653717bf93579bbcc746d0372f8476e94253f5` | merge SHA=8dd8367941b6305f468bcb43d0c82735aeceedc2 | https://github.com/wwwc2027-del/Mm/pull/49
- #50 | MERGED | Restrict legacy IASINVT003 opening-balance RPCs to admins | base=`integration/pr-45-safe-merge` | head=`fix/iasinvt003-opening-balance-rbac` | head SHA=`766a41086a8d75bed81b368d4a705e802dff26ee` | merge SHA=9a0063d62fd705bf80f2ef8cbef370c66a4af689 | https://github.com/wwwc2027-del/Mm/pull/50
- #51 | MERGED | IASINVT003: show unit cost, line amount and printable totals | base=`refine-ui-pilot` | head=`fix/iasinvt003-cost-amount-print` | head SHA=`1e50df25d90e404f140fab147c85f4a93e7e0c7e` | merge SHA=a921310997af2e9a609f1f5e4c28b2dc89f1b01d | https://github.com/wwwc2027-del/Mm/pull/51
- #52 | MERGED | Enable protected numeric login for platform owner | base=`refine-ui-pilot` | head=`feature/platform-owner-numeric-login` | head SHA=`a7984537515a11db0f32cec0199c9669d07d56a2` | merge SHA=cc25ff87903fae3fff58c6982999b9a6ba70ece9 | https://github.com/wwwc2027-del/Mm/pull/52
- #53 | MERGED | Fix platform owner login on classic Onyx screen | base=`refine-ui-pilot` | head=`fix/owner-login-classic-screen` | head SHA=`1fc835639cba4439e093452279a16db93159e91d` | merge SHA=e8fda03c25ed3c142aad6c117ac343e1b6ca6f09 | https://github.com/wwwc2027-del/Mm/pull/53
- #54 | MERGED | Show exact platform owner login failure reason | base=`refine-ui-pilot` | head=`fix/owner-login-show-server-error` | head SHA=`37f1c69c63945602260f20eab03515bf9858f993` | merge SHA=6ed53d55cd53a66e2cfa883da69a3568fbe7d214 | https://github.com/wwwc2027-del/Mm/pull/54
- #55 | MERGED | Complete user permissions management screen | base=`refine-ui-pilot` | head=`feature/complete-user-permissions-screen` | head SHA=`c34122356a2a6d8d288dba82c43fa3f8e33d0118` | merge SHA=05fa58bd44c990eda181ddc7ff70d3cb5b0202b3 | https://github.com/wwwc2027-del/Mm/pull/55
- #56 | MERGED | Add Android APK build for Ofuq ERP | base=`refine-ui-pilot` | head=`android-apk-build` | head SHA=`264eaf3dfaf50c6052ff512211c111732c095b81` | merge SHA=413961cdb16dc39baf26677d6a1b754f6f1403d5 | https://github.com/wwwc2027-del/Mm/pull/56
- #57 | MERGED | Fix IASGLT004 toolbar vertical spacing | base=`refine-ui-pilot` | head=`fix/iasglt004-toolbar-fill` | head SHA=`5501b3908c1cbda9fc0af056e3ae6099e205b286` | merge SHA=14491abdd405fd7e4a7b250053ff6d83b16f9fb5 | https://github.com/wwwc2027-del/Mm/pull/57
- #58 | MERGED | Match IASGLT004 toolbar colors to IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasglt004-toolbar-colors` | head SHA=`0dcbf2f9242f65433a7c56c2e000bd45aaeed64b` | merge SHA=d553ba8e38501288f908c579d473df24ee27ac6e | https://github.com/wwwc2027-del/Mm/pull/58
- #59 | MERGED | Apply final IASGLT004 toolbar colors | base=`refine-ui-pilot` | head=`fix/iasglt004-toolbar-colors-final` | head SHA=`a6bc00870b69b7979d389d87555e0b446ab0285a` | merge SHA=396fbf177f4d64d8fe7027b381458afb96ccad2f | https://github.com/wwwc2027-del/Mm/pull/59
- #60 | MERGED | Match IASGLT004 toolbar colors to IASINVT003 | base=`refine-ui-pilot` | head=`fix/iasglt004-match-stock-palette` | head SHA=`c136f26abca0ec83771fbb826f6a3e52005b43b2` | merge SHA=e06f828aeae7fd1afa4824a142b5f6bab3679629 | https://github.com/wwwc2027-del/Mm/pull/60
- #61 | MERGED | Use exact IASINVT003 button palette on receipt voucher | base=`refine-ui-pilot` | head=`fix/iasglt004-use-exact-stock-button-palette` | head SHA=`f7af1a9d90682144b64fa85eecdbb262cf5e1818` | merge SHA=902e7c41dd19411dfafa4566e59bace6ef8ad1fe | https://github.com/wwwc2027-del/Mm/pull/61
- #62 | MERGED | Add full-screen IASGLT005 payment voucher cloned from IASGLT004 | base=`refine-ui-pilot` | head=`feature/iasglt005-payment-voucher` | head SHA=`39c48b2ca99680bd06ba3f1a2516fdd6acc1e37d` | merge SHA=3ee563211acace2520329bd0437aba200c7af60c | https://github.com/wwwc2027-del/Mm/pull/62
- #63 | MERGED | Fix IASGLT005 payment voucher menu routing | base=`refine-ui-pilot` | head=`fix/iasglt005-menu-route` | head SHA=`2544ab1b9899ab07b970b8ad04cacba62311f479` | merge SHA=7603ddf09afd2984203a8ffe86b665b5642a5965 | https://github.com/wwwc2027-del/Mm/pull/63
- #64 | MERGED | Fix IASADM005 main menu view permissions | base=`refine-ui-pilot` | head=`fix/iasadm005-main-menu-permissions` | head SHA=`c018462321bc3d6de1e6379adcf45b9abc49a334` | merge SHA=8a2720899c93a82b0814f19a17284aecd625c872 | https://github.com/wwwc2027-del/Mm/pull/64
- #65 | MERGED | Fix IASADM005 main menu permissions list | base=`refine-ui-pilot` | head=`fix/iasadm005-show-all-main-menu-items` | head SHA=`0b57dc0f3b9ceb9fe2ca6445b65256668c26904f` | merge SHA=a8d2fb4929adc8e909a0da763909bc27ee05b692 | https://github.com/wwwc2027-del/Mm/pull/65
- #66 | MERGED | Allow platform owner to enforce permissions on admin accounts | base=`refine-ui-pilot` | head=`feature/platform-owner-admin-permission-control` | head SHA=`88e3f0cb19403f2c98bde36409f769fec072d829` | merge SHA=8bf92ee9f4bcc7012e2790fa9f3c1ad2b681c43c | https://github.com/wwwc2027-del/Mm/pull/66
- #67 | MERGED | فصل شاشة إنشاء وتفعيل المستخدمين | base=`refine-ui-pilot` | head=`fix/user-activation-screen` | head SHA=`52479fee6a3ffeb376fcf084e6e2844b2ad82089` | merge SHA=b546ab16a9fb390e19284c11f321c67456e5426f | https://github.com/wwwc2027-del/Mm/pull/67
- #68 | MERGED | استكمال نموذج إنشاء المستخدم | base=`refine-ui-pilot` | head=`fix/user-activation-form-completion` | head SHA=`6d559925c779ded56725336031ee56ffb2948402` | merge SHA=8da61ff058d122c529dddfb6d5b19cee4a7022d9 | https://github.com/wwwc2027-del/Mm/pull/68
- #69 | MERGED | Fix create/activate users menu routing | base=`refine-ui-pilot` | head=`fix/create-activate-users-menu-route` | head SHA=`d6f27bd94f98b762218bf63256580544abe1a49d` | merge SHA=e9b474c4cb7064716ce5bc8a0d3f7b4588e6de00 | https://github.com/wwwc2027-del/Mm/pull/69
- #70 | MERGED | Open create and activate users in a separate popup screen | base=`refine-ui-pilot` | head=`fix/create-activate-users-popup` | head SHA=`6a053ada27ff30ced7e91844b7c19cf790ba9291` | merge SHA=abd38629e9d618f7d5420a2817ea2c342238528d | https://github.com/wwwc2027-del/Mm/pull/70
- #71 | MERGED | Require at least six numeric digits for new user passwords | base=`refine-ui-pilot` | head=`fix/new-user-password-six-digits` | head SHA=`08450d7f55ab47e3602a9c593146340160727975` | merge SHA=64162affafd1c6baf6ed7fde1f319f7c50ff0e97 | https://github.com/wwwc2027-del/Mm/pull/71
- #72 | MERGED | Enforce main menu group permissions for ERP users | base=`refine-ui-pilot` | head=`fix/main-menu-permission-enforcement` | head SHA=`130cb96b749f330dfa9fc46bf46b8366a92c0c3a` | merge SHA=e8aad659eebcc75b5482b6bae3f47ad4d7d1cb87 | https://github.com/wwwc2027-del/Mm/pull/72
- #73 | MERGED | Tighten stock balance and movement read permissions | base=`refine-ui-pilot` | head=`security/stock-read-permission-tightening` | head SHA=`61c6e24f71fe28654a118cd12ebed89d230fab46` | merge SHA=4240f9a94245fd7bdc2af90ce384cf517822d562 | https://github.com/wwwc2027-del/Mm/pull/73
- #74 | MERGED | Add owner-issued one-time login link for user 1004 | base=`refine-ui-pilot` | head=`feature/one-time-login-link-user-1004` | head SHA=`2f1dd044725280ebfd93ce44043bd9adad14b5b1` | merge SHA=3caa61a9d167bda18482c2e0cbfeea3b9ec11fc1 | https://github.com/wwwc2027-del/Mm/pull/74
- #75 | MERGED | Hide technical details in journal screen errors | base=`refine-ui-pilot` | head=`fix/hide-journal-technical-errors` | head SHA=`8448e28789315ca1a9529ae41232775052722960` | merge SHA=d35bf670bdc6ed0dad8fad608ddffc48069f61f8 | https://github.com/wwwc2027-del/Mm/pull/75
- #76 | MERGED | Fix and audit ERP menu navigation | base=`refine-ui-pilot` | head=`fix/help-home-navigation` | head SHA=`96f8e23923005e9909b60f2dbb8674a82622ebf1` | merge SHA=a642a8fde80cdd4e1a71cbac4555013057896821 | https://github.com/wwwc2027-del/Mm/pull/76
- #77 | MERGED | Show only user number in ERP identity labels | base=`refine-ui-pilot` | head=`fix/display-user-number-only` | head SHA=`e8f5fbc81e243c8e1c9c75cf746744b2eb597f12` | merge SHA=9f86a7b9f419abb1ed1806e053f624e171e47e2e | https://github.com/wwwc2027-del/Mm/pull/77
- #78 | MERGED | Show only the system administrator login error message | base=`refine-ui-pilot` | head=`fix/login-error-user-message` | head SHA=`964351bce70bd5462046a9d738e18bd8be29dc91` | merge SHA=68b8240c59e13fb234b9d3049d2d9f3ead245860 | https://github.com/wwwc2027-del/Mm/pull/78
- #79 | MERGED | Add secure one-time 30-second guest link | base=`refine-ui-pilot` | head=`feature/one-time-guest-link` | head SHA=`00c746043f14d498c5c037ebfdefed7cf1f6efbb` | merge SHA=42f8d31441fd70e6792223805508ebb7776470db | https://github.com/wwwc2027-del/Mm/pull/79
- #80 | MERGED | Add isolated single-use 10-second visitor preview | base=`refine-ui-pilot` | head=`feature/single-use-visitor-link` | head SHA=`0dfe7ce0a57bd038cacde10d9a5acb8b312a76ed` | merge SHA=9d6a52597cf0360aeff63f68880cee0851d3e284 | https://github.com/wwwc2027-del/Mm/pull/80
- #81 | MERGED | إضافة رابط دخول مؤقت لمرة واحدة للمستخدم 1 | base=`refine-ui-pilot` | head=`feature/user1-one-time-launch-link` | head SHA=`e715ee447ecc8f01d4810b53822e1be600508c5a` | merge SHA=7005fcf32a5c51c142674a8e7bebcc1bb56e2056 | https://github.com/wwwc2027-del/Mm/pull/81
- #82 | MERGED | Fix IASADM005 permission saving across the full catalog | base=`refine-ui-pilot` | head=`fix/iasadm005-dynamic-permission-catalog` | head SHA=`9a285f815c72b80196b686c60b95ecd95c12f2ec` | merge SHA=1ca961f9707ea575cd49717a61102e7b7fc45851 | https://github.com/wwwc2027-del/Mm/pull/82
- #83 | MERGED | إضافة تحديث داخلي بالسحب دون إنهاء الجلسة | base=`refine-ui-pilot` | head=`fix/internal-pull-refresh` | head SHA=`3898fa07d09e101966274dbec31120579732d839` | merge SHA=1ec954dd7302d9d93451160c7e920fa1f9cc8d6c | https://github.com/wwwc2027-del/Mm/pull/83
- #84 | MERGED | تطبيق التحديث بالسحب في نسخة ERP المنشورة | base=`refine-ui-pilot` | head=`fix/pull-refresh-rendered-root` | head SHA=`b39e4b5d8653fdb85544e2e4d1bd33cddd20dc7f` | merge SHA=1a317b657f11b94798dfc6dff91392391b68123e | https://github.com/wwwc2027-del/Mm/pull/84
- #85 | MERGED | استعادة نسخة الدخول المستقرة مؤقتاً | base=`refine-ui-pilot` | head=`hotfix/restore-login-after-refresh` | head SHA=`3c269378887a93a6255c4a9a1eddef009fe36689` | merge SHA=564be9c39404b9ab2b2b364daf72e0a70839e403 | https://github.com/wwwc2027-del/Mm/pull/85
- #86 | MERGED | إصلاح التحديث بالسحب مع الحفاظ على جلسة الدخول | base=`refine-ui-pilot` | head=`fix/pull-refresh-preserve-session` | head SHA=`7461804b20ee1834bbda47ecb822f36badfc85cc` | merge SHA=82b5bdbd83081c2bdacb292560aca49c3edcd753 | https://github.com/wwwc2027-del/Mm/pull/86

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
- `work/erp-server-posting-hardening` — `d8cb145a220a320825d8da3bf088ca4c1d6e9480`

## Protected workstreams / exclusions
- Login and platform owner access: preserve. Reserved owner user number `900000001`; do not alter owner identity, bootstrap, password, or login routes during consolidation.
- IASINVT003: preserve current approved behavior and all posting/unposting protections. Do not edit during consolidation.
- IASGLT004 receipt voucher and IASGLT005 payment voucher: preserve separate voucher identities, sequences, permissions, posting/reversal workflows, and data. PR #62 explicitly excludes login, IASINVT003, generic navigation, and receipt-voucher behavior.
- Permission/RLS and workspace/branch isolation: no weakening or client-only permission substitutes.
- Do not apply SQL migrations to production as part of recovery/consolidation.

## Recovery workflow
1. Inspect each branch's commits and file diff against its correct ancestor; do not merge branch tips blindly.
2. Classify each change as already merged, unique and still needed, superseded, conflicting, or unverified.
3. Reconstruct a clean integration branch from the approved current base, cherry-picking or reimplementing only verified unique changes with explicit tests.
4. Preserve original branches and commits as recovery points until the integrated build and acceptance tests pass.
5. Verify desktop/mobile UI, authentication/session continuity, RLS and RPC behavior, voucher posting/reversal idempotency, accounting/inventory consistency, and deployment preview before any production release.

## Limitations
- This ledger preserves branch names, tip SHAs, and pull-request metadata; it does not replace reviewing each branch's complete diff or checking historical branch deletion.
- Branch list retrieved with `per_page=100` (all returned branches fit); pull requests retrieved with `state=all&per_page=100` (all returned PRs fit).
