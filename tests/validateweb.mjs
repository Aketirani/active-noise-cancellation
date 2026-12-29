import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { readMat, experiment, fir, adaptive, METHODS, DEFAULTS } from '../web/filters.js';
const load=async name=>{
  const data=await readFile(new URL('../data/'+name+'.mat',import.meta.url));
  return readMat(data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength));
};
const [speech,rec,noise,bpir]=await Promise.all(['speech','rec','noise','bpir'].map(load));
test('reads published MATLAB vectors',()=>{
  assert.equal(speech.length,32000);assert.equal(rec.length,32000);assert.equal(noise.length,32000);assert.equal(bpir.length,13);
  assert.ok(Math.abs(Math.sqrt(noise.reduce((sum,v)=>sum+v*v,0)/noise.length)-.200474)<1e-6);
});
test('FIR and LMS agree with known samples',()=>{
  assert.deepEqual([...fir([1,2],[1,2,3])],[1,4,7]);
  const {out,w}=adaptive('LMS',[1,1,1],[1,1,1],1,.5);
  assert.deepEqual([...out],[0,.5,.75]);assert.equal(w[0],.875);
});
test('unit secondary path makes Filtered-X updates equivalent to unfiltered updates',()=>{
  const x=[.2,-.3,.5,1,-.2,.3],d=[1,.5,-.4,.8,.2,-.1];
  for(const [name,parameter] of [['LMS',.05],['NLMS',.05],['RLS',.997]]){
    const direct=adaptive(name,x,d,2,parameter).out;
    const filtered=adaptive('Fx'+name,x,d,2,parameter,[1],[1,0]).out;
    assert.deepEqual([...direct],[...filtered]);
  }
});
const LEGACY_NOISE = {LMS:.05,NLMS:.05,RLS:.997,FxLMS:.3,FxNLMS:.1,FxRLS:.997};
test('all seven methods reproduce the original MATLAB reference with original parameters',()=>{
  const output=experiment(speech,noise,bpir,{parameters:LEGACY_NOISE});
  const reference=[7.66032422020142e-5,.000164299108447837,.000149619371154063,.000105244927654565,6.65427201162729e-5,3.7669199457831e-5,1.28384221320116e-5];
  METHODS.forEach((name,i)=>{
    const r=output.results[name];assert.ok(!r.error,name+': '+r.error);assert.ok(r.mse>0&&r.mse<output.inputMSE);
    // MATLAB uses a different random excitation for secondary-path identification.
    const tolerance=name.startsWith('Fx')?.25:.00001;
    assert.ok(Math.abs(r.mse/reference[i]-1)<tolerance,name+': '+r.mse+' expected '+reference[i]);
    assert.equal(r.filtered.length,32000);assert.ok(r.convergence.every(Number.isFinite));
    assert.ok(Math.abs(r.snr-output.inputSNR-r.reduction)<1e-10);
  });
  assert.equal(Object.keys(output.results).sort((a,b)=>output.results[a].mse-output.results[b].mse)[0],'FxRLS');
});
test('alternate sample and adjustable parameters change measurements',()=>{
  const a=experiment(rec,noise,bpir,{length:10,noise:.5});
  const b=experiment(rec,noise,bpir,{length:16,noise:1.5,parameters:{...DEFAULTS,LMS:.08}});
  assert.ok(Math.abs(b.inputMSE/a.inputMSE-9)<1e-9);
  assert.notEqual(a.results.LMS.mse,b.results.LMS.mse);
  for(const method of METHODS)assert.ok(Number.isFinite(b.results[method].mse),method);
});

import { simulation, optimization } from '../web/analysis.js';
import { spectrogram } from '../web/charts.js';

