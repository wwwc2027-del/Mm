const { test, expect } = require('@playwright/test');

const route = '/#/inventory/issue-vouchers';

async function expectUnauthenticatedLoginGate(page) {
  await expect(page.locator('#loginScreen')).toBeVisible();
  await expect(page.locator('#loginForm')).toBeVisible();
  await expect(page.locator('#loginUser')).toBeVisible();
  await expect(page.locator('#loginPassword')).toBeVisible();
  await expect(page.locator('#loginYear')).toBeVisible();
}

test.describe('IASINVT003 direct route and refresh smoke checks', () => {
test('deployed bundle exposes valuation preflight and opening stock setup', async ({ request, baseURL }) => {
  const response = await request.get(`${baseURL}${route}`);
  expect(response.status(), 'deployed document should not be a server error').toBeLessThan(500);
  const html = await response.text();
  expect(html).toContain('inventoryIssueOpenOpeningBalance');
  expect(html).toContain('get_stock_issue_readiness');
  expect(html).toContain('create_stock_opening_balance');
});


  test('opens the direct route and shows the login gate when unauthenticated', async ({ page, baseURL }) => {
    const pageErrors = [];
    page.on('pageerror', error => pageErrors.push(error.message));

    const response = await page.goto(route, { waitUntil: 'domcontentloaded' });
    expect(response, 'navigation should return a document response').not.toBeNull();
    expect(response.status(), 'document response should not be 5xx').toBeLessThan(500);
    await expectUnauthenticatedLoginGate(page);

    expect(page.url()).toBe(`${baseURL}${route}`);
    expect(pageErrors, 'uncaught page errors').toEqual([]);
  });

  test('keeps the direct route and login gate after browser refresh', async ({ page, baseURL }) => {
    await page.goto(route, { waitUntil: 'domcontentloaded' });
    await expectUnauthenticatedLoginGate(page);

    await page.reload({ waitUntil: 'domcontentloaded' });
    await expectUnauthenticatedLoginGate(page);
    expect(page.url()).toBe(`${baseURL}${route}`);
  });

  test('does not return server errors for same-origin requests', async ({ page }) => {
    const serverErrors = [];
    page.on('response', response => {
      if (response.url().startsWith('https://ofuq-erp.onrender.com') && response.status() >= 500) {
        serverErrors.push({ status: response.status(), url: response.url() });
      }
    });
    await page.goto(route, { waitUntil: 'networkidle' });
    await expectUnauthenticatedLoginGate(page);
    expect(serverErrors).toEqual([]);
  });
});
