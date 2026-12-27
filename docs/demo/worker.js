import { experiment, readMat } from './filters.js';
const data = {};
async function load(name) {
  if (!data[name]) {
    const response = await fetch('../../data/' + name + '.mat');
    if (!response.ok) throw Error('Could not load ' + name + '.mat (' + response.status + ').');
    data[name] = await readMat(await response.arrayBuffer());
  }
  return data[name];
}
self.onmessage = async ({data: {id, sample, settings}}) => {
  try {
    const [speech, noise, path] = await Promise.all([load(sample), load('noise'), load('bpir')]);
    self.postMessage({id, output: experiment(speech, noise, path, settings)});
  } catch (e) { self.postMessage({id, error:e.message}); }
};
