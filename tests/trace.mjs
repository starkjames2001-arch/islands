// Prints the state of a war of the browser version, to compare with tests/trace.gd.
// node tests/trace.mjs <folder with sim.js> <level> <seed> <every n steps> <last step> [first step] [duel]
// The Godot version keeps some places with 32 bits, so this script rounds the same values here.
import { pathToFileURL } from 'node:url';
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
const [, , dir, level, seed, every, last, first = '0', scene = ''] = process.argv;
Math.hypot = (a, b, c = 0) => Math.sqrt(a * a + b * b + c * c);
const work = mkdtempSync(tmpdir() + '/trace-');
cpSync(dir, work, { recursive: true });
writeFileSync(work + '/package.json', '{"type":"module"}');
const patch = (file, from, to) => { const text = readFileSync(`${work}/${file}`, 'utf8'); if (!text.includes(from)) throw new Error('not found: ' + from); writeFileSync(`${work}/${file}`, text.replace(from, to)); };
patch('sim.js', 'is.dockAt = { x: is.x + Math.cos(d.dock) * s, z: is.z + Math.sin(d.dock) * s };', 'is.dockAt = { x: Math.fround(is.x + Math.cos(d.dock) * s), z: Math.fround(is.z + Math.sin(d.dock) * s) };');
patch('sim.js', 'this.rallyFor = is.id;', 'this.rally = { x: Math.fround(this.rally.x), z: Math.fround(this.rally.z) }; this.rallyFor = is.id;');
const { Sim } = await import(pathToFileURL(work + '/sim.js'));
rmSync(work, { recursive: true });
const f = Math.fround, small = p => { if (p) { p.x = f(p.x); p.z = f(p.z); } return p; };
const add = Sim.prototype.addUnit;
Sim.prototype.addUnit = function (...args) {
  const u = add.apply(this, args);
  for (const key of ['home', 'path']) {
    let value = key === 'home' ? small(u.home) : u.path;
    Object.defineProperty(u, key, { get: () => value, set: v => { value = key === 'home' ? small(v) : v.map(small); }, enumerable: true });
  }
  return u;
};
const s = new Sim({ level, seed: +seed, autoplay: true });
for (const u of s.units) if (u.deck) u.a = u.ta = s.sides[u.side].carrier.a; // new drones already stand in line
if (scene === 'duel') { // the carriers start near each other, without the shield
  s.island('kettle').owner = 0; const [a, b] = s.sides.map(q => q.carrier); a.x = 1400; a.z = 1250; b.x = 1800; b.z = 1180; a.missiles = b.missiles = 4;
}
const n = v => (Math.abs(v) < 5e-7 ? 0 : v).toFixed(6);
for (let i = 1; i <= +last && !s.over; i++) {
  s.step(); s.events.length = 0;
  if (i % +every || i < +first) continue;
  const c = s.sides.map(q => `${n(q.parts)} ${n(q.fuel)} ${q.lost} ${q.built} bay ${q.carrier.bay.length}`).join(' | ');
  console.log(`# ${i} dice ${s.seed} units ${s.units.length} buildings ${s.buildings.length} shots ${s.shots.length} | ${c} | ${s.islands.map(q => q.owner).join()}`);
  for (const u of [...s.units, ...s.buildings, ...s.missiles, ...s.torps]) console.log(`${i} ${u.id} ${u.type || 'torpedo'} ${u.side} ${n(u.x)} ${n(u.z)} ${n(u.a)} hp ${n(u.hp || 0)} ${u.order?.t || ''} cd ${n(u.cd || 0)} aim ${u.aim || 0} ${u.kit || ''}`);
}
console.log('over', JSON.stringify(s.over));
