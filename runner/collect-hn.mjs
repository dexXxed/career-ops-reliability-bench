#!/usr/bin/env node
// Fetch top-level comments (job listings) from an HN "Who is hiring" thread
// via the Algolia items API and dump them as a JSON pool for curation.
//
// Usage: node collect-hn.mjs <threadId> <out.json>

const [threadId, outPath] = process.argv.slice(2);
if (!threadId || !outPath) {
  console.error('usage: collect-hn.mjs <threadId> <out.json>');
  process.exit(1);
}

const res = await fetch(`https://hn.algolia.com/api/v1/items/${threadId}`);
if (!res.ok) throw new Error(`Algolia ${res.status}`);
const thread = await res.json();

const decode = (s) =>
  s
    .replace(/<p>/g, '\n\n')
    .replace(/<[^>]+>/g, '')
    .replace(/&#x27;/g, "'")
    .replace(/&#x2F;/g, '/')
    .replace(/&quot;/g, '"')
    .replace(/&gt;/g, '>')
    .replace(/&lt;/g, '<')
    .replace(/&amp;/g, '&')
    .trim();

const pool = (thread.children || [])
  .filter((c) => c.text && !c.deleted)
  .map((c) => ({
    hn_id: c.id,
    author: c.author,
    created_at: c.created_at,
    url: `https://news.ycombinator.com/item?id=${c.id}`,
    text: decode(c.text),
  }))
  .filter((c) => c.text.length >= 200);

const { writeFileSync } = await import('fs');
writeFileSync(outPath, JSON.stringify(pool, null, 2));
console.log(`${pool.length} top-level listings >= 200 chars (thread ${threadId})`);
