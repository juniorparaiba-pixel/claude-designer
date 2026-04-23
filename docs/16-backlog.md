# 16. Backlog Inicial

Lista priorizada de funcionalidades. Cada item é uma **Epic** que será
desdobrada em histórias concretas pelo time. Prioridade: **P0** (deve
estar no MVP), **P1** (importante v1), **P2** (v1 se possível ou v1.1),
**P3** (v2+).

---

## P0 — Fundação / MVP

1. **Autenticação JWT + refresh** — login, logout, refresh, reset de senha.
2. **Catálogo de permissões + perfis seed**.
3. **CRUD de usuários** (com atribuição de perfis).
4. **CRUD de perfis e permissões**.
5. **Auditoria automática** via `@Audited`.
6. **Layout autenticado** (sidebar, topbar, busca global, notificações).
7. **Dashboard vazio configurável por perfil**.
8. **CRUD de Representantes**.
9. **CRUD de Compradores** + sync diária com `erp_ro.vw_comprador`.
10. **CRUD de Marcas** (com política de desconto).
11. **CRUD de Contatos**.
12. **CRUD de Categorias/Departamentos**.
13. **Parametrização global e por escopo**.
14. **Agendamento** — criar/editar/cancelar com detecção de conflito.
15. **Agenda visual** (FullCalendar) com filtros por representante/tipo.
16. **Pedido** — criação + itens + cálculo + envio.
17. **Aprovação/cancelamento de pedido** por gerente.
18. **Outbox ERP** — envio assíncrono com retry.
19. **Solicitação** — criação, triagem, evolução, SLA.
20. **Relatórios operacionais básicos** (pedidos por status, agenda).

---

## P1 — Importante v1

21. **Diário do Comprador** — registros contínuos.
22. **Metas** — CRUD e recomputo automático.
23. **Acordo de Verba** com consumo atômico.
24. **Sugestão de Produto** — fluxo completo.
25. **Eventos** — CRUD + participantes + check-in.
26. **Treinamentos** — CRUD + inscrição + certificado PDF.
27. **Notificações multi-canal** (in-app + e-mail).
28. **Scanner de Cartões** (OCR via Claude vision).
29. **Assistente IA contextual** (drawer com casos de uso básicos).
30. **Exportação PDF/Excel** em relatórios.
31. **Logs de auditoria consultáveis** por admin.
32. **Dashboards gerenciais** com widgets dinâmicos.

---

## P2 — Diferenciais v1 / v1.1

33. **Diagnóstico Comercial via IA** (Claude Opus para diretoria).
34. **Alertas proativos via scheduler**.
35. **Promoções comerciais** com regras.
36. **Feature flags** administráveis.
37. **Políticas de senha** configuráveis + MFA opcional.
38. **Exportação para BI** (schema `bi_ro`).
39. **Agendamento com recorrência RRULE**.
40. **Webhooks inbound do ERP** (pedido faturado).
41. **Notificações WhatsApp** (feature flag).
42. **Relatórios executivos** com comparativos período a período.

---

## P3 — Pós v1

43. **App mobile** (React Native) com offline-first.
44. **SSO corporativo** (SAML/OIDC).
45. **Multi-tenant**.
46. **Roteirização geográfica** da agenda.
47. **BI embutido** (Metabase iframe autenticado).
48. **Gravação e transcrição de reuniões** (ligando à IA).
49. **Módulo de comissionamento**.
50. **Marketplace interno** de marcas representadas.

---

## Classificação por Módulo

| Módulo | P0 | P1 | P2 |
|--------|----|----|----|
| Autenticação/Segurança | 1,2,5 | 31 | 37 |
| Cadastros | 3,4,8,9,10,11,12 | — | — |
| Agenda | 14,15 | — | 39 |
| Comercial | 16,17,18,19 | 21,22,23,24 | 35,40,42 |
| Eventos/Treinamentos | — | 25,26 | — |
| IA/Scanner | — | 28,29 | 33,34 |
| Relatórios/Dashboards | 20 | 30,32 | 38,42 |
| Parametrização | 13 | — | 36 |
| UX Base | 6,7 | — | — |
| Observabilidade | — | 27 | — |

---

## Definição de "Pronto" (DoD)

Para qualquer item entrar em produção:

- Código revisado (mínimo 1 reviewer).
- Testes (unit + integração) passando; cobertura de regras críticas 100%.
- Auditoria configurada.
- Permissões aplicadas.
- Logs estruturados + métricas adicionadas.
- Documentação OpenAPI atualizada.
- Manual do usuário atualizado (se impacto em tela).
- Deploy HML homologado por PO.
- Observabilidade validada (dashboard mostra dados da feature).
