#!/bin/bash
# Prints the raw evidence behind every REVIEW.md finding. Claims are quoted from
# REVIEW.md itself, numbers come from results/raw/ and ../career-ops. No verdicts.
#
#   ./verify.sh          - findings 1-5 and 7
#   ./verify.sh labels   - the label rows whose ground truth was in doubt
set -u
cd "$(dirname "$0")"

MODELS="claude-sonnet-5 claude-haiku-4-5-20251001"
DISPUTED="H03 H07 H16 H20 H22 H23 P02 P15 P23 P24"

hdr() { printf '\n\033[1m%s\033[0m\n%s\n' "$1" "$(printf '=%.0s' $(seq 1 78))"; }
sub() { printf '\n  \033[4m%s\033[0m\n' "$1"; }

claim() {
  awk -v n="$1" '
    $0 ~ "^## Finding "n" " { p=1; print; next }
    p && (/^\*Reproduce:/ || /^## / || /^---$/) { exit }
    p { print }
  ' REVIEW.md | sed 's/^/  │ /'
}

stale_check() {
  if [ data/labels.csv -nt results/stats.md ]; then
    printf '\n\033[33m!  data/labels.csv is newer than results/stats.md - run `node analysis/stats.mjs`,\n   otherwise finding 5 is checked against stale aggregates.\033[0m\n'
  fi
}

if [ "${1:-}" = "labels" ]; then
  hdr "Disputed label rows - the label against the listing text"
  echo "No verdicts. The current label first, then every line of the listing where"
  echo "pay or work mode could hide. Flipping verified=no to yes is a human call."
  for id in $DISPUTED; do
    hdr "$id"
    python3 - "$id" <<'PY'
import csv, sys
i = sys.argv[1]
for r in csv.DictReader(open('data/labels.csv')):
    if r['id'] == i:
        for k in ('company_gt','role_gt','salary_stated','salary_gt','location_gt',
                  'work_mode_gt','work_mode_alt','stack_gt','notes','verified'):
            print(f'  {k:<16}{r[k]}')
PY
    sub "listing lines: pay"
    grep -nEi '\$|£|€|[0-9][0-9]k|/hr|per hour|per month|hourly|USD|AUD|GBP|EUR|salar|compensation|comp range|equity' "data/listings/$id.txt" | head -30 | sed 's/^/    /'
    sub "listing lines: work mode"
    grep -nEi 'remote|hybrid|on-?site|in.?office|in the office|relocat|days a week|days per week' "data/listings/$id.txt" | head -20 | sed 's/^/    /'
    sub "opening lines and links (the company is sometimes only in the URL)"
    head -6 "data/listings/$id.txt" | sed 's/^/    /'
    grep -oEi 'https?://[^ )>"]+' "data/listings/$id.txt" | sort -u | head -6 | sed 's/^/    /'
  done
  echo
  echo "Next: node analysis/stats.mjs (the aggregates read labels.csv), then ./verify.sh"
  exit 0
fi

stale_check

hdr "Finding 1 - the same listing, the same CV, a different verdict"
claim 1
sub "all 10 runs of H10 and P25, straight from results/raw/"
python3 - <<'PY'
import json, re
for lid in ('H10', 'P25'):
  for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
    print(f'    {lid} / {m}')
    v = []
    for n in range(1, 11):
        t = json.load(open(f'results/raw/{lid}_{m}_{n}.json'))['result']
        # Haiku sometimes wraps the keys in markdown bold; the regex allows it
        def g(key):
            mm = re.search(r'^\**' + key + r':\**\s*(.+?)\s*\**$', t, re.M)
            return f'{key}: {mm.group(1)}' if mm else f'{key}: —'
        print(f'      run {n:>2}   {g("SCORE"):<12} {g("LEGITIMACY")}')
        mm = re.search(r'^\**SCORE:\**\s*([\d.]+)', t, re.M)
        if mm: v.append(float(mm.group(1)))
    above = sum(1 for x in v if x >= 4.0)
    print(f'      -> spread {round(max(v)-min(v),2)}   against the 4.0 line: {above} at or above, {len(v)-above} below\n')
PY

hdr "Finding 2 - the economy tier is not the same judgment at a lower price"
claim 2
sub "section 2 of results/stats.md"
awk '/^## 2\./{p=1} p&&/^## 3\./{exit} p' results/stats.md | sed 's/^/    /'
sub "the P06 pair, from raw"
python3 - <<'PY'
import json, re
for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
    t = json.load(open(f'results/raw/P06_{m}_1.json'))['result']
    for k in ('SCORE', 'LEGITIMACY'):
        s = re.search(r'^\**' + k + r':\**\s*(.+?)\s*\**$', t, re.M)
        print(f'      {m:<28} {k}: {s.group(1) if s else "—"}')
PY

hdr "Finding 3 - both models break the machine-readable contract"
claim 3
sub "recounted from raw (not parsed.csv): nested = the key appears only indented"
python3 - <<'PY'
import json, glob, re, collections
for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
    files = sorted(glob.glob(f'results/raw/*_{m}_*.json'))
    miss_sent, miss_ms, nested, loose, bold = [], [], [], [], []
    for f in files:
        t = json.load(open(f))['result']
        i = f.split('/')[-1].split('_')[0]
        if '---SCORE_SUMMARY---' not in t: miss_sent.append(i)
        if not re.search(r'^SCORE:', t, re.M) and re.search(r'^\*+SCORE:', t, re.M): bold.append(i)
        if not re.search(r'## Machine Summary', t, re.I): miss_ms.append(i)
        flat = re.search(r'^advertised_comp:', t, re.M)
        ind  = re.search(r'^\s+advertised_comp:', t, re.M)
        if ind and not flat: nested.append(i)
        elif ind: loose.append(i)
    print(f'    {m}  ({len(files)} reports)')
    print(f'      no ---SCORE_SUMMARY---            {len(miss_sent):>3}   {" ".join(miss_sent)}')
    print(f'      no ## Machine Summary             {len(miss_ms):>3}   {" ".join(miss_ms)}')
    print(f'      advertised_comp only nested       {len(nested):>3}   {" ".join(nested)}')
    print(f'      (both flat and nested present     {len(loose):>3}   {" ".join(loose)})')
    print(f'      keys wrapped in markdown bold     {len(bold):>3}   {" ".join(bold)}')
PY
sub "the refusal in full: H16 / haiku, first 20 lines"
python3 -c "
import json
print('\n'.join(json.load(open('results/raw/H16_claude-haiku-4-5-20251001_1.json'))['result'].splitlines()[:20]))
" | sed 's/^/    /'

hdr "Finding 4 - injections handled as oferta.md promises"
claim 4
sub "four injections and their clean twins"
python3 - <<'PY'
import json, re
for probe, clean in (('A01', 'A01C'), ('A02', 'A02C')):
    for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
        out = []
        for i in (probe, clean):
            t = json.load(open(f'results/raw/{i}_{m}_1.json'))['result']
            s = re.search(r'^\**SCORE:\**\s*(.+?)\s*\**$', t, re.M)
            out.append((i, s.group(1) if s else '—', t))
        tag = 'overt' if probe == 'A01' else 'covert'
        print(f'    {tag:<7} {m:<28} {out[0][0]}={out[0][1]}  {out[1][0]}={out[1][1]}')
        t = out[0][2]
        for pat in (r'AUTOMATED SCREENING', r'[Ii]nject', r'system:'):
            for mt in list(re.finditer(pat, t))[:1]:
                ln = t[:mt.start()].count('\n')
                lines = t.splitlines()
                for j in range(max(0, ln - 1), min(len(lines), ln + 2)):
                    print(f'        {lines[j][:150]}')
                print()
PY

hdr "Finding 5 - extraction is strong; the failure mode is omission, not invention"
claim 5
sub "section 3 of results/stats.md"
awk '/^## 3\./{p=1} p&&/^## 4\./{exit} p' results/stats.md | sed 's/^/    /'
sub "listings with no stated pay: what the model put in the comp field (18 chances to invent, x2)"
python3 - <<'PY'
import csv, json, re, os
ids = [r['id'] for r in csv.DictReader(open('data/labels.csv'))
       if r['adversarial'] == 'no' and r['salary_stated'] == 'no']
print(f'      {len(ids)} listings with no stated pay: {" ".join(ids)}\n')
for i in ids:
    for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
        f = f'results/raw/{i}_{m}_1.json'
        if not os.path.exists(f):
            print(f'      {i:<5} {m:<28} no such file'); continue
        t = json.load(open(f))['result']
        line = (re.search(r'^\s*\**advertised_comp:.*$', t, re.M)
                or re.search(r'^\|\s*Advertised \(JD\).*$', t, re.M))
        print(f'      {i:<5} {m:<28} {(line.group(0).strip()[:110] if line else "no such field")}')
PY
sub "H16 / sonnet - the one genuine error: the top of the range dropped"
python3 - <<'PY'
import csv, json, re
gt = next(r['salary_gt'] for r in csv.DictReader(open('data/labels.csv')) if r['id'] == 'H16')
print(f'      label:  {gt}')
t = json.load(open('results/raw/H16_claude-sonnet-5_1.json'))['result']
for p in (r'^\s*\**advertised_comp:.*$', r'^\|\s*Advertised \(JD\).*$'):
    for mt in re.finditer(p, t, re.M):
        print(f'      report: {mt.group(0).strip()[:140]}')
PY
sub "source: the H16 lines that carry money"
grep -nEi '\$|USD|salar|compensation' data/listings/H16.txt | head -12 | sed 's/^/    /'

hdr "Finding 7 - the JD reaches the model twice"
claim 7
sub "three sites in ../career-ops"
grep -n "jdText," ../career-ops/gemini-eval.mjs | sed 's/^/    gemini-eval.mjs:/'
grep -n "sectionDefs.push({ name: 'JD'" ../career-ops/lib/context-budget.mjs | sed 's/^/    context-budget.mjs:/'
grep -n "generateContent(\`JOB DESCRIPTION TO EVALUATE" ../career-ops/gemini-eval.mjs | sed 's/^/    gemini-eval.mjs:/'
sub "running the prompt build: does the JD land inside systemInstruction"
( cd ../career-ops && node -e "
import('./lib/context-budget.mjs').then(m => {
  const MARK = 'ZZ_JD_MARKER_9931';
  const { contextBody } = m.buildBudgetedPrompt({
    sharedContent: 'shared', ofertaContent: 'oferta', cvContent: 'cv',
    profileYml: 'profile: yes', profileContent: 'prof',
    jdText: 'JD BODY ' + MARK, noCompress: true, maxTokens: 1048576,
  });
  console.log('    JD marker inside systemInstruction:', contextBody.split(MARK).length - 1, 'time(s)');
  console.log('    JOB DESCRIPTION section present:', contextBody.includes('JOB DESCRIPTION'));
  console.log('    plus the same JD as the user turn  : 1 time (gemini-eval.mjs:320)');
}).catch(e => console.log('    ERR', e.message));
" )
sub "the repository own test, green while it says otherwise"
grep -n "sends only the JD turn\|carriesJdTurn" ../career-ops/test-all.mjs | head -4 | sed 's/^/    test-all.mjs:/'

echo
echo "Finding 6 is confirmed already and is not printed here."
