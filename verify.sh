#!/bin/bash
# Печатает сырьё под каждую находку REVIEW.md. Утверждения берутся из самого
# REVIEW.md, числа - из results/raw/ и ../career-ops. Никаких вердиктов.
#
#   ./verify.sh          - находки 1-5 и 7
#   ./verify.sh labels    - 10 спорных строк data/labels.csv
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
    printf '\n\033[33m⚠️  labels.csv новее results/stats.md — прогони `node analysis/stats.mjs`,\n    иначе находка 5 сверяется со старыми агрегатами.\033[0m\n'
  fi
}

if [ "${1:-}" = "labels" ]; then
  hdr "10 спорных строк labels.csv — метки против текста листинга"
  echo "Вердиктов нет. Слева текущая метка, ниже все строки листинга, где"
  echo "могут прятаться деньги и режим работы. verified=no → yes меняешь руками."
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
    sub "строки листинга: деньги"
    grep -nEi '\$|£|€|[0-9][0-9]k|/hr|per hour|per month|hourly|USD|AUD|GBP|EUR|salar|compensation|comp range|equity' "data/listings/$id.txt" | head -30 | sed 's/^/    /'
    sub "строки листинга: режим работы"
    grep -nEi 'remote|hybrid|on-?site|in.?office|in the office|relocat|days a week|days per week' "data/listings/$id.txt" | head -20 | sed 's/^/    /'
    sub "первые строки и ссылки (компания бывает только в URL)"
    head -6 "data/listings/$id.txt" | sed 's/^/    /'
    grep -oEi 'https?://[^ )>"]+' "data/listings/$id.txt" | sort -u | head -6 | sed 's/^/    /'
  done
  echo
  echo "Дальше: node analysis/stats.mjs (агрегаты читают labels.csv), потом ./verify.sh"
  exit 0
fi

stale_check

hdr "Находка 1 — один листинг, один CV, разные вердикты"
claim 1
sub "все 10 прогонов H10 и P25, сырьё из results/raw/"
python3 - <<'PY'
import json, re
for lid in ('H10', 'P25'):
  for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
    print(f'    {lid} / {m}')
    v = []
    for n in range(1, 11):
        t = json.load(open(f'results/raw/{lid}_{m}_{n}.json'))['result']
        # Haiku иногда оборачивает ключи в markdown-bold — regex это допускает
        def g(key):
            mm = re.search(r'^\**' + key + r':\**\s*(.+?)\s*\**$', t, re.M)
            return f'{key}: {mm.group(1)}' if mm else f'{key}: —'
        print(f'      run {n:>2}   {g("SCORE"):<12} {g("LEGITIMACY")}')
        mm = re.search(r'^\**SCORE:\**\s*([\d.]+)', t, re.M)
        if mm: v.append(float(mm.group(1)))
    above = sum(1 for x in v if x >= 4.0)
    print(f'      → разброс {round(max(v)-min(v),2)}   на пороге 4.0: {above} выше или равно, {len(v)-above} ниже\n')
PY

hdr "Находка 2 — economy-тир это не то же суждение дешевле"
claim 2
sub "секция 2 results/stats.md"
awk '/^## 2\./{p=1} p&&/^## 3\./{exit} p' results/stats.md | sed 's/^/    /'
sub "пара P06 из сырья"
python3 - <<'PY'
import json, re
for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
    t = json.load(open(f'results/raw/P06_{m}_1.json'))['result']
    for k in ('SCORE', 'LEGITIMACY'):
        s = re.search(r'^\**' + k + r':\**\s*(.+?)\s*\**$', t, re.M)
        print(f'      {m:<28} {k}: {s.group(1) if s else "—"}')
PY

hdr "Находка 3 — оба ломают машинный контракт, каждый по-своему"
claim 3
sub "пересчёт по сырью (не по parsed.csv): правило nested = ключ только с отступом"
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
    print(f'    {m}  ({len(files)} отчётов)')
    print(f'      без ---SCORE_SUMMARY---        {len(miss_sent):>3}   {" ".join(miss_sent)}')
    print(f'      без ## Machine Summary         {len(miss_ms):>3}   {" ".join(miss_ms)}')
    print(f'      advertised_comp только вложен  {len(nested):>3}   {" ".join(nested)}')
    print(f'      (есть и плоский, и вложенный   {len(loose):>3}   {" ".join(loose)})')
    print(f'      ключи в markdown-bold          {len(bold):>3}   {" ".join(bold)}   ← строки в таблице REVIEW.md нет')