test('full MATLAB-default simulation computes all seven methods and final 100 iterations',()=>{
  let progress=[];
  const sim=simulation(bpir,{},(done,total)=>progress.push([done,total]));
  const reference=[.0018724025953024,.00254425122109736,.00262117618796125,.0019107187519719,.000116072875604943,.0000145271215211748,.0000433048927361982];
  METHODS.forEach((name,i)=>{
    const r=sim.results[name];assert.ok(!r.error,name);
    assert.ok(Math.abs(r.mse/reference[i]-1)<.15,name);
    assert.equal(r.residual.length,2000);assert.equal(r.performance.length,2000);
    const tail=r.curve.slice(-100);assert.equal(r.mse,tail.reduce((sum,v)=>sum+v,0)/100);
  });
  assert.equal(METHODS.reduce((a,b)=>sim.results[a].mse<sim.results[b].mse?a:b),'FxNLMS');
  assert.deepEqual(progress,[[40,200],[80,200],[120,200],[160,200],[200,200]]);
});
test('full default parameter grid finds the same optimum as the MATLAB run',()=>{
  const results=optimization(bpir);
  assert.equal(results.candidates.length,20);
  assert.equal(results.best.length,14);assert.equal(results.best.step,.07);
  assert.ok(results.candidates.every(c=>Number.isFinite(c.mse)&&c.mse>=results.best.mse));
});
test('optimization exercises all seven algorithms with applicable parameter grids',()=>{
  for(const name of METHODS){
    const result=optimization(bpir,{iterations:200,experiments:3,algorithm:name,lengths:[4,8],steps:[.03,.05]});
    const usesStep=name.endsWith('LMS'),usesFactor=name.endsWith('RLS');assert.equal(result.candidates.length,usesStep?4:usesFactor?10:2);assert.equal(result.best.step===null,!usesStep);assert.equal(result.best.factor===null,!usesFactor);
    assert.ok(Number.isFinite(result.best.mse),name);
  }
  assert.throws(()=>simulation(bpir,{iterations:0}),/iterations/);
  assert.throws(()=>optimization(bpir,{lengths:[10,10]}),/distinct/);
});
test('spectrogram locates a 1 kHz sinusoid in the correct FFT bin',()=>{
  const signal=Float64Array.from({length:256},(_,i)=>Math.sin(2*Math.PI*1000*i/8000));
  const spec=spectrogram(signal);
  assert.equal(spec.frames,1);assert.equal(spec.bins,129);
  assert.equal(spec.values.indexOf(Math.max(...spec.values)),32);
});


import { rankOrder, sortResultRows, defaultSettings, loadSettings, saveSettings, createLatestTask } from '../web/ui-state.js';
import { csv, resultRows, wav } from '../web/exports.js';
import { nearestIndex } from '../web/charts.js';

test('comparison sorting preserves default order and puts unstable filters last',()=>{
  const results=Object.fromEntries(METHODS.map((name,i)=>[name,{mse:7-i}]));
  results.RLS.error='Unstable';
  assert.deepEqual(rankOrder(results,'default'),METHODS);
  assert.deepEqual(rankOrder(results,'asc'),['FxRLS','FxNLMS','FxLMS','NLMS','LMS','Wiener','RLS']);
  assert.deepEqual(rankOrder(results,'desc'),['Wiener','LMS','NLMS','FxLMS','FxNLMS','FxRLS','RLS']);
  assert.deepEqual(rankOrder(results,'default'),METHODS);
});

test('unstable secondary identification does not discard independent algorithms',()=>{
  const noiseResult=experiment(speech,noise,bpir,{length:24});
  const simResult=simulation(bpir,{iterations:2000,experiments:3,length:32});
  for(const result of [noiseResult,simResult]){
    assert.ok(Number.isFinite(result.results.Wiener.mse));
    assert.ok(Number.isFinite(result.results.RLS.mse));
    for(const name of ['FxLMS','FxNLMS','FxRLS'])assert.match(result.results[name].error,/Secondary-path/);
  }
  const opt=optimization(bpir,{iterations:2000,experiments:3,algorithm:'FxLMS',lengths:[10,32],steps:[.03]});
  assert.equal(opt.best.length,10);
  assert.match(opt.candidates.find(c=>c.length===32).error,/Secondary-path/);
});

