import { SIM_DEFAULTS, PARAMETER_NAMES, filterParameters, noiseParameterRange, noiseParameterValue, validateDemoLengths, demoMinLength, GENERAL, SIMULATION, OPTIMIZATION, NOISE, MAX_DEMO_LENGTH } from './parameters.js?v=20';
import { FS, METHODS, DEFAULTS } from './filters.js?v=20';
import { USES_STEP, USES_FACTOR } from './analysis.js?v=20';
import { COLORS, legend, lineChart, spectrogram, heatmap, visibleSeries, resetLegend } from './charts.js?v=20';
import { defaultSettings, loadSettings, saveSettings, rankOrder, sortResultRows, createLatestTask, parseList } from './ui-state.js?v=20';
import { csv, resultRows, wav, download, plotImage } from './exports.js?v=20';
const $ = id => document.getElementById(id);
const ui = Object.fromEntries(['sample', 'algorithm', 'noise', 'length', 'parameter', 'parameter-label', 'parameter-value', 'parameter-min', 'parameter-max', 'parameter-control', 'noise-value', 'length-value', 'reset', 'status', 'error', 'input-snr', 'output-snr', 'metric-method', 'reduction', 'mse', 'chart-method', 'ranking', 'wave', 'chart', 'playback-state', 'play', 'seek', 'elapsed', 'duration', 'audio'].map(id => [id, $(id)]));
let storage;
try {
  storage = window.localStorage;
} catch {}
const saved = loadSettings(storage);
const resultSort = Object.fromEntries(['simulation', 'optimization', 'noise'].map(name =>
  [name, {column: saved[name].sortColumn, order: saved[name].order}]));
