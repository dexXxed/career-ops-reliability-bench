# career-ops reliability bench

An independent measurement of how reliable the LLM scoring in
[santifer/career-ops](https://github.com/santifer/career-ops) (v1.28.0) is:
score repeatability, drift between models, deterministic field extraction,
and prompt-injection handling.

Not affiliated with the career-ops project. The system's prompts are run
as shipped; nothing in career-ops is modified. See `METHODOLOGY.md` for
exactly what is measured and how, and `results/stats.md` for the numbers.

## Layout

```
fixtures/    synthetic candidate held constant across every run
data/        50 job listings (manifests + snapshots) and ground-truth labels
runner/      prompt assembly (byte-faithful to gemini-eval.mjs) + matrix runner
results/     raw model outputs (JSON), parsed.csv, stats.md
analysis/    parser and aggregation, node stdlib only
```

## Where to start

**[REVIEW.md](REVIEW.md)** — seven findings, each with the evidence it rests on
and an explicit note on what it does *not* prove.
**[METHODOLOGY.md](METHODOLOGY.md)** — corpus, prompt assembly, and every
limitation.
**[results/stats.md](results/stats.md)** — the aggregate tables.

## Verifying it yourself

```
./verify.sh            # every finding, claim quoted above the raw evidence
./verify.sh labels     # the ground-truth rows, label against listing text
```

`verify.sh` prints unaggregated output straight from `results/raw/` and the
source listings. It never prints a verdict, so a reader can disagree with the
write-up while looking at the same bytes it was written from.

To re-run the measurement from scratch, see *Reproducing* in
[METHODOLOGY.md](METHODOLOGY.md).

## Status

- [x] corpus collected (23 HN + 25 ATS + 2 adversarial + 2 clean twins)
- [x] full matrix run — 140 evaluations, 2.5M output tokens
- [x] repeatability measured on two canonical listings, not one
- [x] ground-truth labels audited against the source texts; two errors found and fixed
- [x] every finding manually reproduced before publication

Findings 1–7 are marked `confirmed`. The bench's own defects are documented in
Finding 6 rather than quietly fixed.
