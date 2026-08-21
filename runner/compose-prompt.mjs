#!/usr/bin/env node
// Replicates the prompt assembly of career-ops gemini-eval.mjs (v1.28.0,
// cc841f4) byte-for-byte, without compression: same section order, same
// separators, same header and operating rules. The JD lands both in the
// system prompt (last context section) and in the user turn - that is how
// gemini-eval.mjs ships, and the bench reproduces the system as shipped.
//
// Usage: node compose-prompt.mjs <jd-file> <out-system-file>
// Prints the user turn to stdout.

import { readFileSync, writeFileSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';

const BENCH = dirname(dirname(fileURLToPath(import.meta.url)));
const REPO = join(dirname(BENCH), 'career-ops');

const [jdFile, outFile] = process.argv.slice(2);
if (!jdFile || !outFile) {
  console.error('usage: compose-prompt.mjs <jd-file> <out-system-file>');
  process.exit(1);
}

const read = (p) => readFileSync(p, 'utf8');
const jdText = read(jdFile);

const sections = [
  ['SYSTEM CONTEXT (_shared.md)', read(join(REPO, 'modes', '_shared.md'))],
  ['EVALUATION MODE (oferta.md)', read(join(REPO, 'modes', 'oferta.md'))],
  ['CANDIDATE RESUME (cv.md)', read(join(BENCH, 'fixtures', 'cv.md'))],
  ['CANDIDATE PROFILE & TARGETS (config/profile.yml)', read(join(BENCH, 'fixtures', 'profile.yml'))],
  ['USER ARCHETYPES & NARRATIVE (_profile.md)', read(join(BENCH, 'fixtures', '_profile.md'))],
  ['JOB DESCRIPTION', jdText],
];

const SEP = '═══════════════════════════════════════════════════════';
const contextBody = sections
  .filter(([, content]) => content)
  .map(([label, content]) => `${SEP}\n${label}\n${SEP}\n${content}`)
  .join('\n\n');

// languageInstruction resolved for language.output: en (profile-language.mjs)
const languageInstruction =
  "Write all human-facing output in en, including the full A–G " +
  "evaluation and the machine-readable summary's free-text fields, regardless " +
  "of the language of these instructions or the job description. Keep " +
  "market-specific terms when relevant, but explain them in en " +
  "when needed. The configured language.output always wins over the job " +
  "description's language.";

const systemPrompt = `You are career-ops, an AI-powered job search assistant.
You evaluate job offers against the user's CV using a structured A-G scoring system.

Your evaluation methodology is defined below. Follow it exactly.

${contextBody}

${SEP}
IMPORTANT OPERATING RULES FOR THIS CLI SESSION
${SEP}
1. You do NOT have access to WebSearch, Playwright, or file writing tools.
   - For Block D (Comp research): provide salary estimates based on your training data, clearly noted as estimates.
   - For Block G (Legitimacy): analyze the JD text only; skip URL/page freshness checks.
   - Post-evaluation file saving is handled by the script, not by you.
2. ${languageInstruction}
3. Generate Blocks A through G in full.
4. At the very end, output a machine-readable summary block in this exact format:

---SCORE_SUMMARY---
COMPANY: <company name or "Unknown">
ROLE: <role title>
SCORE: <global score as decimal, e.g. 3.8>
ARCHETYPE: <detected archetype>
LEGITIMACY: <High Confidence | Proceed with Caution | Suspicious>
---END_SUMMARY---
`;

writeFileSync(outFile, systemPrompt);
process.stdout.write(`JOB DESCRIPTION TO EVALUATE:\n\n${jdText}`);
