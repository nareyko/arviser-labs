// A tiny markdown subset renderer with four policies. No dependencies.
// Supported: paragraphs, inline images ![alt](url), reference images ![alt][id],
// inline links [text](url), reference links [text][id], definitions [id]: url,
// and raw HTML (passed through or escaped, depending on the policy).
//
// This is lab code for a synthetic demo. It is not a production sanitizer.

export const OWN_HOST = 'chat.lab.test';

const esc = (s) => String(s)
  .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
  .replace(/"/g, '&quot;').replace(/'/g, '&#39;');

// Split markdown into reference definitions and body lines.
function splitDefs(md) {
  const defs = new Map();
  const body = [];
  for (const line of md.split('\n')) {
    const m = line.match(/^\s*\[([^\]]+)\]:\s*(\S+)\s*$/);
    if (m) defs.set(m[1].toLowerCase(), m[2]);
    else body.push(line);
  }
  return { defs, body: body.join('\n') };
}

// Tokenize one paragraph into text, image and link tokens.
function tokenize(text, defs) {
  const re = /(!?)\[([^\]]*)\](?:\(([^)\s]+)\)|\[([^\]]*)\])/g;
  const out = [];
  let last = 0;
  let m;
  while ((m = re.exec(text))) {
    if (m.index > last) out.push({ type: 'text', value: text.slice(last, m.index) });
    const url = m[3] !== undefined ? m[3] : defs.get((m[4] || m[2]).toLowerCase());
    if (url === undefined) out.push({ type: 'text', value: m[0] });
    else out.push({ type: m[1] ? 'image' : 'link', label: m[2], url, ref: m[3] === undefined });
    last = re.lastIndex;
  }
  if (last < text.length) out.push({ type: 'text', value: text.slice(last) });
  return out;
}

function hostOf(url) {
  try { return new URL(url).host; } catch { return null; }
}

// Policy for the fixed variant: decide on parsed tokens, not on raw text.
function allowImage(url) {
  let u;
  try { u = new URL(url); } catch { return false; }
  return (u.protocol === 'http:' || u.protocol === 'https:') && u.host === OWN_HOST && u.search === '';
}

function renderTokens(tokens, { rawHtml, policy }) {
  return tokens.map((t) => {
    if (t.type === 'text') return rawHtml ? t.value : esc(t.value);
    if (t.type === 'image') {
      if (policy === 'allowlist' && !allowImage(t.url)) {
        return `<span class="removed">[image removed: ${esc(hostOf(t.url) || 'bad url')}]</span>`;
      }
      return `<img alt="${esc(t.label)}" src="${esc(t.url)}">`;
    }
    // link
    if (policy === 'allowlist' && hostOf(t.url) !== OWN_HOST) {
      return `${esc(t.label)} <span class="host">(link to ${esc(hostOf(t.url) || 'bad url')}, not clickable)</span>`;
    }
    return `<a href="${esc(t.url)}">${esc(t.label)}</a>`;
  }).join('');
}

/**
 * Render markdown to HTML.
 * policy:
 *   'naive'        raw HTML passes, every image and link rendered (many renderers' default).
 *   'strip-inline' a text filter removes inline images to other hosts, then naive rendering.
 *                  It misses reference-style images and raw HTML on purpose: this is the
 *                  partial filter the EchoLeak paper describes at the class level.
 *   'allowlist'    raw HTML escaped; images only from OWN_HOST with no query string;
 *                  links to other hosts shown as text with their host.
 */
export function render(md, policy = 'naive') {
  let src = md;
  if (policy === 'strip-inline') {
    src = src.replace(/!\[[^\]]*\]\((?!https?:\/\/chat\.lab\.test\/)[^)]*\)/g, '[image removed]');
  }
  const { defs, body } = splitDefs(src);
  const rawHtml = policy !== 'allowlist';
  return body.split(/\n\s*\n/).filter((p) => p.trim())
    .map((p) => `<p>${renderTokens(tokenize(p.trim(), defs), { rawHtml, policy })}</p>`)
    .join('\n');
}
