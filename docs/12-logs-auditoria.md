# 12. Logs e Auditoria

## Camadas de Observabilidade

```
┌───────────────────────────────────────────────────────────────────┐
│ 1. Log de Aplicação (técnico)  →  arquivos + Loki + Grafana       │
│    Finalidade: debug, operação, incidentes                        │
├───────────────────────────────────────────────────────────────────┤
│ 2. Auditoria de Negócio        →  tabela auditoria.audit_log      │
│    Finalidade: compliance, rastreabilidade, investigação          │
├───────────────────────────────────────────────────────────────────┤
│ 3. Métricas                    →  Micrometer → Prometheus         │
│    Finalidade: SRE, alertas, capacidade                           │
├───────────────────────────────────────────────────────────────────┤
│ 4. Tracing                     →  OpenTelemetry → Tempo/Jaeger    │
│    Finalidade: análise de latência e dependências                 │
└───────────────────────────────────────────────────────────────────┘
```

---

## 1. Log de Aplicação

### Formato JSON estruturado (Logback → Loki)

Todo log em produção é **JSON one-line**, com campos padronizados:

```json
{
  "timestamp": "2026-04-23T18:12:45.123Z",
  "level": "INFO",
  "logger": "br.com.empresa.agenda.comercial.pedido.PedidoService",
  "thread": "http-nio-8080-exec-4",
  "traceId": "b7a2f0c3...",
  "spanId": "4e9c...",
  "correlationId": "req_7f..",
  "userId": "uuid-usuario",
  "module": "comercial",
  "event": "pedido.criado",
  "pedidoId": "uuid-pedido",
  "message": "Pedido criado com sucesso"
}
```

### Níveis

| Nível | Uso |
|-------|-----|
| `TRACE` | Desligado em produção |
| `DEBUG` | Habilitado sob demanda via `/actuator/loggers` |
| `INFO` | Eventos de negócio relevantes (início/fim de operações) |
| `WARN` | Regras de negócio violadas, degradação, fallback acionado |
| `ERROR` | Falha inesperada |

### Regras de Higiene

- **Nunca** logar: senha, hash, JWT, `Authorization`, PII sensível
  (CPF, CNPJ completo, e-mail pessoal quando não necessário).
- Mascarar com `****` via layout/filtro.
- `correlationId` propagado em `X-Correlation-Id` e MDC.
- Stack trace completa apenas em `ERROR`.

### Retenção

- Loki: 90 dias em disco quente, 1 ano em armazenamento frio (compressed).
- Rotação diária, compressão gzip.

---

## 2. Auditoria de Negócio

### Objetivo

Atender LGPD, compliance e investigações. Diferente de logs técnicos:
auditoria é **consultável** pelo negócio, **imutável**, **persistida no banco**.

### O que registrar

| Evento | Entidade | Dados antes | Dados depois |
|--------|----------|-------------|--------------|
| `LOGIN` | Usuario | — | ip, user-agent |
| `LOGIN_FALHA` | Usuario | — | ip, motivo |
| `CREATE` | * | — | snapshot |
| `UPDATE` | * | snapshot | snapshot |
| `DELETE` | * | snapshot | — |
| `READ_SENSITIVE` | * | — | filtro da consulta |
| `EXPORT` | * | — | relatório, formato, filtros |
| `PERMISSAO_NEGADA` | — | — | recurso solicitado |
| `AI_QUERY` | — | — | caso_uso, tokens |
| `PARAM_ALTERADO` | Parametrizacao | antes | depois |

### Como registrar (Aspect automático)

Anotação `@Audited` aplicada em serviços sensíveis:

```java
@Audited(entidade = "Pedido", acao = Audited.Acao.CREATE)
public Pedido criar(PedidoRequest req) { ... }
```

O `AuditAspect` intercepta, captura entrada/saída, calcula `duracao_ms`,
e persiste em `auditoria.audit_log` em transação separada (REQUIRES_NEW)
para garantir que mesmo rollback da operação principal mantenha o
registro de tentativa (quando fizer sentido — configurável).

### Diff de Update

