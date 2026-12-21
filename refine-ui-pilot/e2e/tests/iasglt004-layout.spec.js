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
        const p=b.parentElement; const ps=p?getComputedStyle(p):null; return { text:(b.innerText||b.getAttribute('aria-label')||'').trim(), y:Math.round(r.y*10)/10, bottom:Math.round(r.bottom*10)/10, height:Math.round(r.height*10)/10, width:Math.round(r.width*10)/10, clipped:b.scrollHeight>b.clientHeight+1, display:s.display, visibility:s.visibility, flex:s.flex, flexGrow:s.flexGrow, flexBasis:s.flexBasis, minHeight:s.minHeight, margin:s.margin, parentTag:p?.tagName||null, parentClass:typeof p?.className==='string'?p.className:'', parentDisplay:ps?.display||null, parentFlex:ps?.flex||null, parentHeight:p?Math.round(p.getBoundingClientRect().height*10)/10:null };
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

test('public ERP landing page loads in Chromium', async ({ page }, testInfo) => {
  const response = await page.goto('/', { waitUntil: 'domcontentloaded' });
  expect(response, 'ERP should return an HTTP response').not.toBeNull();
  expect(response.status(), 'ERP landing page should be reachable').toBeLessThan(500);
  await expect(page.locator('#loginScreen')).toBeVisible({ timeout: 30000 });
  await saveMeasurements(page, testInfo, 'login-baseline.json');
});

test('IASGLT004 toolbar and voucher geometry are measurable after login', async ({ page }, testInfo) => {
  const username = process.env.ERP_TEST_USER;
  const password = process.env.ERP_TEST_PASSWORD;
  test.skip(!username || !password, 'Protected IASGLT004 measurements require GitHub Actions secrets ERP_TEST_USER and ERP_TEST_PASSWORD.');

  const response = await page.goto('/', { waitUntil: 'domcontentloaded' });
  expect(response).not.toBeNull();
  expect(response.status()).toBeLessThan(500);
  await expect(page.locator('#loginScreen')).toBeVisible({ timeout: 30000 });

  await page.locator('#loginUser').fill(username);
  await page.locator('#loginPassword').fill(password);
  const browserErrors = [];
  page.on('pageerror', error => browserErrors.push(error.message));
  await page.locator('#loginSubmit').click();

  // Wait for either a successful authenticated state or the ERP's own login error.
  await page.waitForFunction(() => {
    const body = document.body;
    const message = document.querySelector('#loginError')?.textContent?.trim() || '';
    return body.classList.contains('authenticated') || message.length > 0;
  }, { timeout: 45000 }).catch(() => {});

  const loginState = await page.evaluate(() => ({
    bodyClass: document.body.className,
    loginError: document.querySelector('#loginError')?.textContent?.trim() || '',
    startupErrors: window.__ofuqStartupErrors || [],
    loginScreenVisible: !!document.querySelector('#loginScreen') &&
      getComputedStyle(document.querySelector('#loginScreen')).display !== 'none'
  }));
  await testInfo.attach('login-diagnostics.json', {
    body: JSON.stringify({ ...loginState, browserErrors }, null, 2),
    contentType: 'application/json'
  });
  if (!loginState.bodyClass.split(/\\s+/).includes('authenticated')) {
    throw new Error('ERP login did not authenticate. ERP message: ' +
      (loginState.loginError || 'No login error was displayed') +
      (loginState.startupErrors.length ? ' | Startup errors: ' + loginState.startupErrors.join(' | ') : '') +
      (browserErrors.length ? ' | Browser errors: ' + browserErrors.join(' | ') : ''));
  }

  // The ERP menu nests the receipt entry inside collapsed <details> groups.
  // Open only the ancestor groups of the exact IASGLT004 entry before clicking it.
  const receiptNav = page.locator('#nav button[data-page="receipts"]').filter({ hasText: 'IASGLT004' }).first();
  await expect(receiptNav).toHaveCount(1, { timeout: 30000 });
  await receiptNav.evaluate(button => {
    let parent = button.parentElement;
    while (parent) {
      if (parent instanceof HTMLDetailsElement) parent.open = true;
      parent = parent.parentElement;
    }
  });
  await expect(receiptNav).toBeVisible({ timeout: 30000 });
  await receiptNav.click();
  await expect(page.locator('.ias-receipt-screen')).toBeVisible({ timeout: 30000 });

  const baseline = await saveMeasurements(page, testInfo, 'iasglt004-before-preview.json');
  expect(baseline.buttons.length, 'IASGLT004 toolbar should expose its action buttons').toBeGreaterThan(0);
  expect(baseline.side, 'IASGLT004 toolbar should exist').not.toBeNull();
  expect(baseline.content, 'IASGLT004 voucher content should exist').not.toBeNull();
  expect(baseline.buttons.every(b => b.height > 0 && b.width > 0 && b.display !== 'none' && b.visibility !== 'hidden'), 'Toolbar buttons should be visible and have measurable dimensions').toBeTruthy();

  // Preview a narrowly scoped flex fix in-browser only; this does not alter the live ERP.
  await page.addStyleTag({ content: `
    #view .ias-receipt-screen .gl-classic-side {
      display:flex!important; flex-direction:column!important; align-items:stretch!important;
    }
    #view .ias-receipt-screen .gl-classic-side .ir-actions {
      display:flex!important; flex:1 1 auto!important; flex-direction:column!important;
      align-items:stretch!important; min-height:0!important; width:100%!important;
    }
    #view .ias-receipt-screen .gl-classic-side .ir-action-row { display:contents!important; }
    #view .ias-receipt-screen .gl-classic-side button {
      flex:1 1 43px!important; height:auto!important; min-height:43px!important;
      max-height:none!important; width:100%!important; margin:0!important;
    }
  `});
  const preview = await saveMeasurements(page, testInfo, 'iasglt004-flex-preview.json');
  expect(preview.buttons.every(b => b.height >= 43 && !b.clipped), 'Preview buttons must retain readable minimum height without clipping').toBeTruthy();
  const lastButton = preview.buttons[preview.buttons.length - 1];
  const sideBottom = preview.side.y + preview.side.height;
  expect(Math.abs(sideBottom - lastButton.bottom), 'Preview should distribute buttons down to the toolbar bottom').toBeLessThanOrEqual(20);
});
