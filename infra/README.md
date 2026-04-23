# Infra — Deploy, Nginx, systemd, CI/CD

Configuração de infraestrutura, deploy e pipelines. Ver
[`docs/13-hospedagem.md`](../docs/13-hospedagem.md) para detalhes.

## Estrutura (planejada)

```
infra/
├── nginx/
│   ├── agenda.conf                  # site (prd)
│   ├── agenda-hml.conf              # site (hml)
│   └── proxy_params
├── systemd/
│   └── agenda-backend.service
├── scripts/
│   ├── provision-vps.sh             # setup inicial (firewall, usuário, Java)
│   ├── deploy-backend.sh
│   ├── deploy-frontend.sh
│   └── rollback.sh
├── env/
│   ├── prd.env.example              # template, SEM segredos
│   └── hml.env.example
├── observability/
│   ├── docker-compose.yml           # Prometheus + Loki + Grafana
│   ├── prometheus.yml
│   ├── loki-config.yml
│   └── grafana/dashboards/
└── github-actions/
    ├── ci.yml
    ├── deploy-backend.yml
    └── deploy-frontend.yml
```

## Segredos

Arquivos `*.env` **reais** ficam apenas na VPS, `chmod 600`, owner root,
com `EnvironmentFile` do systemd. Este repositório contém **apenas**
templates `*.example`.

## Observabilidade (VPS-OBS)

Stack recomendada: Prometheus + Loki + Grafana + Alertmanager, em um
VPS dedicado com Docker Compose. Configurado para raspar métricas da
VPS-APP e receber logs via Promtail.

## CI/CD

- GitHub Actions:
  - `ci.yml` — build + test em cada PR.
  - `deploy-backend.yml` — deploy em HML ao merge em `main`;
    produção requer aprovação manual (environment protection rule).
  - `deploy-frontend.yml` — idem.
- Secrets: `DEPLOY_SSH_KEY`, `DEPLOY_HOST_HML`, `DEPLOY_HOST_PRD`.
