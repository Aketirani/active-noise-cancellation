import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { test } from 'node:test';
import { resolve, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

import { CONFIG } from '../web/config.js';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const root = fileURLToPath(new URL('../', import.meta.url));
const types = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css',
  '.mat':'application/octet-stream', '.svg':'image/svg+xml' };

test('interactive demo: quick mobile smoke test', { timeout: 45000 }, async () => {
  const server = createServer(async (req,res) => {
    try {
      let path = new URL(req.url,'http://localhost').pathname;
      if (path.endsWith('/')) path += 'index.html';
      const file = resolve(root,'.'+path);
      if (!file.startsWith(resolve(root)+sep)) throw Error('Invalid path');
      let bytes = await readFile(file);
      if (path === '/config/parameters.txt') {
        bytes = bytes.toString().replace(/^iterations = .*$/gm, 'iterations = 200')
          .replace(/^experiments = .*$/gm, 'experiments = 2')
          .replace(/^algorithm = .*$/m, 'algorithm = RLS')
          .replace(/^rls_filter_lengths = .*$/m, 'rls_filter_lengths = 10, 12')
          .replace(/^rls_forgetting_factors = .*$/m, 'rls_forgetting_factors = 0.997, 0.999');
      }
      res.writeHead(200,{'Content-Type':types[extname(file)] || 'application/octet-stream'});
      res.end(bytes);
    } catch { res.writeHead(404);res.end(); }
  });
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  let browser;
  try {
    browser = await chromium.launch({headless:true, ...(process.env.CHROMIUM_EXECUTABLE ? {executablePath:process.env.CHROMIUM_EXECUTABLE} : {})});
    const context = await browser.newContext({viewport:{width:390,height:844},isMobile:true,hasTouch:true,acceptDownloads:true});
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror',error=>errors.push(error.message));
    const status = async text => {
      try {
        await page.waitForFunction(text=>document.getElementById('status').textContent===text,text,{timeout:15000});
      } catch (error) {
        const actual = await page.locator('#status').innerText();
        const messages = await page.locator('.error:not([hidden])').allTextContents();
        throw new Error('Expected '+text+'; actual '+actual+'; UI errors: '+messages.join('; ')+'; page errors: '+errors.join('; '), {cause:error});
      }
    };
    const ready = () => status('Experiment Ready');
    await page.goto('http://127.0.0.1:'+server.address().port+'/web/');
    assert.deepEqual(await page.locator('[data-mode]').evaluateAll(nodes=>nodes.map(el=>el.dataset.mode)),['simulation','optimization','noise']);
    assert.deepEqual(await page.locator('.plot-card:has(canvas) h2').allTextContents(), ['Simulation Performance','Simulation Convergence','Optimal Parameters','Noisy Speech Performance','Noisy Speech Convergence','Noisy Speech Comparisons']);
    await ready();
    assert.equal(await page.locator('#sim-ranking .rank-row').count(),7);
    assert.match(await page.locator('#sim-ranking .selected').innerText(),/Wiener/);
    await page.locator('#sim-ranking [data-column=method]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'FxLMS');
    await page.locator('#sim-sort-reset').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'Wiener');
    await page.locator('#sim-performance').tap();
    const readout = page.locator('#sim-performance + .chart-readout');
    assert.equal(await readout.isVisible(),true);
    await page.locator('#simulation-panel .comparison h2').tap();
    assert.equal(await readout.isVisible(),false);
    await page.locator('[data-mode=optimization]').click();
    await ready();
    assert.equal(await page.locator('#opt-table tbody tr').count(),2);
    assert.equal(await page.locator('#opt-table .best-cell').count(),1);
    assert.equal(await page.locator('#opt-best-parameter-label').innerText(),'Optimal Forgetting Factor');
    await page.locator('[data-mode=noise]').click();
    await ready();
    assert.equal(await page.locator('#ranking .rank-row').count(),7);
    assert.equal(await page.locator('#algorithm').inputValue(),CONFIG.noise_reduction.selected_algorithm);
    assert.deepEqual(await page.locator('.spectrogram-grid h3').allTextContents(), ['Clean Speech','Noise Only','Noisy Speech','Filtered Speech – '+CONFIG.noise_reduction.selected_algorithm]);
    assert.equal(await page.locator('#sample').count(),0);
    assert.equal(await page.locator('#play').isEnabled(),true);
    const [download] = await Promise.all([page.waitForEvent('download'),page.locator('#noise-csv').click()]);
    assert.equal(download.suggestedFilename(),'anc-noise.csv');
    assert.equal(await download.failure(),null);
    const [image] = await Promise.all([page.waitForEvent('download'),page.locator('[data-plot=spec-clean]').click()]);
    assert.equal(image.suggestedFilename(),'anc-spec-clean.png');
    assert.equal(await image.failure(),null);
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Horizontal page overflow');
    assert.deepEqual(errors,[]);
    // Invalid configuration should produce a useful message, not a loading screen.
    await page.route('**/config/parameters.txt', async route => {
      const response = await route.fetch();
      const body = (await response.text()).replace(/^selected_algorithm = .*$/m, 'selected_algorithm = Invalid');
      await route.fulfill({response, body});
    });
    await page.reload();
    await status('Experiment Unavailable');
    assert.match(await page.locator('#startup-error').innerText(),/Invalid configured algorithm/);
  } finally {
    await browser?.close();
    await new Promise(resolve=>server.close(resolve));
  }
});
