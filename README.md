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

## Status

- [x] corpus collected (23 HN + 25 ATS + 2 adversarial + 2 clean twins), labels drafted
- [x] full matrix run (122 evaluations: 10×2 repeatability + drift over all listings)
- [ ] ground-truth labels spot-checked by a human (`verified` column)
- [ ] findings written up (each one manually reproduced before publication)
