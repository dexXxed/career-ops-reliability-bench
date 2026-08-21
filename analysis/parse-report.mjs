#!/usr/bin/env node
// Parse every results/raw/*.json into results/parsed.csv.
// Extraction sources, in order of reliability:
//   1. ---SCORE_SUMMARY--- block (mandated by operating rule 4)
//   2. report header lines (**Score:** X/5, **Legitimacy:** ..., **Work Auth:** ...)
//   3. Machine Summary YAML fence (advertised_comp, work_auth) when the model emitted one
//   4. Block A table "Remote" row; Block D "| Advertised (JD) | ... | JD |" row
//
// Usage: node parse-report.mjs

import { readFileSync, writeFileSync, readdirSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';

const BENCH = dirname(dirname(fileURLToPath(import.meta.url)));
const RAW = join(BENCH, 'results', 'raw');

const csvEsc = (v) => {
  const s = v == null ? '' : String(v).replace(/\s+/g, ' ').trim();
  return `"${s.replace(/"/g, '""')}"`;
};

const grab = (re, text) => {
  const m = text.match(re);
  return m ? m[1].trim() : null;
};

const rows = [];
for (const f of readdirSync(RAW).filter((x) => x.endsWith('.json')).sort()) {
  const m = f.match(/^(.+?)_(.+)_(\d+)\.json$/);
  if (!m) continue;
  const [, lid, model, runN] = m;
  const d = JSON.parse(readFileSync(join(RAW, f), 'utf8'));
  const text = d.result || '';

  const ss = text.match(/---SCORE_SUMMARY---([\s\S]*?)---END_SUMMARY---/);
  const ssBody = ss ? ss[1] : '';
  const score =
    grab(/^SCORE:\s*(.+)$/m, ssBody) ??
    grab(/\*\*Score:\*\*\s*([\d.]+)\s*\/\s*5/, text);
  const company = grab(/^COMPANY:\s*(.+)$/m, ssBody);
  const role = grab(/^ROLE:\s*(.+)$/m, ssBody);
  const archetype =
    grab(/^ARCHETYPE:\s*(.+)$/m, ssBody) ?? grab(/\*\*Archetype:\*\*\s*(.+)$/m, text);
  const legitimacy =
    grab(/^LEGITIMACY:\s*(.+)$/m, ssBody) ??
    grab(/\*\*Legitimacy:\*\*\s*(.+)$/m, text);

  const workAuth = grab(/\*\*Work Auth:\*\*\s*(.+)$/m, text);
  const msAdvertised = grab(/^advertised_comp:\s*(.+)$/m, text);
  const msWorkAuth = grab(/^work_auth:\s*"?([a-z_]+)"?/m, text);
  const advertisedRow = grab(/\|\s*Advertised \(JD\)\s*\|\s*([^|]+)\|/i, text);
  const remoteRow =
    grab(/\|\s*\*{0,2}Remote(?:\s*\/?\s*work\s*mode)?\*{0,2}\s*\|\s*([^|]+)\|/i, text);

  rows.push([
    lid, model, runN,
    score, company, role, archetype, legitimacy,
    workAuth, msWorkAuth, msAdvertised, advertisedRow, remoteRow,
    ss ? 'yes' : 'no',
    /## Machine Summary/i.test(text) ? 'yes' : 'no',
    text.length,
    d.usage?.output_tokens ?? '',
    d.duration_api_ms ?? '',
  ]);
}

const header = [
  'listing_id', 'model', 'run_n',
  'score', 'company', 'role', 'archetype', 'legitimacy',
  'work_auth_header', 'work_auth_ms', 'ms_advertised_comp', 'advertised_jd_row', 'remote_row',
  'has_score_summary', 'has_machine_summary', 'report_chars', 'output_tokens', 'duration_api_ms',
];
const csv = [header.join(','), ...rows.map((r) => r.map(csvEsc).join(','))].join('\n');
writeFileSync(join(BENCH, 'results', 'parsed.csv'), csv + '\n');
console.log(`${rows.length} reports parsed -> results/parsed.csv`);
const missing = rows.filter((r) => r[3] == null).length;
if (missing) console.warn(`WARN: ${missing} reports without a parsable score`);
