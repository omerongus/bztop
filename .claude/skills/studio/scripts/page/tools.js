/* Small things that the studio and its modules share. */

export function el(tag, props = {}, ...kids) {
  const e = Object.assign(document.createElement(tag), props);
  e.append(...kids);
  return e;
}

export async function ask(path, body) {
  const r = await fetch(path, body && { method: 'POST', headers: { 'X-Studio': 'yes' }, body: JSON.stringify(body) });
  const out = await r.json();
  if (out && out.error) throw new Error(out.error);
  return out;
}

/* An agent's Markdown as nodes. Never as HTML: the text is not trusted. */
export function text(source) {
  const out = [], lines = source.split('\n');
  let i = 0;
  const cells = line => line.trim().replace(/^\||\|$/g, '').split('|').map(c => c.trim());
  while (i < lines.length) {
    const line = lines[i];
    if (/^\s*```/.test(line)) {
      const code = [];
      for (i++; i < lines.length && !/^\s*```/.test(lines[i]); i++) code.push(lines[i]);
      i++;
      out.push(el('pre', { textContent: code.join('\n') }));
    } else if (/^#{1,6} /.test(line)) {
      out.push(el('h3', {}, ...inline(line.replace(/^#+ /, ''))));
      i++;
    } else if (/^\s*\|/.test(line) && /^\s*\|?[\s:|-]+$/.test(lines[i + 1] || '')) {
      const rows = [el('tr', {}, ...cells(line).map(c => el('th', {}, ...inline(c))))];
      for (i += 2; i < lines.length && /^\s*\|/.test(lines[i]); i++)
        rows.push(el('tr', {}, ...cells(lines[i]).map(c => el('td', {}, ...inline(c)))));
      out.push(el('table', {}, ...rows));
    } else if (/^\s*([-*]|\d+[.)]) /.test(line)) {
      const list = el(/^\s*\d/.test(line) ? 'ol' : 'ul');
      if (list.tagName === 'OL') list.start = parseInt(line.trim());
      for (; i < lines.length && /^\s*([-*]|\d+[.)]) /.test(lines[i]); i++)
        list.append(el('li', {}, ...inline(lines[i].replace(/^\s*([-*]|\d+[.)]) /, ''))));
      out.push(list);
    } else if (!line.trim()) {
      i++;
    } else {
      const part = [];
      for (; i < lines.length && lines[i].trim() && !/^\s*(```|#{1,6} |([-*]|\d+[.)]) |\|)/.test(lines[i]); i++) part.push(lines[i]);
      if (!part.length) part.push(lines[i++]);
      out.push(el('p', {}, ...inline(part.join('\n'))));
    }
  }
  return out;
}
function inline(source) {
  const out = [];
  const found = /`([^`]+)`|\*\*([^*]+)\*\*|\[([^\]]+)\]\((https?:\/\/[^)\s]+)\)|(?<![*\w])\*([^*\s][^*]*)\*(?![*\w])/g;
  let at = 0;
  for (const m of source.matchAll(found)) {
    out.push(source.slice(at, m.index));
    if (m[1]) out.push(el('code', { textContent: m[1] }));
    else if (m[2]) out.push(el('strong', { textContent: m[2] }));
    else if (m[5]) out.push(el('em', { textContent: m[5] }));
    else out.push(el('a', { textContent: m[3], href: m[4], target: '_blank', rel: 'noopener noreferrer' }));
    at = m.index + m[0].length;
  }
  out.push(source.slice(at));
  return out;
}
