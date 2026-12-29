import { FS, METHODS } from './filters.js?v=18';

export function csv(rows) {
  const escape = value => '"' + String(value ?? '').replaceAll('"', '""') + '"';
  return rows.map(row => row.map(escape).join(',')).join('\r\n') + '\r\n';
}

export function resultRows(mode, output, settings = {}) {
  const adaptation = (name, values) => [
    name.endsWith('LMS') ? values?.[name] : null,
    name.endsWith('RLS') ? values?.[name] : null
  ];
  if (mode === 'optimization') {
    return [
    ['Algorithm', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Best', 'Iterations', 'Experiments', 'Error'],
    ...output.candidates.map(c => [
    output.algorithm, c.length, c.step, c.factor, c.mse,
    c.length === output.best.length && c.step === output.best.step && c.factor === output.best.factor,
    output.iterations, output.experiments, c.error
    ])
    ];
  }
  if (mode === 'simulation') {
    return [
    ['Method', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Iterations', 'Experiments', 'Error'],
    ...METHODS.map(m => [m, output.lengths?.[m] ?? output.length, ...adaptation(m, output.parameters),
    output.results[m].error ? null : output.results[m].mse, output.iterations, output.experiments, output.results[m].error])
    ];
  }
  return [
  ['Method', 'Filter Length', 'Step Size', 'Forgetting Factor', 'MSE', 'Sample', 'Noise Intensity (%)',
  'Input SNR (dB)', 'Output SNR (dB)', 'Noise Reduction (dB)', 'Error'],
  ...METHODS.map(m => {
    const r = output.results[m];
    return [m, output.lengths?.[m] ?? settings.lengths?.[m] ?? settings.length, ...adaptation(m, output.parameters ?? settings.parameters), r.mse, settings.sample, settings.noise * 100,
    output.inputSNR, r.snr, r.reduction, r.error];
  })
  ];
}

export function wav(samples, gain = 1, sampleRate = FS) {
  const buffer = new ArrayBuffer(44 + 2 * samples.length);
  const view = new DataView(buffer);
  const write = (at, s) => {
    for (let i = 0; i < s.length; i++) view.setUint8(at + i, s.charCodeAt(i));
  };
  write(0, 'RIFF');
  view.setUint32(4, 36 + 2 * samples.length, true);
  write(8, 'WAVE');
  write(12, 'fmt ');
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true);
  view.setUint16(22, 1, true);
  view.setUint32(24, sampleRate, true);
  view.setUint32(28, sampleRate * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  write(36, 'data');
  view.setUint32(40, 2 * samples.length, true);
  for (let i = 0; i < samples.length; i++) {
    view.setInt16(44 + 2 * i, Math.round(Math.max(-1, Math.min(1, samples[i] * gain)) * 32767), true);
  }
  return new Blob([buffer], {type: 'audio/wav'});
}

export function download(blob, name) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30000);
}

// Export a card's rendered plots on white, including the title, legend and subplot labels.
export function plotImage(card) {
  const plots = [...card.querySelectorAll('canvas')];
  const width = Math.max(800, ...plots.map(p => p.width));
  const pad = 32, header = 100;
  const heights = plots.map(p => Math.max(100, Math.round(p.height * Math.min(1, (width - 2 * pad ) / p.width))));
  const legendRow = card.querySelector('.chart-legend');
  const legend = legendRow ? [...legendRow.querySelectorAll('button, span')].filter(el => el.getAttribute('aria-pressed') !== 'false').map(el => ({
    name: el.textContent.trim(), color: el.querySelector('i')?.style.backgroundColor
  })) : [];
  const legendHeight = legend.length ? 32 * Math.ceil(legend.length / 5) : 0;
  const footer = card.querySelector('.heat-legend');
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = header + legendHeight + heights.reduce((a, b) => a + b + 48, 0) + (footer ? 54 : 0);
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#fff';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = '#17243a';
  ctx.font = 'bold 25px system-ui';
  ctx.fillText(card.querySelector('h2').textContent, pad, 40);
  ctx.font = '17px system-ui';
  const subtitle = card.querySelector('[data-signal].active')?.textContent || card.querySelector('.card-head p')?.textContent || '';
  const method = card.querySelector('.card-head .pill')?.textContent;
  ctx.fillText(subtitle + (method && card.classList.contains('plot-card')?' · ' + method: ''), pad, 72);
  for (const [i, item] of legend.entries()) {
    const x = pad + (i % 5 ) * (width - 2 * pad) / 5, y = header + Math.floor(i / 5) * 32;
    ctx.fillStyle = item.color || '#536579';
    ctx.fillRect(x, y - 10, 16, 5);
    ctx.fillStyle = '#17243a';
    ctx.font = '16px system-ui';
    ctx.fillText(item.name, x + 22, y);
  }
  let y = header + legendHeight + 10;
  for (const [i, plot] of plots.entries()) {
    const label = plot.closest('.heat-frame')?.parentElement.querySelector('h3')?.textContent;
    if (label) {
      ctx.font = 'bold 18px system-ui';
      ctx.fillText(label, pad, y + 18);
      y += 28;
    }
    const h = heights[i], w = Math.min(width - 2 * pad, plot.width);
    ctx.drawImage(plot, pad, y, w, h);
    y += h + (label ? 20 : 48);
  }
  if (footer) {
    const gradient = ctx.createLinearGradient(pad, y, width - pad, y);
    ['#131942', '#2a3984', '#2172a9', '#1ea49a', '#6fc26f', '#f0da57'].forEach((color, i) => gradient.addColorStop(i / 5, color));
    ctx.fillStyle = gradient;
    ctx.fillRect(pad, y, width - 2 * pad, 12);
    ctx.fillStyle = '#17243a';
    ctx.font = '16px system-ui';
    ctx.fillText(footer.querySelector('span').textContent, pad, y + 34);
    ctx.textAlign = 'right';
    ctx.fillText(footer.querySelector('span:last-child').textContent, width - pad, y + 34);
  }
  return new Promise((resolve, reject) => canvas.toBlob(blob => blob ? resolve(blob) : reject(Error('Could not export plot.')), 'image/png'));
}