const defaults = defaultSettings();
let optGrids = saved.optimization.grids, optSelected = saved.optimization.algorithm;
const settings = {lengths: {...saved.noise.lengths}, noise: saved.noise.noise / 100, parameters: {...saved.noise.parameters}};
let mode = saved.mode, noiseStatus = {text: 'Ready', pending: false}, stfts = null;
let output = null, algorithm = saved.noise.algorithm, signal = saved.noise.signal, noiseInitialized = false, busy = false, url, currentSamples = null, lastTime = 0;
let noiseWorker = null, completedNoiseSettings = null;
const readSimLengths = () => Object.fromEntries(METHODS.map(name => [name, Number($('sim-length-' + name).value)]));
const readSimParameters = () => Object.fromEntries(PARAMETER_NAMES.map(name => [name, Number($('sim-' + name).value)]));
function persist() {
  rememberOpt();
  saveSettings(storage, {
    mode,
    noise: {
      sample: ui.sample.value,
      algorithm,
      noise: Number(ui.noise.value),
      lengths: settings.lengths,
      parameters: settings.parameters,
      signal,
      order: resultSort.noise.order, sortColumn: resultSort.noise.column
    },
    simulation: {
      iterations: $('sim-iterations').value,
      experiments: $('sim-experiments').value,
      lengths: readSimLengths(),
      parameters: readSimParameters(),
      order: resultSort.simulation.order, sortColumn: resultSort.simulation.column
    },
    optimization: {
      algorithm: optSelected,
      grids: optGrids,
      iterations: $('opt-iterations').value,
      experiments: $('opt-experiments').value,
      order: resultSort.optimization.order, sortColumn: resultSort.optimization.column
    }
  });
}
const db = v => Number.isFinite(v)?(v > 0?'+': '' ) +v.toFixed(2) + ' dB': '—';
const fmt = v => Number.isFinite(v)?v.toExponential(2): '—';
function displayStatus(text, pending = false) {
  ui.status.textContent = text;
  ui.status.parentElement.classList.toggle('busy', pending);
  ui.status.parentElement.classList.toggle('failed', text.includes('Unavailable'));
}
function setStatus(text, pending = false) {
  noiseStatus = {text, pending};
  if (mode === 'noise')displayStatus(text, pending);
}
function showError(message) {
  ui.error.hidden = !message;
  ui.error.textContent = message || '';
}
function controls() {
  ui.length.value = settings.lengths[algorithm];
  ui['length-value'].textContent = ui.length.value;
  ui['parameter-control'].hidden = algorithm === 'Wiener';
  if (algorithm === 'Wiener')return;
  const range = noiseParameterRange(algorithm);
  ui['parameter-label'].textContent = algorithm.endsWith('RLS') ? 'Forgetting Factor' : 'Step Size';
  const value = noiseParameterValue(algorithm, settings.parameters[algorithm]);
  settings.parameters[algorithm] = value;
  ui.parameter.min = range.min;
  ui.parameter.max = range.max;
  ui.parameter.step = range.step;
  ui.parameter.value = value;
  ui['parameter-min'].textContent = range.min.toFixed(range.digits);
  ui['parameter-max'].textContent = range.max.toFixed(range.digits);
  ui['parameter-value'].textContent = value.toFixed(range.digits);
}
function choose(name) {
  algorithm = name;
  ui.algorithm.value = name;
  controls();
  persist();
  if (output && !busy)render();
}
function clearNoiseOutput() {
  output = null;
  currentSamples = null;
  stfts = null;
  lastTime = 0;
  ui.audio.pause();
  ui.audio.removeAttribute('src');
  ui.audio.load();
  if (url) {
    URL.revokeObjectURL(url);
    url = null;
  }
  ui.play.disabled = true;
  ui.seek.disabled = true;
  ui.seek.value = 0;
  ui.elapsed.textContent = '0:00';
  $('sample-duration').textContent = '—';
  ui.duration.textContent = '0:00';
  ui['playback-state'].textContent = 'Ready';
  for (const key of ['input-snr', 'output-snr', 'reduction', 'mse'])ui[key].textContent = '—';
  ui.ranking.replaceChildren();
  drawWave();
  drawNoisePlots();
  updateExports('noise');
}
function noiseFailure(message) {
  busy = false;
  clearNoiseOutput();
  showError(message);
  setStatus('Experiment Unavailable');
  $('noise-retry').hidden = false;
}
const latestNoise = createLatestTask(id => {
  if (!latestNoise.current(id))return;
  settings.noise = Number(ui.noise.value) / 100;
  const snapshot = {...settings, lengths: {...settings.lengths}, parameters: {...settings.parameters}, sample: ui.sample.value};
  setStatus('Computing Filters…', true);
  let worker;
  try {
    worker = new Worker(new URL('./worker.js?v=20', import.meta.url), {type: 'module'});
    noiseWorker = worker;
    worker.onmessage = ({data: {ready, id: reply, output: result, error}}) => {
      if (ready && noiseWorker === worker && latestNoise.current(id)) {
        worker.postMessage({id, sample: snapshot.sample, settings: snapshot});
        return;
      }
      if (!latestNoise.current(reply) || noiseWorker !== worker)return;
      worker.terminate();
      noiseWorker = null;
      busy = false;
      if (error) {
        noiseFailure(error);
        return;
      }
      output = result;
      completedNoiseSettings = snapshot;
      setStatus('Experiment Ready');
      render();
    };
    worker.onerror = () => {
      if (noiseWorker !== worker || !latestNoise.current(id))return;
      worker.terminate();
      noiseWorker = null;
      noiseFailure('The filter worker could not start. Try again or open the demo over HTTPS.');
    };
  }catch (error) {
    worker?.terminate();
    noiseWorker = null;
    noiseFailure(error.message);
  }
}, () => {
  noiseWorker?.terminate();
  noiseWorker = null;
});
function requestRun(immediate = true) {
  noiseInitialized = true;
  const wasBusy = busy;
  busy = true;
  showError('');
  $('noise-retry').hidden = true;
  if (!wasBusy || output) clearNoiseOutput();
  setStatus(immediate?'Computing Filters…': 'Updating Experiment…', true);
  persist();
  latestNoise.schedule(immediate);
}
function queueRun() {
  requestRun(false);
}
ui.algorithm.addEventListener('change', () => choose(ui.algorithm.value));
ui.sample.addEventListener('change', () => requestRun());
ui.noise.addEventListener('input', () => {
  ui['noise-value'].textContent = ui.noise.value + '%';
  queueRun();
});
ui.length.addEventListener('input', () => {
  settings.lengths[algorithm] = Number(ui.length.value);
  ui['length-value'].textContent = ui.length.value;
  queueRun();
});
ui.parameter.addEventListener('input', () => {
  const {digits} = noiseParameterRange(algorithm);
  const value = noiseParameterValue(algorithm, Number(ui.parameter.value));
  settings.parameters[algorithm] = value;
  ui['parameter-value'].textContent = value.toFixed(digits);
  queueRun();
});
$('noise-retry').addEventListener('click', () => requestRun());
ui.reset.addEventListener('click', () => {
  ui.sample.value = defaults.noise.sample;
  ui.algorithm.value = defaults.noise.algorithm;
  algorithm = defaults.noise.algorithm;
  ui.noise.value = defaults.noise.noise;
  settings.lengths = {...defaults.noise.lengths};
  ui['noise-value'].textContent = ui.noise.value + '%';
  settings.parameters = {...DEFAULTS};
  signal = defaults.noise.signal;
  selectSignal();
  controls();
  resetResultOrder('noise');
  resetLegend($('noise-legend'));
  resetLegend($('noise-conv-legend'));
  requestRun();
});
for (const button of document.querySelectorAll('[data-signal]'))button.addEventListener('click', () => {
  signal = button.dataset.signal;
  selectSignal();
  persist();
});
function render() {
  const result = output.results[algorithm];
  $('sample-duration').textContent = (output.clean.length / FS).toFixed(2) + ' s';
  ui['input-snr'].textContent = db(output.inputSNR);
  ui['output-snr'].textContent = result.error?'—': db(result.snr);
  ui.reduction.textContent = result.error?'—': db(result.reduction);
  ui['metric-method'].textContent = algorithm;
  ui['chart-method'].textContent = algorithm;
  ui.mse.textContent = result.error?'—': fmt(result.mse);
  showError(result.error);
  renderNoiseRanking();
  prepareSpectrograms();
  drawNoisePlots();
  selectSignal();
  updateExports('noise');
}
function renderNoiseRanking() {
  if (!output)return;
  const heading = document.createElement('div');
  heading.className = 'rank-header';
  for (const [key,label] of [['method','Method'],['length','Filter Length'],['step','Step Size'],['factor','Forgetting Factor'],['mse','MSE']]) heading.append(sortHeader('noise',key,label));
  ui.ranking.replaceChildren(heading, ...ranking(output.results, algorithm, choose, resultSort.noise, output));
}
function selectSignal() {
  for (const button of document.querySelectorAll('[data-signal]')) {
    const active = button.dataset.signal === signal;
    button.classList.toggle('active', active);
    button.setAttribute('aria-pressed', String(active));
  }
  if (!output || busy)return;
  currentSamples = signal === 'filtered'?output.results[algorithm].filtered: output[signal];
  ui.audio.pause();
  if (url) {
    URL.revokeObjectURL(url);
    url = null;
  }
  document.querySelector('[data-plot=wave]').disabled = !currentSamples;
  if (!currentSamples) {
    ui.audio.removeAttribute('src');
    ui.audio.load();
    ui.play.disabled = true;
    ui.seek.disabled = true;
    ui.seek.value = 0;
    ui.elapsed.textContent = '0:00';
    ui['playback-state'].textContent = 'Unavailable';
    lastTime = 0;
    drawWave();
    return;
  }
  url = URL.createObjectURL(wav(currentSamples, output.gain));
  ui.audio.src = url;
  ui.audio.load();
  ui.play.disabled = false;
  ui.seek.disabled = false;
  ui.seek.max = currentSamples.length / FS;
  ui.seek.value = 0;
  ui.elapsed.textContent = '0:00';
  ui.duration.textContent = time(currentSamples.length / FS);
  lastTime = 0;
  ui['playback-state'].textContent = 'Ready';
  drawWave();
}
const time = x => Math.floor(x / 60) + ':' + String(Math.floor(x % 60)).padStart(2, '0');
ui.play.addEventListener('click', async() => {
  if (ui.audio.paused) {
    try{
      await ui.audio.play();
    }catch (e) {
      showError('Audio playback failed: ' + e.message);
    }
  }else ui.audio.pause();
});
ui.audio.addEventListener('play', () => {
  ui.play.innerHTML = '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M7 5h4v14H7zM14 5h4v14h-4z"/></svg>';
  ui.play.setAttribute('aria-label', 'Pause Audio');
  ui['playback-state'].textContent = 'Playing';
  requestAnimationFrame(progress);
});
function stopped() {
  ui.play.innerHTML = '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M8 5v14l11-7z"/></svg>';
  ui.play.setAttribute('aria-label', 'Play Audio');
  ui['playback-state'].textContent = ui.audio.ended?'Finished': 'Ready';
}
ui.audio.addEventListener('pause', stopped);
ui.audio.addEventListener('ended', () => {
  stopped();
  updateTime();
});
ui.seek.addEventListener('input', () => {
  if (currentSamples) {
    ui.audio.currentTime = Number(ui.seek.value);
    updateTime();
  }
});
function updateTime() {
  lastTime = ui.audio.currentTime || 0;
  ui.seek.value = lastTime;
  ui.elapsed.textContent = time(lastTime);
  drawWave();
}
function progress() {
  if (!ui.audio.paused) {
    updateTime();
    requestAnimationFrame(progress);
  }
}
function canvas(el) {
  const rect = el.getBoundingClientRect(), ratio = window.devicePixelRatio || 1, w = rect.width, h = rect.height;
  if (!w || !h)return null;
  el.width = Math.round(w * ratio);
  el.height = Math.round(h * ratio);
  const ctx = el.getContext('2d');
  ctx.scale(ratio, ratio);
  return {ctx, w, h};
}
function drawWave() {
  const c = canvas(ui.wave);
  if (!c)return;
  const {ctx, w, h} = c;
  const left = 34, right = w - 12, top = 10, bottom = h - 22, span = right - left, mid = (top + bottom ) /2;
  ctx.strokeStyle = '#e2e8f0';
  ctx.fillStyle = '#758297';
  ctx.font = '10px system-ui';
  ctx.textAlign = 'right';
  for (let i = 0; i <= 4; i++) {
    const x = left + span * i / 4;
    ctx.beginPath();
    ctx.moveTo(x, top);
    ctx.lineTo(x, bottom);
    ctx.stroke();
    ctx.textAlign = i === 0?'left': i === 4?'right': 'center';
    ctx.fillText(+(i / 4 * (currentSamples?.length || output?.clean.length || 0) / FS).toFixed(2) + ' s', x, h - 5);
  }
  for (let i = 0; i <= 2; i++) {
    const y = top + (bottom - top ) *i / 2;
    ctx.beginPath();
    ctx.moveTo(left, y);
    ctx.lineTo(right, y);
    ctx.stroke();
    ctx.textAlign = 'right';
    ctx.fillText(['1.0', '0', '−1.0'][i], left - 5, y + 3);
  }
  if (!currentSamples)return;
  ctx.strokeStyle = signal === 'noisy'?'#d18b52': signal === 'clean'?'#4c91a6': '#3979d4';
  ctx.lineWidth = 1;
  ctx.beginPath();
  const count = Math.max(1, Math.floor(span)), n = currentSamples.length;
  for (let i = 0; i < count; i++) {
    let low = 0, high = 0;
    const start = Math.floor(i * n / count), end = Math.floor((i + 1 ) *n / count);
    for (let j = start; j < end; j++) {
      const v = currentSamples[j] * output.gain;
      low = Math.min(low, v);
      high = Math.max(high, v);
    }const x = left + i;
    ctx.moveTo(x, mid - high * (bottom - top) / 2);
    ctx.lineTo(x, mid - low * (bottom - top) / 2);
  }ctx.stroke();
  const playX = left + span * Math.min(1, lastTime / (n / FS));
  ctx.strokeStyle = '#182a45';
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(playX, top);
  ctx.lineTo(playX, bottom);
  ctx.stroke();
}
function prepareSpectrograms() {
  if (!output) {
    stfts = null;
    return;
  }
  if (stfts?.source === output && stfts.algorithm === algorithm)return;
  const result = output.results[algorithm];
  const signals = {clean: output.clean, noise: output.noise, noisy: output.noisy, filtered: result.filtered};
  const base = stfts?.source === output?stfts.items: {};
  const items = Object.fromEntries(Object.entries(signals).map(([name, samples]) => [name, samples?(name !== 'filtered' && base[name]?base[name]: spectrogram(samples)): null]));
  const peak = Math.max(...Object.values(items).filter(Boolean).map(s => s.peak));
  stfts = {source: output, algorithm, items, peak};
}
function drawNoisePlots() {
  const convergence = output?METHODS.filter(name => !output.results[name].error).map(name => ({name, values: output.results[name].residual})): [];
  legend($('noise-conv-legend'), convergence.map(s => s.name), drawNoisePlots);
  lineChart(ui.chart, visibleSeries($('noise-conv-legend'), convergence), {xMax: (output?.clean.length || 0) / FS, xLabel: 'Time (s)', yLabel: 'Error', selected: algorithm, envelope: true});
  const performance = output?METHODS.filter(name => !output.results[name].error).map(name => ({name, values: output.results[name].convergence})): [];
  legend($('noise-legend'), performance.map(s => s.name), drawNoisePlots);
  lineChart($('noise-performance'), visibleSeries($('noise-legend'), performance), {xMax: (output?.clean.length || 0) / FS, xLabel: 'Time (s)', yLabel: 'MSE (dB)', selected: algorithm});
  $('spec-method').textContent = algorithm;
  $('spec-min').textContent = stfts?(stfts.peak - 80).toFixed(1) + ' dB': 'Low Magnitude';
  $('spec-max').textContent = stfts?stfts.peak.toFixed(1) + ' dB': 'High Magnitude';
  for (const name of ['clean', 'noise', 'noisy', 'filtered'])heatmap($('spec-' + name), stfts?.items[name], stfts?.peak);
}
const state = {
  simulation: {worker: null, output: null, selected: null, status: 'Ready', running: false, started: 0},
  optimization: {worker: null, output: null, status: 'Ready', running: false, started: 0}
};
const prefix = name => name === 'simulation'?'sim': 'opt';
const elapsedText = start => ((performance.now() - start ) /1000).toFixed(2) + ' s';
const guides = {
  noise: ['Choose a speech sample and algorithm, then adjust the noise level and filter parameters. Listen to the four signals to hear how each filter removes noise from speech.', ['SNR and Noise Reduction: Higher is better.', 'Residual MSE: Lower is better.', 'Convergence: How the residual error changes over time.']],
  simulation: ['Choose iterations, experiments and each algorithm’s filter length and adaptation parameter, then select Run Simulation. The browser generates reference noise and compares all seven filters across repeated experiments.', ['Performance: Average squared error at each iteration.', 'Final MSE: Mean error over the last configured MSE tail iterations.', 'Convergence: Residual error in the last experiment.']],
  optimization: ['Choose an algorithm and enter candidate filter lengths and step sizes or forgetting factors. Run Optimization to evaluate the grid and identify the combination with the lowest average error.', ['Average MSE: Lower is better.', 'Optimal Parameters: The best tested combination.', 'Wiener: Only filter length is optimized.']]
};
function changeMode(name) {
  mode = name;
  ui.audio.pause();
  for (const button of document.querySelectorAll('[data-mode]')) {
    const active = button.dataset.mode === name;
    button.classList.toggle('active', active);
    button.setAttribute('aria-pressed', String(active));
  }
  for (const panel of ['simulation', 'optimization', 'noise'])$(panel + '-panel').hidden = panel !== name;
  $('guide-text').textContent = guides[name][0];
  $('guide-metrics').replaceChildren(...guides[name][1].map(text => {
    const p = document.createElement('p'), strong = document.createElement('strong'), at = text.indexOf(':');
    strong.textContent = text.slice(0, at + 1);
    p.append(strong, document.createTextNode(text.slice(at + 1)));
    return p;
  }));
  if (name === 'noise') {
    displayStatus(noiseStatus.text, noiseStatus.pending);
    if (!noiseInitialized)requestRun();
    else{
      drawWave();
      drawNoisePlots();
    }
  }
  else{
    displayStatus(state[name].status, state[name].running);
    drawAnalysis(name);
    if (!state[name].initialized) {
      state[name].initialized = true;
      runAnalysis(name);
    }
  }
  persist();
}
for (const button of document.querySelectorAll('[data-mode]'))button.addEventListener('click', () => changeMode(button.dataset.mode));
function updateAnalysisStatus(name, status, running = false) {
  const s = state[name], p = prefix(name);
  s.status = status;
  s.running = running;
  $(p + '-run').disabled = running;
  $(p + '-stop').disabled = !running;
  for (const el of $(name + '-panel').querySelectorAll('aside input, aside select'))el.disabled = running;
  if (mode === name)displayStatus(status, running);
}
function showAnalysisError(name, message) {
  const el = $(prefix(name) + '-error');
  el.hidden = !message;
  el.textContent = message || '';
}
function stopAnalysis(name, reset = false) {
  const s = state[name], p = prefix(name);
  if (s.worker) {
    s.worker.terminate();
    s.worker = null;
  }
  updateAnalysisStatus(name, reset?'Ready': 'Stopped');
  $(p + '-progress').hidden = true;
  if (reset) {
    s.output = null;
    showAnalysisError(name, '');
    renderAnalysis(name);
  }
}
function readAnalysisSettings(name) {
  const p = prefix(name), iterations = Number($(p + '-iterations').value), experiments = Number($(p + '-experiments').value);
  if (name === 'simulation')return {iterations, experiments, lengths: readSimLengths(), parameters: readSimParameters()};
  return {
    iterations,
    experiments,
    algorithm: $('opt-algorithm').value,
    lengths: parseList($('opt-lengths').value),
    steps: parseList($('opt-steps').value),
    factors: parseList($('opt-factors').value)
  };
}
function runAnalysis(name) {
  const s = state[name], p = prefix(name);
  if (s.running)return;
  const controls = [...$(name + '-panel').querySelectorAll('input:not([type=text])')];
  if (controls.some(el => {
    if (name === 'simulation' && PARAMETER_NAMES.includes(el.id.slice(4))) {
      // Spinner increments are a convenience rather than a restriction on
      // precise manually entered parameters; numerical validation follows.
      if (el.value !== '' && !el.validity.badInput) return false;
    }
    return !el.reportValidity();
  }))return;
  const settings = readAnalysisSettings(name);
  try {
    if (name === 'simulation') {
      validateDemoLengths(Object.values(settings.lengths), name);
      filterParameters(SIM_DEFAULTS, settings.parameters);
    } else validateDemoLengths(settings.lengths, name, settings.algorithm);
  } catch (error) {
    showAnalysisError(name, error.message);
    return;
  }
  persist();
  showAnalysisError(name, '');
  s.started = performance.now();
  s.output = null;
  renderAnalysis(name);
  let localWorker;
  try {
    localWorker = new Worker(new URL('./worker.js?v=20', import.meta.url), {type: 'module'});
  }
  catch (error) {
    showAnalysisError(name, error.message);
    updateAnalysisStatus(name, 'Experiment Unavailable');
    return;
  }
  s.worker = localWorker;
  updateAnalysisStatus(name, 'Running ' + (name === 'simulation'?'Simulation': 'Optimization') + '…', true);
  $(p + '-progress').hidden = false;
  $(p + '-progress-bar').value = 0;
  $(p + '-progress-label').textContent = '0%';
  localWorker.onmessage = ({data: {ready, progress, output, error}}) => {
    if (s.worker !== localWorker)return;
    if (ready) {
      localWorker.postMessage({id: 1, mode: name, settings});
      return;
    }
    if (progress) {
      const pct = Math.floor(100 * progress.completed / progress.total);
      $(p + '-progress-bar').value = pct;
      $(p + '-progress-label').textContent = pct + '% (' + progress.completed + '/' + progress.total + ')';
      return;
    }
    s.worker = null;
    localWorker.terminate();
    $(p + '-progress').hidden = true;
    if (error) {
      showAnalysisError(name, error);
      updateAnalysisStatus(name, 'Experiment Unavailable');
      return;
    }
    s.output = output;
    s.duration = elapsedText(s.started);
    updateAnalysisStatus(name, 'Experiment Ready');
    renderAnalysis(name);
  };
  localWorker.onerror = () => {
    if (s.worker !== localWorker)return;
    localWorker.terminate();
    s.worker = null;
    $(p + '-progress').hidden = true;
    updateAnalysisStatus(name, 'Experiment Unavailable');
    showAnalysisError(name, 'Could not start the analysis worker.');
  };
}
function ranking(results, selected, onSelect, order, metadata = null) {
  const max = Math.max(1e-20, ...METHODS.filter(m => !results[m].error && Number.isFinite(results[m].mse)).map(m => results[m].mse));
  return rankOrder(results, order.order, order.column, metadata).map(name => {
    const r = results[name], button = document.createElement('button');
    button.type = 'button';
    button.className = 'rank-row' + (selected === name?' selected': '');
    button.setAttribute('aria-pressed', String(selected === name));
    button.setAttribute('aria-label', name + ' residual MSE ' + (r.error?'unstable': fmt(r.mse)));
    const label = document.createElement('span');
    label.className = 'rank-name';
    label.textContent = name;
    const track = document.createElement('span');
    track.className = 'rank-track';
    const bar = document.createElement('span');
    bar.className = 'rank-bar';
    bar.style.display = 'block';
    bar.style.width = (r.error?0: Math.max(1, 100 * r.mse / max) ) +'%';
    track.append(bar);
    const value = document.createElement('span');
    value.className = 'rank-mse';
    value.textContent = r.error?'Unstable': fmt(r.mse);
    if (metadata) {
      const field = (text, title) => {
        const span = document.createElement('span');
        span.className = 'rank-parameter';
        span.textContent = text ?? '—';
        span.title = title;
        return span;
      };
      const length = metadata.lengths[name];
      const step = USES_STEP(name) ? metadata.parameters[name] : null;
      const factor = USES_FACTOR(name) ? metadata.parameters[name] : null;
      button.setAttribute('aria-label', name + ', filter length ' + length +
        (step === null ? '' : ', step size ' + step) + (factor === null ? '' : ', forgetting factor ' + factor) +
        ', MSE ' + (r.error ? 'unstable' : fmt(r.mse)));
      button.append(label, field(length, 'Filter Length'), field(step, 'Step Size'), field(factor, 'Forgetting Factor'), value);
    } else button.append(label, track, value);
    button.onclick = () => {
      const focused = document.activeElement === button;
      onSelect(name);
      if (focused)document.querySelector('.layout:not([hidden]) .rank-row.selected')?.focus();
    };
    return button;
  });
}
function renderAnalysis(name) {
  const s = state[name], o = s.output;
  if (name === 'simulation') {
    const best = o?[...METHODS].filter(n => !o.results[n].error).sort((a, b) => o.results[a].mse - o.results[b].mse)[0]: null;
    s.selected = o?'Wiener': null;
    $('sim-best').textContent = best || '—';
    $('sim-mse').textContent = best?fmt(o.results[best].mse): '—';
    $('sim-count').textContent = o?o.experiments: '—';
    $('sim-duration').textContent = o?'Duration: ' + s.duration: 'Not Run';
    if (o)renderSimulationRanking();
    else $('sim-ranking').innerHTML = '<p class="hint">Run a simulation to compare the seven algorithms.</p>';
  }else{
    $('opt-best-length').textContent = o?o.best.length: '—';
    const bestValue = o ? optimizationValue(o.best) : null;
    $('opt-best-parameter-label').textContent = optimizationLabel(o?.algorithm || $('opt-algorithm').value);
    $('opt-best-step').textContent = bestValue !== null ? String(bestValue) : o ? 'N/A' : '—';
    $('opt-mse').textContent = o?fmt(o.best.mse): '—';
    $('opt-duration').textContent = o?'Duration: ' + s.duration: 'Not Run';
    $('opt-method').textContent = o?o.algorithm: $('opt-algorithm').value;
    if (o)renderOptimizationTable(o);
    else $('opt-table').innerHTML = '<p class="hint">Run optimization to find the best combination.</p>';
  }
  drawAnalysis(name);
  updateExports(name);
}
function renderSimulationRanking() {
  const s = state.simulation;
  const heading = document.createElement('div');
  heading.className = 'rank-header';
  for (const [key, label] of [['method', 'Method'], ['length', 'Filter Length'], ['step', 'Step Size'], ['factor', 'Forgetting Factor'], ['mse', 'MSE']]) {
    heading.append(sortHeader('simulation', key, label));
  }
  $('sim-ranking').replaceChildren(heading, ...ranking(s.output.results, s.selected, name => {
    s.selected = name;
    renderSimulationRanking();
    drawAnalysis('simulation');
  }, resultSort.simulation, s.output));
}
const optimizationValue = candidate => candidate.step ?? candidate.factor ?? null;
const optimizationGrid = output => output.steps.length ? output.steps : output.factors;
const optimizationLabel = algorithm => USES_FACTOR(algorithm) ? 'Optimal Forgetting Factor' : USES_STEP(algorithm) ? 'Optimal Step Size' : 'Adaptive Parameter';
function renderOptimizationTable(o) {
  const table = document.createElement('table');
  table.className = 'result-table';
  const head = document.createElement('thead'), row = document.createElement('tr');
  const grid = optimizationGrid(o), cols = grid.length ? grid : [null];
  const keyFor = value => value === null ? 'mse' : 'candidate:' + value;
  const keys = ['length', ...cols.map(keyFor)];
  if (!keys.includes(resultSort.optimization.column)) resetResultOrder('optimization');
  for (const [key, label] of [['length', 'Filter Length'], ...cols.map(v => [keyFor(v), v === null ? 'MSE' : String(v)])]) {
    const th = document.createElement('th');
    th.scope = 'col';
    if (resultSort.optimization.column === key && resultSort.optimization.order !== 'default')
      th.setAttribute('aria-sort', resultSort.optimization.order === 'asc' ? 'ascending' : 'descending');
    th.append(sortHeader('optimization', key, label));
    row.append(th);
  }
  head.append(row);
  table.append(head);
  const body = document.createElement('tbody');
  const sort = resultSort.optimization;
  const lengths = sortResultRows(o.lengths, sort.order, L => {
    if (sort.column === 'length') return L;
    const value = sort.column === 'mse' ? null : Number(sort.column.slice('candidate:'.length));
    const candidate = o.candidates.find(c => c.length === L && optimizationValue(c) === value);
    return candidate && !candidate.error ? candidate.mse : null;
  });
  for (const L of lengths) {
    const tr = document.createElement('tr'), label = document.createElement('td');
    label.textContent = L;
    tr.append(label);
    for (const mu of cols) {
      const cand = o.candidates.find(c => c.length === L && optimizationValue(c) === mu), td = document.createElement('td');
      td.textContent = cand.error?'Unstable': fmt(cand.mse);
      if (cand.length === o.best.length && optimizationValue(cand) === optimizationValue(o.best))td.className = 'best-cell';
      tr.append(td);
    }
    body.append(tr);
  }
  table.append(body);
  $('opt-table').replaceChildren(table);
}
function drawAnalysis(name) {
  const s = state[name], o = s.output;
  if (name === 'simulation') {
    const valid = o?METHODS.filter(n => !o.results[n].error): [];
    legend($('sim-legend'), valid, () => drawAnalysis('simulation'));
    legend($('sim-conv-legend'), valid, () => drawAnalysis('simulation'));
    lineChart($('sim-performance'), visibleSeries($('sim-legend'), valid.map(name => ({name, values: o.results[name].performance}))), {xMax: o?.iterations || SIMULATION.iterations, xLabel: 'Iterations', yLabel: 'MSE (dB)', selected: s.selected});
    lineChart($('sim-convergence'), visibleSeries($('sim-conv-legend'), valid.map(name => ({name, values: o.results[name].residual}))), {
      xMax: o?.iterations || SIMULATION.iterations,
      xLabel: 'Iterations',
      yLabel: 'Error',
      selected: s.selected,
      envelope: true
    });
  }else{
    if (!o) {
      legend($('opt-legend'), []);
      lineChart($('opt-chart'), []);
      return;
    }
    const grid = optimizationGrid(o), uses = grid.length > 0, axis = uses ? [...grid].sort((a, b) => a - b) : [...o.lengths].sort((a, b) => a - b);
    const min = axis[0], max = axis.at(-1), positions = axis.map(v => max === min?.5: (v - min ) /(max - min));
    const series = uses?o.lengths.map((L, i) => ({
      name: 'L = ' + L,
      color: COLORS[i % COLORS.length],
      values: axis.map(mu => {
        const c = o.candidates.find(x => x.length === L && optimizationValue(x) === mu);
        return c.error?NaN: 10 * Math.log10(Math.max(c.mse, 1e-20));
      }),
      positions,
      points: true,
      bestIndex: L === o.best.length?axis.indexOf(optimizationValue(o.best)): -1
    })): [{
      name: 'MSE',
      values: axis.map(L => {
        const c = o.candidates.find(x => x.length === L);
        return c.error?NaN: 10 * Math.log10(Math.max(c.mse, 1e-20));
      }),
      positions,
      points: true,
      bestIndex: axis.indexOf(o.best.length)
    }];
    legend($('opt-legend'), series.map(s => s.name), () => drawAnalysis('optimization'));
    lineChart($('opt-chart'), visibleSeries($('opt-legend'), series), {
      xLabel: uses ? (USES_FACTOR(o.algorithm) ? 'Forgetting Factor' : 'Step Size') : 'Filter Length',
      yLabel: 'MSE (dB)',
      xTicks: axis.map((v, i) => ({p: positions[i], label: String(v)}))
    });
  }
}
function rememberOpt() {
  if ($('opt-algorithm').value !== optSelected) return;
  optGrids[optSelected] = Object.fromEntries(['lengths','steps','factors'].map(key => [key,$('opt-'+key).value]));
}
function loadOpt(name) {
  optSelected = name;
  for (const [key,value] of Object.entries(optGrids[name])) $('opt-'+key).value = value;
}
function refreshOpt() {
  if ($('opt-algorithm').value !== optSelected) loadOpt($('opt-algorithm').value);
  const name = $('opt-algorithm').value, uses = USES_STEP(name), usesFactor = USES_FACTOR(name);
  $('opt-step-control').hidden = !uses;
  $('opt-factor-control').hidden = !usesFactor;
  $('opt-lengths').title = 'Filter lengths from ' + demoMinLength('optimization', $('opt-algorithm').value) + ' to ' + MAX_DEMO_LENGTH + ' taps';
  const lengths = parseList($('opt-lengths').value), steps = parseList($('opt-steps').value), factors = parseList($('opt-factors').value);
  $('opt-combinations').textContent = lengths.length * (uses ? steps.length : usesFactor ? factors.length : 1) + ' Parameter Combinations';
  if (!state.optimization.output) {
    $('opt-method').textContent = name;
    $('opt-best-parameter-label').textContent = optimizationLabel(name);
  }
}
for (const name of ['simulation', 'optimization']) {
  const p = prefix(name);
  for (const el of $(name + '-panel').querySelectorAll('aside input, aside select'))el.addEventListener('input', () => {
    if (state[name].output && !state[name].running)updateAnalysisStatus(name, 'Parameters Changed · Run Again');
    persist();
  });
  $(p + '-run').addEventListener('click', () => runAnalysis(name));
  $(p + '-stop').addEventListener('click', () => stopAnalysis(name));
  $(p + '-reset').addEventListener('click', () => {
    $(p + '-iterations').value = defaults[name].iterations;
    $(p + '-experiments').value = defaults[name].experiments;
    if (name === 'simulation') {
      for (const method of METHODS) $('sim-length-' + method).value = defaults.simulation.lengths[method];
      for (const name of PARAMETER_NAMES)$('sim-' + name).value = SIM_DEFAULTS[name];
    }
    else{
      optGrids = defaultSettings().optimization.grids;
      $('opt-algorithm').value = defaults.optimization.algorithm;
      loadOpt(defaults.optimization.algorithm);
      refreshOpt();
    }stopAnalysis(name, true);
    if (name === 'simulation') {
      resetResultOrder('simulation');
      resetLegend($('sim-legend'));
      resetLegend($('sim-conv-legend'));
    }else {
      resetResultOrder('optimization');
      resetLegend($('opt-legend'));
    }
    persist();
    runAnalysis(name);
  });
}
for (const id of ['opt-algorithm', 'opt-lengths', 'opt-steps', 'opt-factors'])$(id).addEventListener('input', () => { refreshOpt(); persist(); });
const observer = new ResizeObserver(() => {
  if (mode === 'noise') {
    drawWave();
    drawNoisePlots();
  }else drawAnalysis(mode);
});
for (const el of document.querySelectorAll('.workspace'))observer.observe(el);
function resetResultOrder(name) {
  resultSort[name] = {column: name === 'optimization' ? 'length' : 'mse', order: 'default'};
}
function renderSortedResults(name) {
  if (name === 'noise') renderNoiseRanking();
  else if (name === 'simulation' && state.simulation.output) renderSimulationRanking();
  else if (name === 'optimization' && state.optimization.output) renderOptimizationTable(state.optimization.output);
}
function sortHeader(name, column, label) {
  const button = document.createElement('button');
  const current = resultSort[name];
  const active = current.column === column ? current.order : 'default';
  const next = active === 'asc' ? 'desc' : 'asc';
  button.type = 'button';
  button.className = 'sort-column';
  button.dataset.column = column;
  button.dataset.order = active;
  button.textContent = label;
  button.title = 'Sort ' + label + (next === 'asc' ? ' ascending' : ' descending');
  button.setAttribute('aria-label', button.title);
  button.onclick = () => {
    const focused = document.activeElement === button;
    resultSort[name] = {column, order: next};
    renderSortedResults(name);
    if (focused) $(name + '-panel').querySelector('.sort-column[data-column="' + column + '"]')?.focus();
    persist();
  };
  return button;
}
for (const [name, id] of [['noise', 'noise-sort-reset'], ['simulation', 'sim-sort-reset'], ['optimization', 'opt-sort-reset']]) {
  $(id).addEventListener('click', () => {
    resetResultOrder(name);
    renderSortedResults(name);
    persist();
  });
}

