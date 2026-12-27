import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { readMat, experiment, fir, adaptive, METHODS, DEFAULTS } from '../docs/demo/filters.js';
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
test('all seven methods produce finite default results close to MATLAB reference',()=>{
  const output=experiment(speech,noise,bpir);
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

import { simulation, optimization } from '../docs/demo/analysis.js';
import { spectrogram } from '../docs/demo/charts.js';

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
test('optimization exercises all seven algorithms, including length-only filters',()=>{
  for(const name of METHODS){
    const result=optimization(bpir,{iterations:200,experiments:3,algorithm:name,lengths:[4,8],steps:[.03,.05]});
    const usesStep=name.endsWith('LMS');assert.equal(result.candidates.length,usesStep?4:2);assert.equal(result.best.step===null,!usesStep);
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


test('comparison sorting preserves default order and puts unstable filters last',async()=>{
  const source=await readFile(new URL('../docs/demo/app.js',import.meta.url),'utf8');
  const code=source.slice(source.indexOf('function rankOrder('),source.indexOf('\nfunction ranking('));
  const rankOrder=new Function('METHODS',code+';return rankOrder;')(METHODS);
  const results=Object.fromEntries(METHODS.map((name,i)=>[name,{mse:7-i}]));
  results.RLS.error='Unstable';
  assert.deepEqual(rankOrder(results,'default'),METHODS);
  assert.deepEqual(rankOrder(results,'asc'),['FxRLS','FxNLMS','FxLMS','NLMS','LMS','Wiener','RLS']);
  assert.deepEqual(rankOrder(results,'desc'),['Wiener','LMS','NLMS','FxLMS','FxNLMS','FxRLS','RLS']);
  assert.deepEqual(rankOrder(results,'default'),METHODS);
});