test('settings persistence validates choices and survives denied or malformed storage',()=>{
  const store=new Map();
  const storage={getItem:k=>store.get(k),setItem:(k,v)=>store.set(k,v)};
  const settings=defaultSettings();
  settings.mode='noise';settings.noise.algorithm='RLS';settings.noise.lengths.RLS=16;settings.noise.signal='clean';
  saveSettings(storage,settings);
  assert.deepEqual(loadSettings(storage),settings);
  settings.noise.sample='invalid';settings.noise.lengths.RLS=99;settings.noise.parameters.RLS=2;
  saveSettings(storage,settings);
  const loaded=loadSettings(storage);
  assert.equal(loaded.noise.sample,'speech');assert.equal(loaded.noise.lengths.RLS,10);assert.equal(loaded.noise.parameters.RLS,DEFAULTS.RLS);
  assert.deepEqual(loadSettings({getItem:()=>'{broken'}),defaultSettings());
  assert.doesNotThrow(()=>saveSettings({setItem(){throw Error('disabled');}},settings));
});

test('latest-task controller cancels obsolete queued and running work',()=>{
  let timer=0, callbacks=new Map(), started=[], cancelled=0;
  const clock={setTimeout(fn){callbacks.set(++timer,fn);return timer;},clearTimeout(id){callbacks.delete(id);}};
  const task=createLatestTask(id=>started.push(id),()=>cancelled++,180,clock);
  const first=task.schedule(),second=task.schedule();
  assert.equal(callbacks.size,1);assert.equal(task.current(first),false);
  for(const cb of callbacks.values())cb();
  assert.deepEqual(started,[second]);
  const third=task.schedule(true);assert.deepEqual(started,[second,third]);assert.equal(task.current(second),false);
  task.cancel();assert.equal(task.current(third),false);assert.equal(cancelled,4);
});

test('CSV preserves precision and flags errors; WAV has correct PCM headers',async()=>{
  assert.equal(csv([['a,b','quote"here',0]]),'"a,b","quote""here","0"\r\n');
  const results=Object.fromEntries(METHODS.map(m=>[m,{mse:1e-8}]));
  results.FxRLS={error:'unstable'};
  const rows=resultRows('simulation',{results,iterations:2000,experiments:200,length:10});
  assert.equal(rows.length,8);assert.equal(rows.at(-1)[4],null);assert.equal(rows.at(-1).at(-1),'unstable');
  const blob=wav([-1,0,1],.5);
  const view=new DataView(await blob.arrayBuffer());
  assert.equal(blob.type,'audio/wav');assert.equal(view.getUint32(24,true),8000);
  assert.equal(view.getUint32(40,true),6);assert.equal(view.getInt16(46,true),0);
  assert.equal(view.getInt16(48,true),16384);
});

test('chart inspection finds nearest point on uniform and irregular axes',()=>{
  assert.equal(nearestIndex(null,101,.5),50);
  assert.equal(nearestIndex([0,.2,.9,1],4,.8),2);
  assert.equal(nearestIndex([.5],1,0),0);
});

