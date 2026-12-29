// Both runtimes read the same repository configuration.
export function parseConfig(text) {
  const result = {};
  let section = result;
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('%')) continue;
    const heading = /^\[([a-z_]+)\]$/.exec(line);
    if (heading) {
      if (Object.hasOwn(result, heading[1])) throw Error('Duplicate configuration section: ' + heading[1]);
      section = result[heading[1]] = {};
      continue;
    }
    const match = /^(\w+)\s*:\s*(.+)$/.exec(line);
    if (!match || Object.hasOwn(section, match[1])) throw Error('Invalid configuration line: ' + line);
    const value = match[2].trim();
    if (/^'[^']*'$/.test(value)) section[match[1]] = value.slice(1, -1);
    else {
      const values = value.split(',').map(s => s.trim());
      if (values.some(s => !s || !Number.isFinite(Number(s)))) throw Error('Invalid configuration value: ' + line);
      section[match[1]] = values.length === 1 ? Number(values[0]) : values.map(Number);
    }
  }
  return result;
}
async function readConfig(name) {
  const url = new URL('../config/' + name, import.meta.url);
  if (url.protocol === 'file:' && typeof process !== 'undefined') {
    const {readFile} = await import('node:fs/promises');
    return parseConfig(await readFile(url, 'utf8'));
  }
  const response = await fetch(url, {cache: 'no-cache'});
  if (!response.ok) throw Error('Could not load configuration: ' + name);
  return parseConfig(await response.text());
}
export const [CONFIG, PATHS] = await Promise.all([readConfig('parameters.txt'), readConfig('config.txt')]);