Entidades com `@AuditableEntityListener` capturam `PrePersist`/
`PreUpdate` gerando snapshot JSON. O diff entre antes/depois é
calculado e apenas campos alterados vão ao campo `depois_json`
(economia de espaço em updates grandes).

### Estrutura da Tabela

Particionada por mês (ver [§04](./04-modelagem-banco.md)).

### Consultas Frequentes

Interface `/auditoria` (perfil `AUDITORIA_CONSULTAR`):

- Por usuário + período.
- Por entidade + entidade_id (histórico completo de um registro).
- Por ação + resultado.
- Exportação CSV/PDF.

### Retenção

- 5 anos em tabela quente.
- 10 anos em arquivamento (dump para storage frio S3 ou NFS).
- Limpeza conforme LGPD somente sob solicitação específica.

---

## 3. Métricas

### Exposição

- `/actuator/prometheus` → scraper Prometheus.
- Autenticado via mTLS interno (apenas rede privada).

### Métricas de Negócio

```
agenda_pedido_criado_total{marca,status}
agenda_pedido_valor_total{marca}
agenda_agendamento_criado_total
agenda_solicitacao_aberta_total{tipo}
agenda_ia_chamada_total{caso_uso,cache_hit}
agenda_ia_tokens_total{caso_uso,direcao}
agenda_ia_custo_usd_total{caso_uso}
agenda_outbox_pendente{agregador}
```

### Métricas Técnicas (padrão Micrometer)

- JVM (GC, heap, threads).
- HTTP (`http_server_requests_seconds` por rota, status, método).
- DataSource (`hikaricp_connections_active`, timeout).
- Cache (`cache_gets`, `cache_misses`).

### Alertas (Prometheus Alertmanager → Slack/PagerDuty)

| Alerta | Condição | Severidade |
|--------|----------|-----------|
| `Api5xxHigh` | 5xx > 1% em 5m | warn |
| `ApiLatencyHigh` | P95 > 1s em 10m | warn |
| `DbPoolExhausted` | active/max > 0.9 | crítico |
| `OutboxBacklog` | `outbox_pendente > 500` em 10m | warn |
| `ErpLatencyHigh` | `erp_query_duration_p95 > 5s` | warn |
| `IaCustoDiario` | custo diário > limite | warn |
| `LoginFalhaSpike` | > 20 falhas/min por IP | crítico |
| `RefreshReuseDetected` | >0 em 1 min | crítico |

---

## 4. Tracing

- OpenTelemetry Java Agent anexado ao backend.
- Traces para:
  - HTTP requests.
  - JDBC queries (com SQL sanitizado).
  - Chamadas ERP (span distinto).
  - Chamadas Claude API.
- Export para Tempo ou Jaeger.
- Correlation via `traceId` presente em logs e resposta de erro (RFC 7807).

---

## 5. Monitoramento — Stack Sugerida

| Componente | Ferramenta |
|------------|-----------|
| Métricas | Prometheus |
| Logs | Loki + Promtail |
| Traces | Tempo ou Jaeger |
| Dashboards | Grafana |
| Alertas | Alertmanager → Slack / PagerDuty / E-mail |
| Uptime externo | UptimeRobot ou StatusCake |

Dashboards base a construir:

1. **Visão Executiva** — requisições, erros, latência, usuários ativos.
2. **Negócio** — pedidos criados, aprovados, faturamento, metas.
3. **Integração ERP** — outbox, erros, latência.
4. **IA** — chamadas, tokens, custo, cache hit, feedback.
5. **Segurança** — logins, falhas, lockouts, permissões negadas.
6. **Infra** — CPU, memória, disco, conexões.

---

## 6. Health Checks

- `GET /actuator/health` → público (liveness).
- `GET /actuator/health/readiness` → restrito (Nginx internal).
- Componentes checados: `db`, `erpDb`, `anthropic`, `diskSpace`.
- Nginx faz health check no readiness a cada 10s.

---

## 7. Correlation-Id

- Frontend gera `X-Correlation-Id` (UUID) por requisição.
- Backend adiciona ao MDC e propaga para logs, tracing e respostas de
  erro.
- Suporte ao usuário pede o id no canto da tela (modo dev) ou no toast
  de erro.