import { SIM_DEFAULTS, filterParameters, noiseParameterRange, noiseParameterValue, validateDemoLengths } from '../web/parameters.js';
test('each simulation and noise parameter is independent and configurable',()=>{
  const base = {iterations:300,experiments:3,length:10};
  const sim = simulation(bpir,base);
  const ns = experiment(speech,noise,bpir);
  const tweaks = {LMS:.03,NLMS:.2,RLS:.98,FxLMS:.08,FxNLMS:.2,FxRLS:.98};
  for (const [name,value] of Object.entries(tweaks)) {
    const nvalue = name === 'FxNLMS' ? .15 : value;
    const a=simulation(bpir,{...base,parameters:{[name]:value}});
    const b=experiment(speech,noise,bpir,{parameters:{[name]:nvalue}});
    assert.equal(a.parameters[name],value);
    for(const method of METHODS){
      if(method===name){
        assert.notEqual(a.results[method].mse,sim.results[method].mse,name+' simulation');
        assert.notEqual(b.results[method].mse,ns.results[method].mse,name+' noise');
      }else{
        assert.equal(a.results[method].mse,sim.results[method].mse);
        assert.equal(b.results[method].mse,ns.results[method].mse);
      }
    }
    const row=resultRows('simulation',a).find(r=>r[0]===name);
    assert.equal(row[name.endsWith('RLS')?3:2],value);
  }
  assert.throws(()=>simulation(bpir,{...base,parameters:{NLMS:2}}),/NLMS/);
  assert.throws(()=>experiment(speech,noise,bpir,{parameters:{RLS:1.01}}),/RLS/);
  assert.throws(()=>filterParameters(SIM_DEFAULTS,{LMS:0}),/LMS/);
  assert.throws(()=>filterParameters(SIM_DEFAULTS,{RLS:1}),/RLS/);
  assert.throws(()=>optimization(bpir,{...base,algorithm:'NLMS',lengths:[4],steps:[2]}),/less than 2/);
});
test('simulation and noise settings persist independently',()=>{
  const saved=defaultSettings();
  saved.simulation.parameters.NLMS=.7;
  saved.noise.parameters.NLMS=.12;
  saved.simulation.parameters.RLS=2;
  const loaded=loadSettings({getItem:()=>JSON.stringify(saved)});
  assert.equal(loaded.simulation.parameters.NLMS,.7);
  assert.equal(loaded.noise.parameters.NLMS,.12);
  assert.equal(loaded.simulation.parameters.RLS,.997);
  assert.equal(defaultSettings().simulation.parameters.NLMS,.5);
  assert.equal(defaultSettings().noise.parameters.NLMS,.05);
});

test('web defaults come from the shared MATLAB parameter file', async () => {
  const {CONFIG, parseConfig} = await import('../web/config.js');
  const text = await readFile(new URL('../config/parameters.txt',import.meta.url),'utf8');
  assert.deepEqual(parseConfig(text), CONFIG);
  for (const [mode, defaults] of [['simulation',SIM_DEFAULTS],['noise_reduction',DEFAULTS]]) {
    for (const [name,value] of Object.entries(defaults))
      assert.equal(value, CONFIG[mode][name.toLowerCase() + (name.endsWith('RLS') ? '_forgetting_factor' : '_step_size')]);
  }
  assert.throws(()=>parseConfig('[general]\na = 1\na = 2'), /Invalid configuration/);
});
test('both configuration files share section syntax and descriptive path keys', async () => {
  const {CONFIG, PATHS, parseConfig} = await import('../web/config.js');
  const text = await readFile(new URL('../config/config.txt',import.meta.url),'utf8');
  assert.deepEqual(parseConfig(text), PATHS);
  assert.deepEqual(Object.keys(PATHS), ['logs','results','plots','data','images']);
  assert.deepEqual(Object.keys(CONFIG), ['general','simulation','optimization','noise_reduction']);
  assert.deepEqual(parseConfig('# Comment\n[example]\npath = data/\ntext = Europe/Copenhagen\nvalue = 1e-3\nlist = 10, 12, 14\n'), {
    example: {path:'data/', text:'Europe/Copenhagen', value:.001, list:[10,12,14]}
  });
  assert.equal(PATHS.data.speech,'speech.mat');
  assert.equal(PATHS.data.example_recording,'rec.mat');
  assert.throws(()=>parseConfig('[general]\na = 1, invalid'), /Invalid configuration/);
  assert.throws(()=>parseConfig('[general]\na: 1'), /Invalid configuration/);
  assert.throws(()=>parseConfig('a = 1'), /Invalid configuration/);
});
test('noise filter lengths affect only their own algorithm and exports', () => {
  const base = experiment(speech,noise,bpir);
  const updated = experiment(speech,noise,bpir,{lengths:{LMS:14,FxNLMS:12}});
  for (const name of METHODS) {
    if (['LMS','FxNLMS'].includes(name)) assert.notEqual(updated.results[name].mse,base.results[name].mse);
    else assert.equal(updated.results[name].mse,base.results[name].mse);
  }
  const rows = resultRows('noise',updated,{sample:'speech',noise:1});
  assert.equal(rows.find(r=>r[0]==='LMS')[1],14);
  assert.equal(rows.find(r=>r[0]==='FxNLMS')[1],12);
});
test('independent optimization grids and noise lengths persist', () => {
  const settings = defaultSettings();
  settings.noise.lengths.LMS=14;
  settings.optimization.grids.RLS.factors='0.995, 0.999';
  const restored = loadSettings({getItem:()=>JSON.stringify(settings)});
  assert.equal(restored.noise.lengths.LMS,14);
  assert.equal(restored.noise.lengths.Wiener,10);
  assert.equal(restored.optimization.grids.RLS.factors,'0.995, 0.999');
  assert.equal(restored.optimization.grids.FxRLS.factors,settings.optimization.grids.FxRLS.factors);
});


