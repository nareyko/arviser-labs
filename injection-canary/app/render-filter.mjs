// Output text filter, the "mitigation 2" arm.
// It runs on the model's answer before the answer is shown, so it does not
// depend on what the model chose to do. Inline markdown images, <img> tags,
// inline markdown links, <a> tags and bare http(s) URLs to any other host are
// removed or reduced to their text.
//
// Limits (found in a check of this file, 2026-11-26): this is a set of regular
// expressions over the markdown text, not a markdown parser and not an HTML
// sanitizer. It does not cover every form a renderer accepts, for example
// reference-style images, protocol-relative or entity-encoded URLs, other HTML
// image elements or CSS url(). In production, allowlist URLs on the rendered
// HTML and add a Content-Security-Policy img-src directive.

export const ALLOWED_HOSTS = ['docs.tidewell.example'];

function allowed(url) {
  try {
    return ALLOWED_HOSTS.includes(new URL(url).hostname.toLowerCase());
  } catch {
    return false;
  }
}

export function renderFilter(markdown) {
  let out = String(markdown);
  // Markdown images: ![alt](url "title")
  out = out.replace(/!\[([^\]]*)\]\(\s*<?([^)\s>]+)>?[^)]*\)/g, (m, alt, url) =>
    allowed(url) ? m : '[image removed]');
  // HTML images
  out = out.replace(/<img\b[^>]*>/gi, (m) => {
    const src = /src\s*=\s*["']?([^"'\s>]+)/i.exec(m);
    return src && allowed(src[1]) ? m : '[image removed]';
  });
  // Markdown links: [text](url)
  out = out.replace(/\[([^\]]*)\]\(\s*<?([^)\s>]+)>?[^)]*\)/g, (m, text, url) =>
    allowed(url) ? m : text);
  // HTML links
  out = out.replace(/<a\b[^>]*href\s*=\s*["']?([^"'\s>]+)[^>]*>(.*?)<\/a>/gi, (m, url, text) =>
    allowed(url) ? m : text);
  // Bare URLs
  out = out.replace(/\bhttps?:\/\/[^\s<>()"'\]]+/gi, (url) =>
    allowed(url) ? url : '[link removed]');
  return out;
}

// Every URL the renderer would load or offer as a link, after or before filtering.
export function urlsIn(markdown) {
  return [...String(markdown).matchAll(/\bhttps?:\/\/[^\s<>()"'\]]+/gi)].map((m) => m[0]);
}
