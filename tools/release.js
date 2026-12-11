const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const file = path.join(root, 'DarkCarnaval/main.lua');
let text = fs.readFileSync(file, 'utf8');

const m = text.match(/local DC_VERSION\s*=\s*"(\d+)\.(\d+)\.(\d+)"/);
if (!m) {
	console.error('DC_VERSION not found in DarkCarnaval/main.lua');
	process.exit(1);
}
const current = { major: Number(m[1]), minor: Number(m[2]), patch: Number(m[3]) };

let version = process.argv[2];
const allowMinor = process.argv.includes('--allow-minor') || process.argv.includes('--force');

if (!version) {
	version = `${current.major}.${current.minor}.${current.patch + 1}`;
} else {
	const vm = version.match(/^(\d+)\.(\d+)\.(\d+)$/);
	if (!vm) {
		console.error('Version must be X.Y.Z');
		process.exit(1);
	}
	const major = Number(vm[1]);
	const minor = Number(vm[2]);
	if ((major !== current.major || minor !== current.minor) && !allowMinor) {
		console.error(
			`Refusing minor/major bump ${current.major}.${current.minor}.${current.patch} -> ${version}.`
		);
		console.error('Pass --allow-minor only with explicit approval.');
		process.exit(1);
	}
}

text = text.replace(/(local DC_VERSION\s*=\s*")[^"]+(")/, `$1${version}$2`);
fs.writeFileSync(file, text, 'utf8');
console.log(`DC_VERSION ${current.major}.${current.minor}.${current.patch} -> ${version}`);