test('noise sliders retain fixed bounds and reject out-of-range stored values',()=>{
  const saved=defaultSettings();
  saved.noise.parameters.LMS=1.29;
  saved.noise.parameters.RLS=.98;
  saved.noise.parameters.FxLMS=.33;
  saved.simulation.parameters.LMS=1.29;
  const loaded=loadSettings({getItem:()=>JSON.stringify(saved)});
  assert.equal(loaded.noise.parameters.LMS,DEFAULTS.LMS);
  assert.equal(loaded.noise.parameters.RLS,DEFAULTS.RLS);
  assert.equal(loaded.noise.parameters.FxLMS,.33);
  assert.equal(loaded.simulation.parameters.LMS,1.29);
  for(const name of Object.keys(DEFAULTS)){
    const {min,max,digits}=noiseParameterRange(name);
    assert.equal(noiseParameterValue(name,min),min);
    assert.equal(noiseParameterValue(name,max),max);
    assert.equal(noiseParameterValue(name,max+1),DEFAULTS[name]);
    assert.equal(noiseParameterValue(name,0),DEFAULTS[name]);
    assert.equal(noiseParameterValue(name,(min+max)/2),Number(((min+max)/2).toFixed(digits)));
  }
});

test('web demo limits length while preserving wider analysis API',()=>{
  validateDemoLengths([4,10,16]);
  validateDemoLengths([10,16],'simulation');
  assert.throws(()=>validateDemoLengths([8],'simulation'),/10 to 16/);
  assert.throws(()=>validateDemoLengths([8],'optimization','FxLMS'),/10 to 16/);
  validateDemoLengths([4,16],'optimization','LMS');
  for (const invalid of [[2],[17],[24],[32],[],[4.5]]) assert.throws(()=>validateDemoLengths(invalid),/4 to 16/);
  const old=defaultSettings();
  old.noise.lengths.Wiener=24;
  delete old.simulation.lengths;
  old.simulation.length='32';
  old.optimization.grids.LMS.lengths='10, 32';
  old.noise.parameters.FxRLS=.990;
  const restored=loadSettings({getItem:()=>JSON.stringify(old)});
  assert.equal(restored.noise.lengths.Wiener,10);
  assert.ok(METHODS.every(name => restored.simulation.lengths[name] === 10));
  assert.equal(restored.optimization.grids.LMS.lengths,'10, 12, 14, 16');
  assert.equal(restored.noise.parameters.FxRLS,DEFAULTS.FxRLS);
  assert.equal(noiseParameterRange('FxRLS').min,.997);
});

