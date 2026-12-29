import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { test } from 'node:test';
import { resolve, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const root = fileURLToPath(new URL('../', import.meta.url));
const types = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css',
  '.mat':'application/octet-stream', '.svg':'image/svg+xml' };

test('interactive demo: mobile layout, runs, resets, exports, plots, persistence and recovery', { timeout: 120000 }, async () => {
  const server = createServer(async (req,res) => {
    try {
      let path = new URL(req.url,'http://localhost').pathname;
      if (path.endsWith('/')) path += 'index.html';
      const file = resolve(root,'.'+path);
      if (!file.startsWith(resolve(root)+sep)) throw Error('Invalid path');
      const bytes=await readFile(file);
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
        await page.waitForFunction(text=>document.getElementById('status').textContent===text,text,{timeout:45000});
      } catch (error) {
        const actual = await page.locator('#status').innerText();
        const messages = await page.locator('.error:not([hidden])').allTextContents();
        throw new Error('Expected '+text+'; actual '+actual+'; UI errors: '+messages.join('; ')+'; page errors: '+errors.join('; '), {cause:error});
      }
    };
    const ready = () => status('Experiment Ready');
    const download = async locator => {
      const [file] = await Promise.all([page.waitForEvent('download'),locator.click()]);
      assert.equal(await file.failure(),null);
      return file.suggestedFilename();
    };
    await page.addInitScript(()=>{
      const NativeWorker=window.Worker;
      window.Worker=class extends NativeWorker {
        constructor(...args){
          if(window.failNextWorker){window.failNextWorker=false;throw Error('Test worker unavailable');}
          super(...args);
        }
      };
    });
    await page.goto('http://127.0.0.1:'+server.address().port+'/web/');
    assert.deepEqual(await page.locator('[data-mode]').evaluateAll(nodes=>nodes.map(el=>el.dataset.mode)),['simulation','optimization','noise']);
    await ready();
    assert.deepEqual(await page.locator('.sim-tail-label').allTextContents(), ['Final 100 Iterations', 'Final 100 Iterations']);
    assert.equal(await page.locator('#sim-best').innerText(),'FxNLMS');
    assert.match(await page.locator('#sim-ranking .selected').innerText(),/Wiener/);
    await page.locator('#sim-ranking [data-column=mse]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'FxNLMS');
    await page.locator('#sim-ranking [data-column=mse]').click();
    assert.equal(await page.locator('#sim-ranking [data-column=mse]').getAttribute('data-order'),'desc');
    await page.locator('#sim-ranking [data-column=method]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'FxLMS');
    await page.locator('#sim-ranking [data-column=method]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'Wiener');
    await page.locator('#sim-sort-reset').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'Wiener');
    await page.locator('#sim-legend button').first().click();
    assert.equal(await page.locator('#sim-legend button').first().getAttribute('aria-pressed'),'false');
    await page.locator('#sim-performance').focus();
    await page.keyboard.press('ArrowRight');
    assert.match(await page.locator('#sim-performance').getAttribute('aria-description'),/Iterations/);
    const lineReadout = page.locator('#sim-performance + .chart-readout');
    assert.equal(await lineReadout.isVisible(),true);
    await page.keyboard.press('Escape');
    assert.equal(await lineReadout.isVisible(),false);
    await page.locator('#sim-performance').tap();
    assert.equal(await lineReadout.isVisible(),true);
    await page.locator('#simulation-panel .comparison h2').tap();
    assert.equal(await lineReadout.isVisible(),false);
    assert.equal(await page.locator('#sim-performance').getAttribute('aria-description'),null);
    assert.equal(await download(page.locator('#sim-csv')),'anc-simulation.csv');
    assert.equal(await download(page.locator('[data-plot=sim-performance]')),'anc-sim-performance.png');
    assert.equal(await page.locator('#sim-length-Wiener').getAttribute('min'),'10');
    assert.equal(await page.locator('#sim-length-Wiener').getAttribute('max'),'16');
    assert.equal(await page.locator('#sim-NLMS').inputValue(),'0.5');
    for (const [id, initial, next] of [['LMS','0.05',0.06],['NLMS','0.5',0.51],['FxLMS','0.1',0.11],
      ['FxNLMS','0.3',0.31],['RLS','0.997',0.998],['FxRLS','0.997',0.998]]) {
      const field = page.locator('#sim-' + id);
      await field.press('ArrowUp');
      assert.ok(Math.abs(Number(await field.inputValue()) - next) < 1e-10);
      await field.fill(initial);
    }
    await page.locator('#sim-experiments').press('ArrowUp');
    assert.equal(await page.locator('#sim-experiments').inputValue(),'201');
    assert.equal(await page.locator('#sim-experiments').getAttribute('max'),'1000');
    await page.locator('#sim-experiments').fill('3');
    await page.locator('#sim-NLMS').fill('0.2');
    await page.locator('#sim-length-NLMS').fill('14');
    await page.locator('#sim-run').click();
    await ready();
    await page.reload();
    await ready();
    assert.equal(await page.locator('#sim-NLMS').inputValue(),'0.2');
    assert.equal(await page.locator('#sim-length-NLMS').inputValue(),'14');
    assert.equal(await page.locator('#sim-length-Wiener').inputValue(),'10');
    assert.deepEqual(await page.locator('#sim-ranking .rank-header button').allTextContents(),['Method','Filter Length','Step Size','Forgetting Factor','MSE']);
    assert.deepEqual(await page.locator('#sim-ranking .rank-row').filter({has:page.locator('.rank-name', {hasText:/^NLMS$/})}).locator('.rank-parameter').allTextContents(), ['14','0.2','—']);
    await page.locator('#sim-ranking [data-column=length]').click();
    await page.locator('#sim-ranking [data-column=length]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'NLMS');
    await page.locator('#sim-ranking [data-column=step]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'LMS');
    await page.locator('#sim-ranking [data-column=factor]').click();
    assert.equal(await page.locator('#sim-ranking .rank-name').first().innerText(),'RLS');
    await page.reload();
    await ready();
    assert.equal(await page.locator('#sim-ranking [data-column=factor]').getAttribute('data-order'),'asc');
    await page.locator('#sim-sort-reset').click();
    await page.locator('#sim-reset').click();
    await ready();
    assert.equal(await page.locator('#sim-NLMS').inputValue(),'0.5');
    assert.equal(await page.locator('#sim-legend button').first().getAttribute('aria-pressed'),'true');
    await page.locator('[data-mode=optimization]').click();
    await ready();
    assert.equal(await page.locator('#opt-best-length').innerText(),'14');
    await page.locator('#opt-experiments').press('ArrowUp');
    assert.equal(await page.locator('#opt-experiments').inputValue(),'201');
    assert.equal(await page.locator('#opt-experiments').getAttribute('max'),'1000');
    await page.locator('#opt-experiments').fill('200');
    const bestText = await page.locator('#opt-table .best-cell').innerText();
    await page.locator('#opt-table [data-column=length]').click();
    await page.locator('#opt-table [data-column=length]').click();
    assert.equal(await page.locator('#opt-table tbody tr:first-child td:first-child').innerText(),'16');
    await page.locator('#opt-table [data-column="candidate:0.07"]').click();
    assert.equal(await page.locator('#opt-table .best-cell').innerText(),bestText);
    assert.equal(await page.locator('#opt-table tbody tr:first-child td:first-child').innerText(),'14');
    await page.locator('#opt-sort-reset').click();
    assert.equal(await page.locator('#opt-table tbody tr:first-child td:first-child').innerText(),'10');
    await page.locator('#opt-lengths').fill('10, 24');
    await page.locator('#opt-run').click();
    assert.match(await page.locator('#opt-error').innerText(),/4 to 16/);
    await page.locator('#opt-lengths').fill('10, 10');
    await page.locator('#opt-run').click();
    await status('Experiment Unavailable');
    assert.match(await page.locator('#opt-error').innerText(),/distinct/);
    await page.locator('#opt-reset').click();
    await ready();
    for (const name of ['RLS','FxRLS']) {
      await page.locator('#opt-algorithm').selectOption(name);
      assert.equal(await page.locator('#opt-factor-control').isVisible(),true);
      assert.equal(await page.locator('#opt-step-control').isVisible(),false);
      await page.locator('#opt-iterations').fill('200');
      await page.locator('#opt-experiments').fill('3');
      await page.locator('#opt-lengths').fill('10, 12');
      await page.locator('#opt-factors').fill('0.997, 0.999');
      assert.equal(await page.locator('#opt-combinations').innerText(),'4 Parameter Combinations');
      await page.locator('#opt-run').click();
      await ready();
      assert.equal(await page.locator('#opt-best-parameter-label').innerText(),'Optimal Forgetting Factor');
      assert.match(await page.locator('#opt-best-step').innerText(),/^0\.99[79]$/);
      assert.equal(await page.locator('#opt-table tbody tr').count(),2);
      assert.equal(await page.locator('#opt-table .best-cell').count(),1);
      assert.equal(await download(page.locator('#opt-csv')),'anc-optimization.csv');
    }
    await page.locator('#opt-algorithm').selectOption('RLS');
    assert.equal(await page.locator('#opt-factors').inputValue(),'0.997, 0.999');
    await page.locator('#opt-algorithm').selectOption('FxRLS');
    await page.reload();
    await ready();
    assert.equal(await page.locator('#opt-algorithm').inputValue(),'FxRLS');
    assert.equal(await page.locator('#opt-factors').inputValue(),'0.997, 0.999');
    await page.locator('#opt-algorithm').selectOption('Wiener');
    assert.equal(await page.locator('#opt-factor-control').isVisible(),false);
    assert.equal(await page.locator('#opt-step-control').isVisible(),false);
    await page.evaluate(()=>{window.failNextWorker=true;});
    await page.locator('[data-mode=noise]').click();
    await status('Experiment Unavailable');
    assert.equal(await page.locator('#noise-retry').isVisible(),true);
    await page.locator('#noise-retry').click();
    await ready();
    assert.equal(await page.locator('#sample-rate').innerText(),'8,000 Hz');
    assert.equal(await page.locator('#sample-duration').innerText(),'4.00 s');
    await page.locator('#ranking [data-column=method]').click();
    assert.equal(await page.locator('#ranking .rank-name').first().innerText(),'FxLMS');
    await page.locator('#ranking [data-column=mse]').click();
    assert.equal(await page.locator('#ranking [data-column=mse]').getAttribute('data-order'),'asc');
    await page.locator('#noise-sort-reset').click();
    assert.equal(await page.locator('#ranking .rank-name').first().innerText(),'Wiener');
    const heatReadout=page.locator('#spec-clean + .chart-readout');
    await page.locator('#spec-clean').tap();
    assert.equal(await heatReadout.isVisible(),true);
    await page.locator('#spec-noise').tap();
    assert.equal(await heatReadout.isVisible(),false);
    const otherHeatReadout=page.locator('#spec-noise + .chart-readout');
    assert.equal(await otherHeatReadout.isVisible(),true);
    await page.locator('#noise-panel .plot-card h2').first().tap();
    assert.equal(await otherHeatReadout.isVisible(),false);
    assert.equal(await page.locator('#length').getAttribute('max'),'16');
    await page.locator('#length').press('End');
    await page.locator('#length').press('ArrowRight');
    assert.equal(await page.locator('#length').inputValue(),'16');
    await page.locator('#algorithm').selectOption('LMS');
    assert.equal(await page.locator('#length').inputValue(),'10');
    await page.locator('#algorithm').selectOption('Wiener');
    assert.equal(await page.locator('#length').inputValue(),'16');
    await page.locator('#length').evaluate(el=>{el.value='10';el.dispatchEvent(new Event('input',{bubbles:true}));});
    for (const [name,min,max] of [['LMS','0.01','0.15'],['NLMS','0.01','0.15'],['FxLMS','0.01','0.4'],['FxNLMS','0.01','0.15'],['FxRLS','0.997','0.999'],['RLS','0.99','0.999']]) {
      await page.locator('#algorithm').selectOption(name);
      const slider=page.locator('#parameter');
      assert.equal(await slider.getAttribute('min'),min);
      assert.equal(await slider.getAttribute('max'),max);
      await slider.press('End');
      await slider.press('ArrowRight');
      assert.equal(await slider.inputValue(),max);
      await slider.press('Home');
      await slider.press('ArrowLeft');
      assert.equal(await slider.inputValue(),min);
      assert.equal(await page.locator('#parameter-value').evaluate(el=>el.tagName),'OUTPUT');
    }
    await ready();
    await page.locator('[data-signal=noisy]').click();
    await page.locator('#noise').evaluate(el=>{el.value='125';el.dispatchEvent(new Event('input',{bubbles:true}));el.value='135';el.dispatchEvent(new Event('input',{bubbles:true}));});
    await ready();
    assert.equal(await page.locator('#noise-value').innerText(),'135%');
    assert.equal(await download(page.locator('#noise-wav')),'anc-speech-rls.wav');
    await page.reload();
    await ready();
    assert.equal(await page.locator('#algorithm').inputValue(),'RLS');
    assert.equal(await page.locator('#parameter-value').innerText(),'0.990');
    assert.equal(await page.locator('#noise').inputValue(),'135');
    assert.equal(await page.locator('[data-signal].active').innerText(),'Noisy Speech');
    await page.locator('#reset').click();
    await ready();
    assert.equal(await page.locator('#algorithm').inputValue(),'Wiener');
    assert.equal(await page.locator('[data-signal].active').innerText(),'Filtered Speech');
    assert.equal(await page.locator('#noise').inputValue(),'100');
    for (const width of [320,390,1280]) {
      await page.setViewportSize({width,height:844});
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Horizontal page overflow');
    }
    assert.deepEqual(errors,[]);
  } finally {
    await browser?.close();
    await new Promise(resolve=>server.close(resolve));
  }
});
