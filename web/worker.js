import { PATHS } from './config.js?v=21';
import { experiment, readMat } from './filters.js?v=21';
import { simulation, optimization } from './analysis.js?v=21';
const data = {};
async function load(name) {
  if (!data[name]) {
    const response = await fetch(new URL('../' + PATHS.data.path + PATHS.data[{speech:'speech',noise:'noise',bpir:'primary_path',rec:'example_recording'}[name]], import.meta.url));
    if (!response.ok) throw Error('Could not load ' + name + '.mat (' + response.status + ').');
    data[name] = await readMat(await response.arrayBuffer());
  }
  return data[name];
}
self.onmessage = async ({data: {id, sample, settings, mode = 'noise'}}) => {
  try {
    const path = await load('bpir');
    if (mode === 'noise') {
      const [speech, noise] = await Promise.all([load(sample), load('noise')]);
      self.postMessage({id, output: experiment(speech, noise, path, settings)});
    }else{
      const progress = (completed, total) => self.postMessage({id, progress: {completed, total}});
      const output = mode === 'simulation'?simulation(path, settings, progress): optimization(path, settings, progress);
      self.postMessage({id, output});
    }
  } catch (e) {
    self.postMessage({id, error: e.message});
  }
};

// Configuration imports await fetch; accept requests only once initialization finishes.
self.postMessage({ready: true});
