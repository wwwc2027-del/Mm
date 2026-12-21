import { test, expect } from '@playwright/test';
import fs from 'node:fs/promises';
import path from 'node:path';

async function saveMeasurements(page, testInfo, phase) {
  const data = await page.evaluate(() => {
    const rect = (selector) => {
      const el = document.querySelector(selector);
      if (!el) return null;
      const r = el.getBoundingClientRect();
      const s = getComputedStyle(el);
      return {
        selector, x: Math.round(r.x * 10) / 10, y: Math.round(r.y * 10) / 10,
        width: Math.round(r.width * 10) / 10, height: Math.round(r.height * 10) / 10,
        bottom: Math.round(r.bottom * 10) / 10,
        scrollHeight: el.scrollHeight, clientHeight: el.clientHeight,
        overflowY: s.overflowY, display: s.display, position: s.position
      };
    };
    const screen = document.querySelector('.ias-receipt-screen');
    const candidates = screen ? [...screen.querySelectorAll('*')].filter(el => /الإجمال|الإجمالي|الصافي|المجموع/.test(el.textContent || '') && el.children.length < 5).slice(-12).map(el => {
      const r = el.getBoundingClientRect();
      return { tag: el.tagName, cls: typeof el.className === 'string' ? el.className : '', text: (el.textContent || '').trim().slice(0,80), y: Math.round(r.y*10)/10, bottom: Math.round(r.bottom*10)/10, height: Math.round(r.height*10)/10 };
    }) : [];
    return {
      url: location.href, title: document.title, viewport: { width: innerWidth, height: innerHeight },
      authenticated: document.body.classList.contains('authenticated'),
      screenFound: !!screen,
      work: rect('.ias-receipt-screen .gl-classic-work'),
      side: rect('.ias-receipt-screen .gl-classic-side'),
      content: rect('.ias-receipt-screen .gl-classic-content'),
      buttons: screen ? [...screen.querySelectorAll('.gl-classic-side button')].map(b => {
        const r=b.getBoundingClientRect(); const s=getComputedStyle(b);
        return { text:(b.innerText||b.getAttribute('aria-label')||'').trim(), y:Math.round(r.y*10)/10, bottom:Math.round(r.bottom*10)/10, height:Math.round(r.height*10)/10, width:Math.round(r.width*10)/10, clipped:b.scrollHeight>b.clientHeight+1, display:s.display, visibility:s.visibility };
      }) : [],
      totalsCandidates: candidates
    };
  });
  const dir = testInfo.outputPath(phase);
  await fs.mkdir(path.dirname(dir), { recursive: true });
  await fs.writeFile(dir, JSON.stringify(data, null, 2));
  await page.screenshot({ path: testInfo.outputPath(phase.replace('.json','.png')), fullPage: true });
  await testInfo.attach(phase, { path: dir, contentType: 'application/json' });
  return data;
}

test('open ERP and collect baseline; measure IASGLT004 when test credentials are configured', async ({ page }, testInfo) => {
  const response = await page.goto('/', { waitUntil: 'domcontentloaded' });
  expect(response, 'ERP should return an HTTP response').not.toBeNull();
  expect(response.status(), 'ERP landing page should be reachable').toBeLessThan(500);
  await expect(page.locator('#loginScreen')).toBeVisible({ timeout: 30000 });
  await saveMeasurements(page, testInfo, 'login-baseline.json');

  const username = process.env.ERP_TEST_USER;
  const password = process.env.ERP_TEST_PASSWORD;
  test.skip(!username || !password, 'Protected IASGLT004 measurements require GitHub Actions secrets ERP_TEST_USER and ERP_TEST_PASSWORD.');

  await page.locator('#loginUser').fill(username);
  await page.locator('#loginPassword').fill(password);
  await page.locator('#loginScreen button').filter({ hasText: /دخول|تسجيل الدخول/ }).first().click();
  await expect(page.locator('body')).toHaveClass(/authenticated/, { timeout: 45000 });

  const receiptNav = page.locator('#nav button[data-page="receipts"]');
  await expect(receiptNav).toBeVisible({ timeout: 30000 });
  await receiptNav.click();
  await expect(page.locator('.ias-receipt-screen')).toBeVisible({ timeout: 30000 });

  const metrics = await saveMeasurements(page, testInfo, 'iasglt004-layout.json');
  expect(metrics.buttons.length, 'IASGLT004 toolbar should expose its action buttons').toBeGreaterThan(0);
  expect(metrics.side, 'IASGLT004 toolbar should exist').not.toBeNull();
  expect(metrics.content, 'IASGLT004 voucher content should exist').not.toBeNull();
  expect(metrics.buttons.every(b => b.height > 0 && b.width > 0 && b.display !== 'none' && b.visibility !== 'hidden'), 'Toolbar buttons should be visible and have measurable dimensions').toBeTruthy();
});
