import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import { readMat, experiment, fir, adaptive, wiener, METHODS, DEFAULTS } from '../web/filters.js';
import { simulation, optimization } from '../web/analysis.js';
import { CONFIG, PATHS, parseConfig } from '../web/config.js';
import { SIM_DEFAULTS, validateDemoLengths, validNoiseIntensity, validNoiseParameter, noiseParameterValue } from '../web/parameters.js';
import { defaultSettings, rankOrder, parseList } from '../web/ui-state.js';
import { resultRows, wav } from '../web/exports.js';
import { spectrogram } from '../web/charts.js';

const load = async name => {
  const data = await readFile(new URL('../' + PATHS.data.path + PATHS.data[name], import.meta.url));
  return readMat(data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength));
};
const [speech, noise, path] = await Promise.all(['speech','noise','primary_path'].map(load));
const shortSpeech = speech.slice(4000, 5024), shortNoise = noise.slice(4000, 5024);
const settings = {iterations:200, experiments:2};
const finite = result => METHODS.forEach(name => {
  assert.ok(!result.results[name].error && Number.isFinite(result.results[name].mse), name);
});

test('shared configuration and bundled signals', () => {
  assert.deepEqual(Object.keys(CONFIG), ['general','simulation','optimization','noise_reduction']);
  assert.equal(speech.length, noise.length);
  assert.ok(path.length > 0);
  assert.equal(SIM_DEFAULTS.NLMS, CONFIG.simulation.nlms_step_size);
  assert.equal(DEFAULTS.NLMS, CONFIG.noise_reduction.nlms_step_size);
  assert.throws(() => parseConfig('[general]\na = 1\na = 2'), /Invalid configuration/);
});

test('known FIR and LMS values, and identity secondary path', () => {
  assert.deepEqual([...fir([1,2],[1,2,3])], [1,4,7]);
  assert.deepEqual([...adaptive('LMS',[1,1,1],[1,1,1],1,.5).out], [0,.5,.75]);
  assert.deepEqual([...wiener([0,0,0], [1,2,3], 2)], [0,0,0]);
  const x = [.2,-.3,.5,1,-.2,.3], d = [1,.5,-.4,.8,.2,-.1];
  for (const [name, parameter] of [['LMS',.05],['NLMS',.05],['RLS',.997]]) {
    assert.deepEqual([...adaptive('Fx'+name,x,d,2,parameter,[1],[1,0],.1).out],
      [...adaptive(name,x,d,2,parameter,undefined,undefined,.1).out]);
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
  assert.deepEqual(resultRows('simulation',changed)[0], ['Method','Filter Length','Step Size','Forgetting Factor','MSE','Iterations','Experiments']);
  assert.ok(resultRows('simulation',changed).every(row=>row.length===7));
  assert.equal(resultRows('simulation',changed).find(r=>r[0]==='NLMS')[1],14);
  const {max_filter_length, filtered_analysis_min_length} = CONFIG.general;
  assert.throws(()=>simulation(path,{...settings,length:max_filter_length+1}), /filter lengths/);
  assert.throws(()=>simulation(path,{...settings,lengths:{FxLMS:filtered_analysis_min_length-1}}), /filter lengths/);
  finite(simulation(path,{...settings,lengths:{Wiener:4}}));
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
    assert.deepEqual(resultRows('optimization',result)[0], ['Algorithm','Filter Length','Step Size','Forgetting Factor','MSE','Best','Iterations','Experiments']);
    assert.ok(resultRows('optimization',result).every(row=>row.length===8));
    assert.equal(resultRows('optimization',result).slice(1).filter(row=>row[5]===true).length,1);
  }
});

test('optimization: candidate order does not change results', () => {
  const options = {...settings, algorithm:'FxLMS', lengths:[10,12], steps:[.03,.05]};
  const a = optimization(path,options);
  const b = optimization(path,{...options,lengths:[12,10],steps:[.05,.03]});
  for (const row of a.candidates)
    assert.equal(row.mse,b.candidates.find(r=>r.length===row.length && r.step===row.step).mse);
  assert.deepEqual(a.best,b.best);
});

test('noise reduction: seven filters, independent lengths and CSV parameters', () => {
  const base = experiment(shortSpeech,shortNoise,path);
  const changed = experiment(shortSpeech,shortNoise,path,{lengths:{LMS:14}});
  finite(base); finite(changed);
  assert.notEqual(base.results.LMS.mse,changed.results.LMS.mse);
  for(const name of METHODS.filter(n=>n!=='LMS')) assert.equal(base.results[name].mse,changed.results[name].mse);
  const rows = resultRows('noise',changed,{noise:1});
  assert.deepEqual(rows[0],['Method','Filter Length','Step Size','Forgetting Factor','MSE','Noise Intensity (%)','Input SNR (dB)','Output SNR (dB)','Noise Reduction (dB)']);
  assert.ok(rows.every(row=>row.length===9));
  assert.equal(rows.find(row=>row[0]==='LMS')[1],14);
  assert.equal(rows[0][5], 'Noise Intensity (%)');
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
  assert.throws(()=>experiment(shortSpeech,shortNoise,path,{lengths:{LMS:CONFIG.general.max_filter_length+1}}), /increments/);
  assert.throws(()=>experiment(shortSpeech,shortNoise,path,{parameters:{RLS:.998405}}), /increments/);
  assert.throws(()=>experiment(shortSpeech,shortNoise,path,{noise:.26}), /increments/);
});

test('configuration defaults and candidate lists', () => {
  const settings = defaultSettings();
  assert.equal(settings.optimization.algorithm, CONFIG.optimization.algorithm);
  settings.simulation.lengths.NLMS = 14;
  assert.equal(defaultSettings().simulation.lengths.NLMS, CONFIG.simulation.nlms_filter_length);
  assert.deepEqual(parseList('10, 12, 14'), [10, 12, 14]);
  assert.deepEqual(parseList('10,,12'), []);
  assert.deepEqual(parseList('0xA,12'), []);
  assert.equal(validNoiseIntensity(26), false);
  assert.equal(validNoiseParameter('RLS', .998405), false);
  assert.equal(validNoiseParameter('RLS', .99999), true);
  assert.equal(validateDemoLengths([13], 'noise'), undefined);
  assert.equal(noiseParameterValue('RLS', .998405), DEFAULTS.RLS);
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
