# IASGLT004 Playwright checks

This test harness is isolated on the `playwright-setup` branch and does not change the Render deployment branch.

The GitHub Actions workflow opens the live ERP URL in Chromium at desktop and mobile viewport sizes, captures screenshots, and records element geometry. To enable the authenticated IASGLT004 checks, configure repository Actions secrets:

- `ERP_TEST_USER`: a dedicated non-owner test account username.
- `ERP_TEST_PASSWORD`: that test account password.

Use a test account with permission to view IASGLT004. Do not use the platform owner account. The workflow does not create, edit, post, delete, or otherwise mutate ERP records.
