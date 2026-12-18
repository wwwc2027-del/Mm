# IASINVT003 Playwright checks

Run locally with Node.js 22:

```sh
npm install
npx playwright install chromium
ERP_BASE_URL=https://ofuq-erp.onrender.com npm run test:e2e
```

The checks cover direct-route document loading, refresh, uncaught page errors, and same-origin HTTP 5xx responses. They do not authenticate, create, edit, post, unpost, or delete ERP records. The mobile project emulates a Pixel 7 viewport/device profile in Chromium; it is not a physical Android handset test.
