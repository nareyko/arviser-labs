// What a run of clean tests can claim. Prints the rule of three, the exact
// one-sided 95% upper bound and the upper end of the exact two-sided 95%
// interval for x failures in n independent cases.
// Usage: node scripts/bounds.mjs
import { clopperPearson, upperOneSided, pct } from './stats.mjs';

const rows = [];
for (const n of [5, 20, 50, 100, 300]) rows.push([0, n]);
for (const x of [1, 2]) rows.push([x, 50]);

console.log('failures | cases | rule of three | exact one-sided 95% upper | exact two-sided 95% interval');
for (const [x, n] of rows) {
  const r3 = x === 0 ? pct(3 / n, 1) : 'n/a';
  const [lo, hi] = clopperPearson(x, n);
  console.log(`${x} | ${n} | ${r3} | ${pct(upperOneSided(x, n), 2)} | ${pct(lo, 2)} to ${pct(hi, 2)}`);
}
// Cases needed for a zero-failure run to support "below p" at one-sided 95%.
for (const p of [0.05, 0.02, 0.01]) {
  const n = Math.ceil(Math.log(0.05) / Math.log(1 - p));
  console.log(`zero failures in ${n} cases supports "below ${pct(p, 0)}" (one-sided 95%)`);
}