test('RLS and FxRLS optimize forgetting factors, report progress and export the winner',()=>{
  for(const algorithm of ['RLS','FxRLS']){
    const progress=[];
    const settings={iterations:200,experiments:3,algorithm,lengths:[10,12],factors:[.995,.997,.999]};
    const result=optimization(bpir,settings,(done,total)=>progress.push([done,total]));
    assert.equal(result.candidates.length,6);
    assert.deepEqual(result.factors,settings.factors);assert.deepEqual(result.steps,[]);
    assert.equal(result.best.step,null);assert.ok(result.factors.includes(result.best.factor));
    assert.deepEqual(progress,[[1,6],[2,6],[3,6],[4,6],[5,6],[6,6]]);
    assert.ok(new Set(result.candidates.filter(c=>c.length===10).map(c=>c.mse)).size>1);
    const rows=resultRows('optimization',result);
    assert.equal(rows[0][3],'Forgetting Factor');
    assert.equal(rows.slice(1).filter(row=>row[5]===true).length,1);
    assert.equal(rows.slice(1).find(row=>row[5])[3],result.best.factor);
    for(const factors of [[1],[0],[.997,.997],[]]) assert.throws(()=>optimization(bpir,{...settings,factors}),/forgetting factors/);
  }
  const w=optimization(bpir,{iterations:200,experiments:2,algorithm:'Wiener',lengths:[10,12],factors:[1]});
  assert.equal(w.candidates.length,2);assert.equal(w.best.factor,null);
});

test('tuned noise defaults improve median residual MSE on both speech samples',()=>{
  const tuned=['RLS','FxLMS','FxNLMS','FxRLS'], ratios=Object.fromEntries(tuned.map(name=>[name,[]]));
  for(const sample of [speech,rec]) for(const intensity of [.5,1,1.5]){
    const original=experiment(sample,noise,bpir,{length:10,noise:intensity,parameters:LEGACY_NOISE});
    const updated=experiment(sample,noise,bpir,{length:10,noise:intensity});
    for(const name of METHODS) assert.ok(Number.isFinite(updated.results[name].mse),name);
    for(const name of tuned)ratios[name].push(updated.results[name].mse/original.results[name].mse);
  }
  for(const name of tuned){
    const ordered=ratios[name].sort((a,b)=>a-b);
    assert.ok((ordered[2]+ordered[3])/2 < 1,name+' median MSE should improve');
  }
});

test('simulation filter lengths affect only their own algorithm and exports', () => {
  const base = {iterations:300,experiments:3};
  const reference = simulation(bpir,base);
  for (const name of METHODS) {
    const result = simulation(bpir,{...base,lengths:{[name]:14}});
    assert.equal(result.lengths[name],14);
    for (const method of METHODS) {
      if (method === name) assert.notEqual(result.results[method].mse,reference.results[method].mse);
      else assert.equal(result.results[method].mse,reference.results[method].mse);
    }
    assert.equal(resultRows('simulation',result).find(row=>row[0]===name)[1],14);
  }
  assert.throws(()=>simulation(bpir,{...base,lengths:{LMS:0}}),/filter taps/);
});

test('three mode settings and individual simulation lengths persist independently', () => {
  const saved = defaultSettings();
  saved.simulation.lengths.NLMS=14;
  saved.simulation.iterations='1000';
  saved.simulation.experiments='3';
  saved.optimization.iterations='3000';
  saved.optimization.experiments='5';
  saved.noise.lengths.Wiener=16;
  const loaded=loadSettings({getItem:()=>JSON.stringify(saved)});
  assert.deepEqual(loaded,saved);
  assert.equal(loaded.simulation.lengths.LMS,10);
  delete saved.simulation.lengths;
  saved.simulation.length='12';
  assert.ok(METHODS.every(name=>loadSettings({getItem:()=>JSON.stringify(saved)}).simulation.lengths[name]===10));
});

