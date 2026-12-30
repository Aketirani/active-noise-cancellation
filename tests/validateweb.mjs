import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { readMat, experiment, fir, adaptive, METHODS, DEFAULTS } from '../web/filters.js';
import { simulation, optimization } from '../web/analysis.js';
import { CONFIG, PATHS, parseConfig } from '../web/config.js';
import { SIM_DEFAULTS, validateDemoLengths, validNoiseIntensity, validNoiseParameter, noiseParameterValue } from '../web/parameters.js';
import { defaultSettings, loadSettings, rankOrder, saveSettings } from '../web/ui-state.js';
import { resultRows, wav } from '../web/exports.js';
import { spectrogram } from '../web/charts.js';

const load = async name => {
  const data = await readFile(new URL('../' + PATHS.data.path + PATHS.data[name], import.meta.url));
  return readMat(data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength));
};
const [speech, noise, path, rec] = await Promise.all(['speech','noise','primary_path','example_recording'].map(load));
const shortSpeech = speech.slice(4000, 5024), shortNoise = noise.slice(4000, 5024);
const settings = {iterations:200, experiments:2};
const finite = result => METHODS.forEach(name => {
  assert.ok(!result.results[name].error && Number.isFinite(result.results[name].mse), name);
});

test('shared configuration and bundled signals', () => {
  assert.deepEqual(Object.keys(CONFIG), ['general','simulation','optimization','noise_reduction']);
  assert.equal(speech.length, noise.length);
  assert.equal(rec.length, speech.length);
  assert.ok(path.length > 0);
  assert.equal(SIM_DEFAULTS.NLMS, CONFIG.simulation.nlms_step_size);
  assert.equal(DEFAULTS.NLMS, CONFIG.noise_reduction.nlms_step_size);
  assert.throws(() => parseConfig('[general]\na = 1\na = 2'), /Invalid configuration/);
});

test('known FIR and LMS values, and identity secondary path', () => {
  assert.deepEqual([...fir([1,2],[1,2,3])], [1,4,7]);
  assert.deepEqual([...adaptive('LMS',[1,1,1],[1,1,1],1,.5).out], [0,.5,.75]);
  const x = [.2,-.3,.5,1,-.2,.3], d = [1,.5,-.4,.8,.2,-.1];
  for (const [name, parameter] of [['LMS',.05],['NLMS',.05],['RLS',.997]]) {
    assert.deepEqual([...adaptive('Fx'+name,x,d,2,parameter,[1],[1,0]).out],
      [...adaptive(name,x,d,2,parameter).out]);
  }
});

test('simulation: seven filters, independent parameters and lengths', () => {
  const base = simulation(path,settings);
  const changed = simulation(path,{...settings,lengths:{NLMS:14},parameters:{NLMS:.2}});
  finite(base); finite(changed);
  for (const name of METHODS) {
    if (name === 'NLMS') assert.notEqual(changed.results[name].mse,base.results[name].mse);
    else assert.equal(changed.results[name].mse,base.results[name].mse);
  }
  assert.equal(resultRows('simulation',changed).find(r=>r[0]==='NLMS')[1],14);
  const {max_filter_length, filtered_analysis_min_length} = CONFIG.general;
  assert.throws(()=>simulation(path,{...settings,length:max_filter_length+1}), /filter lengths/);
  assert.throws(()=>simulation(path,{...settings,length:filtered_analysis_min_length-1}), /filter lengths/);
  const unstable = simulation(path,{...settings,parameters:{LMS:10}});
  assert.ok(unstable.results.LMS.error);
  assert.equal(unstable.results.LMS.mse,null);
  for(const name of METHODS.filter(n=>n!=='LMS')) assert.equal(unstable.results[name].mse,base.results[name].mse);
  assert.equal(resultRows('simulation',unstable).find(r=>r[0]==='LMS')[4],null);
});

test('optimization: all seven algorithms and one winning candidate', () => {
  assert.throws(()=>optimization(path,{...settings,algorithm:'LMS',lengths:[CONFIG.general.max_filter_length+1]}), /filter lengths/);
  assert.throws(()=>optimization(path,{...settings,algorithm:'LMS',lengths:[10],steps:Array.from({length:CONFIG.general.max_parameter_candidates+1},(_,i)=>(i+1)/100)}), new RegExp('1–'+CONFIG.general.max_parameter_candidates));
  for (const algorithm of METHODS) {
    const result = optimization(path,{...settings,algorithm,lengths:[10,12],steps:[.03,.05],factors:[.997,.999]});
    assert.ok(Number.isFinite(result.best.mse),algorithm);
    assert.equal(result.candidates.length,algorithm==='Wiener'?2:4);
    assert.equal(resultRows('optimization',result).slice(1).filter(row=>row[5]===true).length,1);
  }
});