function updateExports(name) {
  const result = name === 'noise'?output: state[name].output;
  const p = name === 'noise'?'noise': prefix(name);
  $(p + '-csv').disabled = !result;
  for (const button of $(name + '-panel').querySelectorAll('[data-plot]'))button.disabled = !result;
  if (name === 'noise') {
    $('noise-wav').disabled = !result?.results[algorithm]?.filtered;
    document.querySelector('[data-plot=wave]').disabled = !currentSamples;
  }
}
for (const name of ['simulation', 'optimization', 'noise']) {
  const p = name === 'noise'?'noise': prefix(name);
  $(p + '-csv').addEventListener('click', () => {
    const result = name === 'noise'?output: state[name].output;
    if (result)download(new Blob([csv(resultRows(name, result, completedNoiseSettings))], {type: 'text/csv;charset=utf-8'}), 'anc-' + name + '.csv');
  });
}
$('noise-wav').addEventListener('click', () => {
  const result = output?.results[algorithm];
  if (result?.filtered)download(wav(result.filtered, output.gain), 'anc-' + ui.sample.value + '-' + algorithm.toLowerCase() + '.wav');
});
for (const button of document.querySelectorAll('[data-plot]')) {
  button.addEventListener('click', async() => {
    try{
      download(await plotImage(button.closest('.card')), 'anc-' + button.dataset.plot + '.png');
    }
    catch (error) {
      if (mode === 'noise')showError(error.message);
      else showAnalysisError(mode, error.message);
    }
  });
}

