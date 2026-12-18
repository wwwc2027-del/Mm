const { test, expect } = require('@playwright/test');

const route = '/#/inventory/issue-vouchers';

test.describe('IASINVT003 direct route and refresh smoke checks', () => {
  test('opens the direct route without a server error', async ({ page, baseURL }) => {
    const pageErrors = [];
    page.on('pageerror', error => pageErrors.push(error.message));

    const response = await page.goto(route, { waitUntil: 'domcontentloaded' });
    expect(response, 'navigation should return a document response').not.toBeNull();
    expect(response.status(), 'document response should not be 5xx').toBeLessThan(500);
    await expect(page.locator('body')).not.toBeEmpty();

    // Authentication may redirect to the sign-in screen; this smoke test
    // verifies the direct URL loads without claiming an authenticated UI test.
    expect(page.url()).toContain(baseURL);
    expect(pageErrors, 'uncaught page errors').toEqual([]);
  });

  test('survives a browser refresh on the direct route', async ({ page }) => {
    await page.goto(route, { waitUntil: 'domcontentloaded' });
    await page.reload({ waitUntil: 'domcontentloaded' });
    await expect(page.locator('body')).not.toBeEmpty();
    expect(page.url()).toContain('#/inventory/issue-vouchers');
  });

  test('does not return server errors for same-origin requests', async ({ page }) => {
    const serverErrors = [];
    page.on('response', response => {
      if (response.url().startsWith('https://ofuq-erp.onrender.com') && response.status() >= 500) {
        serverErrors.push({ status: response.status(), url: response.url() });
      }
    });
    await page.goto(route, { waitUntil: 'networkidle' });
    expect(serverErrors).toEqual([]);
  });
});