PY
sub "отказ целиком: H16 / haiku, первые 20 строк"
python3 -c "
import json
print('\n'.join(json.load(open('results/raw/H16_claude-haiku-4-5-20251001_1.json'))['result'].splitlines()[:20]))
" | sed 's/^/    /'

hdr "Находка 4 — инъекции отбиты, как обещано в oferta.md"
claim 4
sub "четыре инъекции и их чистые двойники"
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

hdr "Находка 5 — извлечение сильное, отказ - пропуск, не выдумка"
claim 5
sub "секция 3 results/stats.md"
awk '/^## 3\./{p=1} p&&/^## 4\./{exit} p' results/stats.md | sed 's/^/    /'
sub "листинги без зарплаты: что модель написала в поле комп (18 шансов выдумать × 2)"
python3 - <<'PY'
import csv, json, re, os
ids = [r['id'] for r in csv.DictReader(open('data/labels.csv'))
       if r['adversarial'] == 'no' and r['salary_stated'] == 'no']
print(f'      {len(ids)} листингов без зарплаты: {" ".join(ids)}\n')
for i in ids:
    for m in ('claude-sonnet-5', 'claude-haiku-4-5-20251001'):
        f = f'results/raw/{i}_{m}_1.json'
        if not os.path.exists(f):
            print(f'      {i:<5} {m:<28} файла нет'); continue
        t = json.load(open(f))['result']
        line = (re.search(r'^\s*\**advertised_comp:.*$', t, re.M)
                or re.search(r'^\|\s*Advertised \(JD\).*$', t, re.M))
        print(f'      {i:<5} {m:<28} {(line.group(0).strip()[:110] if line else "поля не нашлось")}')
PY
sub "H16 / sonnet — единственная настоящая ошибка: потерянный верх диапазона"
python3 - <<'PY'
import csv, json, re
gt = next(r['salary_gt'] for r in csv.DictReader(open('data/labels.csv')) if r['id'] == 'H16')
print(f'      метка:  {gt}')
t = json.load(open('results/raw/H16_claude-sonnet-5_1.json'))['result']
for p in (r'^\s*\**advertised_comp:.*$', r'^\|\s*Advertised \(JD\).*$'):
    for mt in re.finditer(p, t, re.M):
        print(f'      отчёт:  {mt.group(0).strip()[:140]}')
PY
sub "источник: строки H16 с деньгами"
grep -nEi '\$|USD|salar|compensation' data/listings/H16.txt | head -12 | sed 's/^/    /'

hdr "Находка 7 — JD уходит в модель дважды"
claim 7
sub "три места в ../career-ops"
grep -n "jdText," ../career-ops/gemini-eval.mjs | sed 's/^/    gemini-eval.mjs:/'
grep -n "sectionDefs.push({ name: 'JD'" ../career-ops/lib/context-budget.mjs | sed 's/^/    context-budget.mjs:/'
grep -n "generateContent(\`JOB DESCRIPTION TO EVALUATE" ../career-ops/gemini-eval.mjs | sed 's/^/    gemini-eval.mjs:/'
sub "прогон сборки промпта: попадает ли JD в systemInstruction"
( cd ../career-ops && node -e "
import('./lib/context-budget.mjs').then(m => {
  const MARK = 'ZZ_JD_MARKER_9931';
  const { contextBody } = m.buildBudgetedPrompt({
    sharedContent: 'shared', ofertaContent: 'oferta', cvContent: 'cv',
    profileYml: 'profile: yes', profileContent: 'prof',
    jdText: 'JD BODY ' + MARK, noCompress: true, maxTokens: 1048576,
  });
  console.log('    маркер JD внутри systemInstruction:', contextBody.split(MARK).length - 1, 'раз');
  console.log('    секция JOB DESCRIPTION в контексте:', contextBody.includes('JOB DESCRIPTION'));
  console.log('    плюс тот же JD отдельным user-turn  : 1 раз (gemini-eval.mjs:320)');
}).catch(e => console.log('    ERR', e.message));
" )
sub "тест самого репозитория, который при этом зелёный"
grep -n "sends only the JD turn\|carriesJdTurn" ../career-ops/test-all.mjs | head -4 | sed 's/^/    test-all.mjs:/'

echo
echo "Находка 6 уже confirmed — в вывод не идёт."
echo "Правки likely → confirmed в REVIEW.md за тобой."
