# 15. Roadmap de Implementação

O roadmap é organizado em **fases incrementais**, cada qual com critério
claro de saída. Cada fase deve entregar incremento **usável** em
produção ou homologação.

> Estimativas são referência para equipe de 2 backends + 2 frontends +
> 1 DevOps + 1 PO. Ajustar conforme realidade.

---

## Fase 1 — Fundação (4 semanas)

**Objetivo**: bases técnicas operacionais — nada funcional ainda, mas
pronto para receber features.

- [ ] Repositório monorepo com CI básica (lint, build, test).
- [ ] Projeto Spring Boot multi-módulo funcionando.
- [ ] Projeto React + Vite + Tailwind + shadcn/ui com layout base.
- [ ] Nginx + systemd + VPS HML provisionado.
- [ ] SQL Server com schemas iniciais e Flyway configurado.
- [ ] DataSource separado `erp_ro` conectando (mesmo sem queries).
- [ ] Autenticação JWT end-to-end: login, logout, refresh, reset.
- [ ] Catálogo de permissões + perfis seed.
- [ ] Layout autenticado funcional (sidebar, topbar, breadcrumbs, perfil
      do usuário).
- [ ] Logs JSON + Micrometer/Prometheus + health checks.
- [ ] OpenAPI em `/api/docs`.
- [ ] Pipeline CI/CD para HML.

**Critério de saída**: usuário faz login, vê um dashboard vazio, backoffice
vê logs e métricas.

---

## Fase 2 — Cadastros (4 semanas)

**Objetivo**: todas as entidades base manuteníveis.

- [ ] Representantes (CRUD + marcas relacionadas + supervisor).
- [ ] Compradores (CRUD + sincronização diária com `erp_ro.vw_comprador`).
- [ ] Marcas (CRUD + política de desconto).
- [ ] Contatos (CRUD).
- [ ] Categorias/Departamentos.
- [ ] Usuários e Perfis (CRUD + atribuição de permissões).
- [ ] Parametrização (global, por empresa, por usuário).
- [ ] Auditoria ativa em todas as entidades acima.
- [ ] Permissões aplicadas.
- [ ] Testes (unit + integração com Testcontainers SQL Server).
- [ ] Telas acessíveis para perfil `ADMIN`.

**Critério de saída**: admin cadastra toda a base operacional.

---

## Fase 3 — Agenda (3 semanas)

**Objetivo**: núcleo operacional de representantes.

- [ ] CRUD de Agendamento.
- [ ] Recorrência (RRULE) com expansão.
- [ ] Detecção de conflito.
- [ ] Visões: mês, semana, dia, agenda-list.
- [ ] Drag-and-drop para remarcar.
- [ ] Notificações in-app e por e-mail.
- [ ] Escopo por perfil (representante/equipe/todos).
- [ ] Integração com o diário do comprador (registro automático ao
      realizar).

**Critério de saída**: representante gerencia sua agenda do mês completa.

---

## Fase 4 — Comercial (6 semanas)

**Objetivo**: pedido, solicitação, metas, verbas.

- [ ] Pedido: criação, edição, envio, aprovação, cancelamento.
- [ ] Autocomplete de produto via `erp_ro.vw_produto`.
- [ ] Cálculo de totais no backend.
- [ ] Acordo de verba (CRUD + consumo atômico).
- [ ] Promoções (regras simples).
- [ ] Outbox ERP + processor.
- [ ] Solicitação (CRUD + SLA + triagem).
- [ ] Sugestão de produto.
- [ ] Metas (CRUD + recomputo scheduler).
- [ ] Diário do Comprador.
- [ ] Relatórios operacionais básicos.

**Critério de saída**: ciclo comercial completo rodando — pedido chega
no ERP via outbox.

---

## Fase 5 — Eventos e Treinamentos (3 semanas)

- [ ] Eventos (CRUD + participantes + check-in).
- [ ] Treinamentos (CRUD + inscrição + certificado PDF).
- [ ] Notificações por canal (e-mail; WhatsApp em feature flag).
- [ ] Upload de anexos com validação.

---

## Fase 6 — Scanner e IA (4 semanas)

**Objetivo**: diferencial tecnológico.

- [ ] Módulo de IA estruturado (prompts, logs, caching).
- [ ] Scanner de cartões (upload + OCR via Claude vision + confirmação).
- [ ] Assistente contextual (IaChatDrawer).
- [ ] Caso de uso: Resumo do comprador.
- [ ] Caso de uso: Análise de agenda.
- [ ] Caso de uso: Sugestão de ações.
- [ ] Dashboards de custo e feedback da IA.

**Critério de saída**: representante faz sua primeira visita briefado
por IA.

---

## Fase 7 — Dashboards e Relatórios (3 semanas)

- [ ] Dashboard por perfil (widgets reaproveitáveis).
- [ ] Relatórios gerenciais + executivos.
- [ ] Exportação PDF/Excel com jobs assíncronos.
- [ ] Agendamento de envio automático.

---

## Fase 8 — IA Proativa e Diagnósticos (3 semanas)

- [ ] Alertas noturnos via scheduler.
- [ ] Diagnóstico comercial trimestral.
- [ ] A/B test de prompts (`ia.prompt_template`).
- [ ] Coletor de feedback + métricas de precisão.

---

## Fase 9 — Integrações Ampliadas (paralelo, 4 semanas)

- [ ] WhatsApp Business API (Meta ou provedor) — notificações outbound.
- [ ] E-mail transacional (SendGrid ou SMTP corporativo).
- [ ] Webhook inbound (ERP notifica pedido faturado).
- [ ] Exportação para BI (schema `bi_ro` com views agregadas).

---

## Fase 10 — Hardening e Go-Live (3 semanas)

- [ ] Pentest interno + correções.
- [ ] Revisão de LGPD.
- [ ] DRP testado.
- [ ] Documentação de operação finalizada.
- [ ] Treinamento de equipe.
- [ ] Migração do Base44 conforme [§14](./14-migracao.md).
- [ ] Go-live.

---

## Linha do Tempo (referência)

```
Mês 1 │ Fundação
Mês 2 │ Cadastros
Mês 3 │ Cadastros + Agenda
Mês 4 │ Comercial
Mês 5 │ Comercial + Eventos/Treinamentos
Mês 6 │ IA + Scanner
Mês 7 │ Dashboards + IA Proativa
Mês 8 │ Integrações + Hardening
Mês 9 │ Migração + Go-live
```

---

## Entregas Opcionais v2

- App mobile nativo (React Native/Expo).
- Notificações push.
- Geo-rota otimizada da agenda (Mapbox/Google).
- BI interno embutido (Metabase/Superset embedded).
- MFA obrigatório + SSO corporativo (SAML/OIDC).
- Multi-tenant (mais de uma empresa na mesma instância).