test('noise reduction: seven filters, independent lengths and CSV parameters', () => {
  const base = experiment(shortSpeech,shortNoise,path);
  const changed = experiment(shortSpeech,shortNoise,path,{lengths:{LMS:14}});
  finite(base); finite(changed);
  assert.notEqual(base.results.LMS.mse,changed.results.LMS.mse);
  for(const name of METHODS.filter(n=>n!=='LMS')) assert.equal(base.results[name].mse,changed.results[name].mse);
  const rows = resultRows('noise',changed,{sample:'speech',noise:1});
  assert.deepEqual(rows[0].slice(0,5),['Method','Filter Length','Step Size','Forgetting Factor','MSE']);
  assert.equal(rows.find(row=>row[0]==='LMS')[1],14);
  for (const [s,n] of [[shortSpeech,shortNoise.slice(0,512)],[shortSpeech.slice(0,512),shortNoise]]) {
    const trimmed = experiment(s,n,path);
    const expected = experiment(s.slice(0,512),n.slice(0,512),path);
    finite(trimmed);
    assert.equal(trimmed.clean.length,512);
    assert.equal(trimmed.noisy.length,512);
    assert.equal(trimmed.results.Wiener.filtered.length,512);
    assert.equal(trimmed.gain,expected.gain);
    for(const name of METHODS) assert.equal(trimmed.results[name].mse,expected.results[name].mse);
  }
  assert.throws(()=>experiment(shortSpeech,shortNoise,path,{lengths:{LMS:5}}), /increments/);
  assert.throws(()=>experiment(shortSpeech,shortNoise,path,{parameters:{RLS:.9984}}), /increments/);
  assert.throws(()=>experiment(shortSpeech,shortNoise,path,{noise:.26}), /increments/);
});

test('settings persist independently and invalid values fall back', () => {
  const saved = defaultSettings();
  saved.simulation.lengths.NLMS=14;
  saved.optimization.grids.RLS.factors='0.997, 0.999';
  saved.noise.lengths.LMS=16;
  const store = new Map(), storage = {getItem:k=>store.get(k),setItem:(k,v)=>store.set(k,v)};
  saveSettings(storage,saved);
  assert.deepEqual(loadSettings(storage),saved);
  saved.noise.lengths.LMS=5;
  saved.noise.noise=26;
  saved.noise.parameters.RLS=.9984;
  assert.equal(validNoiseIntensity(26),false);
  assert.equal(validNoiseParameter('RLS',.9984),false);
  assert.equal(noiseParameterValue('RLS',.9984),DEFAULTS.RLS);
  saveSettings(storage,saved);
  const restored = loadSettings(storage).noise;
  assert.equal(restored.lengths.LMS,defaultSettings().noise.lengths.LMS);
  assert.equal(restored.noise,defaultSettings().noise.noise);
  assert.equal(restored.parameters.RLS,DEFAULTS.RLS);
  assert.deepEqual(loadSettings({getItem:()=>'{broken'}),defaultSettings());
});

test('sorting and reset preserve order and put unstable results last', () => {
  const results = Object.fromEntries(METHODS.map((name,i)=>[name,{mse:7-i}]));
  results.RLS.error='Unstable';
  assert.deepEqual(rankOrder(results,'asc'),['FxRLS','FxNLMS','FxLMS','NLMS','LMS','Wiener','RLS']);
  assert.deepEqual(rankOrder(results,'default'),METHODS);
});

test('spectrogram frequency and WAV sample rate', async () => {
  const fs = CONFIG.general.sample_rate, n = CONFIG.noise_reduction.spectrogram_window;
  const signal = Float64Array.from({length:n},(_,i)=>Math.sin(2*Math.PI*8*i/n));
  const spec = spectrogram(signal);
  assert.equal(spec.values.indexOf(Math.max(...spec.values)),8);
  const header = new DataView(await wav([-1,0,1],.5).arrayBuffer());
  assert.equal(header.getUint32(24,true),fs);
  assert.equal(header.getUint32(40,true),6);
});
