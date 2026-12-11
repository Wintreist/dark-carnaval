const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');

const main = read('DarkCarnaval/main.lua');
const mv = main.match(/DC_VERSION\s*=\s*"([^"]+)"/);
if (!mv) throw new Error('DC_VERSION not found in DarkCarnaval/main.lua');
const version = mv[1];

let baseUrl = process.argv[2];
if (!baseUrl) {
	const upd = read('DarkCarnaval/update.lua');
	const mu = upd.match(/MANIFEST_URL\s*=\s*"([^"]+)"/);
	if (!mu) throw new Error('MANIFEST_URL not found in DarkCarnaval/update.lua');
	baseUrl = mu[1].replace(/\/manifest\.json$/, '/');
}
if (!baseUrl.endsWith('/')) baseUrl += '/';

let repo = '';
let ref = '';
const rm = baseUrl.match(/^https:\/\/raw\.githubusercontent\.com\/([^/]+)\/([^/]+)\/([^/]+)\//);
if (rm) {
	repo = `${rm[1]}/${rm[2]}`;
	ref = rm[3];
}

const manifest = {
	version,
	base: baseUrl,
	...(repo ? { repo } : {}),
	...(ref ? { ref } : {}),
	directories: [
		{ source: 'DarkCarnaval', target: 'scripts/DarkCarnaval' },
	],
	files: [
		{ target: 'scripts/dark_carnival.lua', source: 'dark_carnival.lua' },
		{ target: 'scripts/script_updater.lua', source: 'script_updater.lua' },
	],
};

fs.writeFileSync(path.join(root, 'manifest.json'), JSON.stringify(manifest, null, 2) + '\n', 'utf8');
console.log(`manifest.json: version ${version}, base ${baseUrl}`);
if (repo) console.log(`tree API: https://api.github.com/repos/${repo}/git/trees/${ref}?recursive=1`);
