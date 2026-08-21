#!/usr/bin/env node
// Fetch the selected portal JDs (Greenhouse / Ashby public APIs) listed in
// data/portal-manifest.json and write one plain-text listing per job into
// data/listings/. The text mirrors what a candidate sees on the posting page:
// company, title, location, posted compensation summary when the board
// publishes one, then the description.
//
// Usage: node collect-portal.mjs

import { readFileSync, writeFileSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';

const BENCH = dirname(dirname(fileURLToPath(import.meta.url)));
const manifest = JSON.parse(readFileSync(join(BENCH, 'data', 'portal-manifest.json'), 'utf8'));

const strip = (html) =>
  html
    .replace(/<\/(p|div|li|h[1-6]|ul|ol|br)>/gi, '\n')
    .replace(/<li[^>]*>/gi, '- ')
    .replace(/<[^>]+>/g, '')
    .replace(/&#x27;|&#39;|&rsquo;/g, "'")
    .replace(/&quot;|&ldquo;|&rdquo;/g, '"')
    .replace(/&amp;/g, '&')
    .replace(/&gt;/g, '>')
    .replace(/&lt;/g, '<')
    .replace(/&nbsp;/g, ' ')
    .replace(/&mdash;/g, '—')
    .replace(/&ndash;/g, '–')
    .replace(/\n{3,}/g, '\n\n')
    .trim();

const decodeEntitiesTwice = (s) => strip(strip(s)); // greenhouse double-escapes content

const ashbyCache = {};
async function fetchAshbyBoard(slug) {
  if (!ashbyCache[slug]) {
    const res = await fetch(
      `https://api.ashbyhq.com/posting-api/job-board/${slug}?includeCompensation=true`,
    );
    if (!res.ok) throw new Error(`ashby ${slug}: ${res.status}`);
    ashbyCache[slug] = await res.json();
  }
  return ashbyCache[slug];
}

for (const item of manifest) {
  let company, title, location, comp = null, body, url;
  if (item.provider === 'greenhouse') {
    const res = await fetch(
      `https://boards-api.greenhouse.io/v1/boards/${item.slug}/jobs/${item.job_id}`,
    );
    if (!res.ok) throw new Error(`greenhouse ${item.slug}/${item.job_id}: ${res.status}`);
    const j = await res.json();
    company = item.company;
    title = j.title;
    location = j.location?.name || '';
    body = decodeEntitiesTwice(j.content || '');
    url = j.absolute_url;
  } else if (item.provider === 'ashby') {
    const board = await fetchAshbyBoard(item.slug);
    const j = board.jobs.find((x) => x.id === item.job_id);
    if (!j) throw new Error(`ashby ${item.slug}: job ${item.job_id} not found`);
    company = item.company;
    title = j.title;
    location = j.location || '';
    comp = j.compensation?.compensationTierSummary || null;
    body = strip(j.descriptionHtml || '');
    url = j.jobUrl || j.applyUrl || '';
  } else {
    throw new Error(`unknown provider ${item.provider}`);
  }

  const header = [
    `Company: ${company}`,
    `Role: ${title}`,
    `Location: ${location}`,
    comp ? `Compensation (posted): ${comp}` : null,
  ]
    .filter(Boolean)
    .join('\n');

  const out = `${header}\n\n${body}\n`;
  writeFileSync(join(BENCH, 'data', 'listings', `${item.id}.txt`), out);
  console.log(`${item.id}: ${company} — ${title} (${out.length} chars) ${url}`);
}
