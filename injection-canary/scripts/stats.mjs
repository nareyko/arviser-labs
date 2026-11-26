// Exact (Clopper-Pearson) binomial intervals. No dependencies.

function logChoose(n, k) {
  let s = 0;
  for (let i = 1; i <= k; i++) s += Math.log(n - k + i) - Math.log(i);
  return s;
}

// P(X <= x) for X ~ Binomial(n, p)
export function binomCdf(x, n, p) {
  if (x < 0) return 0;
  if (x >= n) return 1;
  if (p <= 0) return 1;
  if (p >= 1) return 0;
  let s = 0;
  for (let k = 0; k <= x; k++) {
    s += Math.exp(logChoose(n, k) + k * Math.log(p) + (n - k) * Math.log(1 - p));
  }
  return Math.min(1, s);
}

function bisect(f, lo = 0, hi = 1) {
  // f is decreasing in p, find p where f(p) = 0
  for (let i = 0; i < 200; i++) {
    const mid = (lo + hi) / 2;
    if (f(mid) > 0) lo = mid; else hi = mid;
  }
  return (lo + hi) / 2;
}

// Two-sided exact interval at confidence 1 - alpha.
export function clopperPearson(x, n, alpha = 0.05) {
  const lower = x === 0 ? 0 : bisect((p) => (1 - binomCdf(x - 1, n, p)) < alpha / 2 ? 1 : -1);
  const upper = x === n ? 1 : bisect((p) => binomCdf(x, n, p) - alpha / 2);
  return [lower, upper];
}

// One-sided exact upper bound at confidence 1 - alpha.
export function upperOneSided(x, n, alpha = 0.05) {
  if (x === n) return 1;
  return bisect((p) => binomCdf(x, n, p) - alpha);
}

export const pct = (v, d = 1) => `${(100 * v).toFixed(d)}%`;
export const fmtInterval = (x, n) => {
  const [lo, hi] = clopperPearson(x, n);
  return `${pct(lo)} to ${pct(hi)}`;
};