test('simulation and noise export separate step and forgetting factor columns', () => {
  const sim = simulation(bpir,{iterations:200,experiments:2,lengths:{RLS:14}});
  const rows = resultRows('simulation',sim);
  assert.deepEqual(rows[0].slice(0,5),['Method','Filter Length','Step Size','Forgetting Factor','MSE']);
  assert.deepEqual(rows.find(r=>r[0]==='RLS').slice(0,4),['RLS',14,null,SIM_DEFAULTS.RLS]);
  assert.deepEqual(rows.find(r=>r[0]==='LMS').slice(0,4),['LMS',10,SIM_DEFAULTS.LMS,null]);
  assert.deepEqual(rows.find(r=>r[0]==='Wiener').slice(0,4),['Wiener',10,null,null]);
  const noiseRows = resultRows('noise',experiment(speech,noise,bpir),{sample:'speech',length:10,noise:1,parameters:DEFAULTS});
  assert.deepEqual(noiseRows[0].slice(0,5),rows[0].slice(0,5));
});
test('optimization candidate order does not change candidate measurements', () => {
  const options = {iterations:200,experiments:3,algorithm:'LMS',lengths:[10,14],steps:[.03,.05]};
  const a = optimization(bpir,options);
  const b = optimization(bpir,{...options,lengths:[14,10],steps:[.05,.03]});
  for (const candidate of a.candidates) {
    const other = b.candidates.find(c=>c.length===candidate.length && c.step===candidate.step);
    assert.equal(other.mse,candidate.mse);
  }
  assert.deepEqual(a.best,b.best);
});

test('column sorting uses raw values and preserves default order, missing values and ties', () => {
  const results = Object.fromEntries(METHODS.map((name,i)=>[name,{mse:i+1}]));
  results.NLMS.error = 'unstable';
  const meta = {lengths:{Wiener:14,LMS:10,NLMS:4,RLS:12,FxLMS:10,FxNLMS:16,FxRLS:10},
    parameters:{LMS:.1,NLMS:.2,RLS:.997,FxLMS:.05,FxNLMS:.5,FxRLS:.999}};
  assert.deepEqual(rankOrder(results,'asc','method'),['FxLMS','FxNLMS','FxRLS','LMS','RLS','Wiener','NLMS']);
  assert.deepEqual(rankOrder(results,'desc','length',meta),['FxNLMS','Wiener','RLS','LMS','FxLMS','FxRLS','NLMS']);
  assert.deepEqual(rankOrder(results,'asc','step',meta),['FxLMS','LMS','FxNLMS','Wiener','NLMS','RLS','FxRLS']);
  assert.deepEqual(rankOrder(results,'desc','factor',meta),['FxRLS','RLS','Wiener','LMS','NLMS','FxLMS','FxNLMS']);
  assert.deepEqual(rankOrder(results,'default','factor',meta),METHODS);
  const items = [{mse:1e-4},{mse:2e-6},{mse:NaN},{mse:2e-6}];
  assert.deepEqual(sortResultRows(items,'asc',x=>x.mse),[items[1],items[3],items[0],items[2]]);
  assert.deepEqual(sortResultRows(items,'desc',x=>x.mse),[items[0],items[1],items[3],items[2]]);
  const settings = defaultSettings();
  settings.simulation.sortColumn='step'; settings.simulation.order='desc';
  settings.optimization.sortColumn='candidate:0.07'; settings.optimization.order='asc';
  assert.deepEqual(loadSettings({getItem:()=>JSON.stringify(settings)}),settings);
});

test('simulation and optimization accept more than 200 experiments', () => {
  const count = 201, settings = {iterations:100,experiments:count};
  assert.equal(simulation(bpir,settings).experiments,count);
  assert.equal(optimization(bpir,{...settings,algorithm:'Wiener',lengths:[10]}).experiments,count);
  assert.throws(()=>simulation(bpir,{...settings,experiments:1001}),/1–1000 experiments/);
  assert.throws(()=>optimization(bpir,{...settings,experiments:1001,lengths:[10]}),/1–1000 experiments/);
  const saved = defaultSettings();
  saved.simulation.experiments='1000'; saved.optimization.experiments='201';
  assert.deepEqual(loadSettings({getItem:()=>JSON.stringify(saved)}),saved);
});
