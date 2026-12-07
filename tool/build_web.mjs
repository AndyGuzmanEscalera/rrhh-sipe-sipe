import { execFileSync, spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { copyFileSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

const root = fileURLToPath(new URL('../', import.meta.url));
const versionLine = readFileSync(resolve(root, 'pubspec.yaml'), 'utf8')
  .match(/^version:\s*(\S+)\s*$/m)?.[1];
const version = versionLine?.split('+')[0];
if (!version || !/^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$/.test(version)) {
  throw new Error('Define una versión semántica válida en pubspec.yaml.');
}
const commit = execFileSync('git', ['rev-parse', 'HEAD'], {
  cwd: root, encoding: 'utf8',
}).trim();
const date = new Date().toISOString();
const buildId = randomUUID();
const args = process.argv.slice(2);
const api = args[0] ?? 'https://api-rrhh.sipesipe.gob.bo';
const apiUrl = new URL(api);
if (args.length > 1 || apiUrl.protocol !== 'https:' || apiUrl.username ||
    apiUrl.password || apiUrl.search || apiUrl.hash || /[^a-zA-Z0-9.:/_-]/.test(api)) {
  throw new Error('Usa node tool/build_web.mjs [URL HTTPS de la API].');
}
const flutterArgs = [
  'build', 'web', '--release', '--base-href=/', '--pwa-strategy=none',
  `--dart-define=API_BASE_URL=${api}`,
  `--dart-define=RRHH_VERSION=${version}`,
  `--dart-define=RRHH_COMMIT=${commit.slice(0, 8)}`,
  `--dart-define=RRHH_BUILD_DATE=${date}`,
  `--dart-define=RRHH_BUILD_ID=${buildId}`,
];
const options = { cwd: root, stdio: 'inherit' };
// Flutter is a batch file on Windows. The arguments above use only fixed or
// validated URL, version, timestamp and hexadecimal tokens.
const build = process.platform === 'win32'
  ? spawnSync(`flutter ${flutterArgs.join(' ')}`, { ...options, shell: true })
  : spawnSync('flutter', flutterArgs, options);
if (build.error) throw build.error;
if (build.status !== 0) process.exit(build.status ?? 1);

const output = resolve(root, 'build/web');
for (const name of ['index.html', 'flutter_bootstrap.js']) {
  const file = resolve(output, name);
  const contents = readFileSync(file, 'utf8');
  if (!contents.includes('__RRHH_BUILD_ID__')) throw new Error(`Falta identificar ${name}.`);
  writeFileSync(file, contents.replaceAll('__RRHH_BUILD_ID__', buildId));
}
copyFileSync(resolve(root, 'tool/retire_flutter_worker.js'), resolve(output, 'flutter_service_worker.js'));
writeFileSync(resolve(output, 'version.json'),
  JSON.stringify({ version, commit, date, buildId }, null, 2) + '\n');
console.log(`RRHH ${version} · ${commit.slice(0, 8)} · ${date} (${buildId})`);