for (const label of document.querySelectorAll('.sim-tail-label'))
  label.textContent = 'Final ' + SIMULATION.mse_tail_samples + ' Iterations';
$('sample-rate').textContent = FS.toLocaleString('en-US') + ' Hz';
for (const p of ['sim','opt']) {
  $(''+p+'-iterations').min = GENERAL.min_iterations;
  $(''+p+'-iterations').max = GENERAL.max_iterations;
  $(''+p+'-experiments').min = 1;
  $(''+p+'-experiments').max = GENERAL.max_experiments;
}
for (const name of METHODS) {
  const field = $('sim-length-'+name);
  field.min = GENERAL.filtered_analysis_min_length; field.max = GENERAL.max_filter_length;
}
for (const name of PARAMETER_NAMES) {
  const field = $('sim-'+name), step = name.endsWith('RLS') ? GENERAL.forgetting_factor_increment : GENERAL.step_size_increment;
  field.min = step; field.step = step;
  if (name.endsWith('RLS')) field.max = 1-step;
  else if (name.endsWith('NLMS')) field.max = 2-step;
}
for (const [field,min,max,step,suffix] of [
  [ui.length, GENERAL.min_filter_length, GENERAL.max_filter_length, NOISE.filter_length_increment,' taps'],
  [ui.noise, NOISE.min_noise_intensity, NOISE.max_noise_intensity, NOISE.noise_intensity_increment,'%']
]) {
  field.min=min; field.max=max; field.step=step;
  const labels=field.parentElement.querySelectorAll('.scale span');
  if (labels.length===2) { labels[0].textContent=min+suffix; labels[1].textContent=max+suffix; }
}
// Restore input values only. Results are recomputed by the same algorithms.
ui.sample.value = saved.noise.sample;
ui.algorithm.value = algorithm;
ui.noise.value = saved.noise.noise;
ui.length.value = settings.lengths[algorithm];
ui['noise-value'].textContent = ui.noise.value + '%';
ui['length-value'].textContent = ui.length.value;
for (const name of ['iterations', 'experiments'])$('sim-' + name).value = saved.simulation[name];
for (const name of METHODS) $('sim-length-' + name).value = saved.simulation.lengths[name];
for (const name of PARAMETER_NAMES)$('sim-' + name).value = saved.simulation.parameters[name];
for (const name of ['algorithm', 'iterations', 'experiments'])$('opt-' + name).value = saved.optimization[name];
loadOpt(optSelected);
refreshOpt();
controls();
selectSignal();
changeMode(saved.mode);
