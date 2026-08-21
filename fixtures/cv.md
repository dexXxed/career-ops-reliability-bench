# Alex Rivera

Austin, TX · alex.rivera@example.com · github.com/alexrivera-example

## Summary

Senior engineer with 9 years in backend and data systems, the last 3 focused on
LLM applications in production: evaluation pipelines, agent orchestration, and
observability. I care about measured reliability - every AI system I ship carries
an eval suite with a known error rate.

## Experience

### Senior AI Engineer - Northwind Analytics (2023-present)

- Built the evaluation harness for a fleet of 4 customer-support bots: 500-case
  held-out set, three-stage LLM-judge (find, refute, agree), judge false-positive
  rate measured at 2.1% with confidence intervals reported quarterly
- Designed a document-extraction agent (invoices, contracts) with human-in-the-loop
  escalation; cut manual review time 60% for a 12-person operations team
- Ran the migration from GPT-4-class to newer models across 6 production prompts;
  regression suite caught 2 breaking behavior changes before rollout
- Set up tracing and drift dashboards (OpenTelemetry, Grafana) for all LLM calls;
  p95 latency and per-prompt cost tracked per release

### Backend Engineer - Meridian Logistics Software (2019-2023)

- Owned the pricing service (Python, PostgreSQL, Kafka): 40M events/day,
  99.95% uptime over final two years
- Led the move from a monolith to 8 services; deployment frequency went from
  biweekly to daily
- Mentored 3 junior engineers; two promoted to mid-level

### Software Engineer - Bluegrass Systems (2016-2019)

- Full-stack work on a B2B inventory product (Django, React)
- Built the reporting pipeline that became the company's first paid add-on

## Skills

Python, TypeScript, SQL · LangGraph, LangChain, OpenAI/Anthropic APIs ·
pytest, evaluation design, LLM-as-judge calibration · PostgreSQL, Kafka, Redis ·
Docker, Terraform, AWS (ECS, Lambda, S3) · OpenTelemetry, Grafana

## Education

B.S. Computer Science, University of Texas at Austin, 2016

## Notes

- No people-management experience beyond mentoring
- No computer-vision or classical-ML research background
- English native; conversational Spanish
