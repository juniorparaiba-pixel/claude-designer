# 17. Padrões e Boas Práticas

## 1. Código

### Princípios

- **Clean Code** aplicado — nomes claros, funções pequenas, única
  responsabilidade.
- **SOLID** como guia, não dogma.
- **Imutabilidade por padrão** — `final`, `record`, coleções imutáveis.
- **Fail fast** — validar entrada no limite do sistema (controller),
  não no meio do fluxo.
- **Zero comentário óbvio** — código autoexplicativo. Comentários
  apenas para *porquê* não trivial.

### Backend Java

- Pacote raiz `br.com.empresa.agenda`.
- Um conceito por classe; classes > 400 linhas acendem alerta.
- Métodos > 30 linhas → refatorar.
- `@Transactional` explícito (`readOnly = true` em consultas).
- Nunca retornar entidades JPA da controller — sempre DTO.
- Repositório: métodos nomeados descritivamente (`findAtivosPorRegiao`).
- `OffsetDateTime` ou `Instant` para timestamps em APIs; `LocalDate`
  para data pura.
- `BigDecimal` para dinheiro; nunca `double`.
- `Optional` apenas em retorno de repositório/serviço, nunca em
  parâmetros ou campos.
- Exceções de negócio estendem `BusinessException`.
- Logs com `SLF4J`; sempre com MDC `correlationId`.
- Checkstyle + SpotBugs + ErrorProne no build.

### Frontend TS/React

- Pacote `@/` → `src/`.
- Componente funcional + hooks; sem classes.
- `Props` tipadas (evitar `any`); habilitar `strict` no TS.
- Lógica complexa → custom hook.
- Formulário → `react-hook-form` + `zod`.
- Nunca derivar estado do servidor em `useState`; deixar TanStack Query.
- ESLint + Prettier + TypeScript strict.
- Tests com Vitest + Testing Library; MSW para mocks.

### Nomes

- Entidades: substantivo singular (`Pedido`, `Comprador`).
- Services: `*Service`.
- Repositórios: `*Repository`.
- Controllers: `*Controller`.
- DTO: `*Request`, `*Response`.
- Eventos: passado (`PedidoCriado`, `AgendamentoAlterado`).
- Enum: `UPPER_SNAKE_CASE`.

### Git

- Branch: `feature/<ticket>-descricao`, `fix/<ticket>-...`,
  `chore/...`, `docs/...`.
- Commits: Conventional Commits (`feat:`, `fix:`, `refactor:`, `docs:`,
  `test:`, `chore:`).
- PR obrigatório; squash merge por padrão.
- Checklist do PR: testes, docs, screenshots (UI), impacto em perms.

### Revisão de Código

- Foco em: correção, segurança, manutenibilidade, performance,
  clareza.
- Evitar bikeshedding (estilo cabe ao linter).
- Bloquear quando: código inseguro, teste ausente em regra crítica,
  permissão ausente, breaking change sem aviso.

---

## 2. Segurança

- **Secure by default**. Toda rota autenticada salvo lista explícita.
- **Menos é mais** — não expor campos desnecessários em DTO.
- **Validar tudo** que vem do cliente (`@Valid` + lógica de negócio).
- **Logs sem PII**.
- **Dependências** atualizadas — renovate/dependabot + Snyk.
- **Secrets** fora do repositório — `.env` em `.gitignore`.
- **Pentest** interno a cada 6 meses + antes do go-live.
- **OWASP Top 10** revisado por categoria:
  - Injeção → JPA parametrizado + JdbcTemplate com binds.
  - Autenticação quebrada → políticas de senha + lockout + MFA.
  - Exposição de dados → TLS + TDE + mascaramento em logs.
  - XML External Entities → JSON only.
  - Controle de acesso quebrado → RBAC + escopo + `@PreAuthorize`.
  - Misconfig → baselines automatizados.
  - XSS → React escape + CSP.
  - Desserialização insegura → Jackson com `FAIL_ON_UNKNOWN_PROPERTIES`.
  - Componentes vulneráveis → SCA.
  - Logs/monitoramento → auditoria completa.

---

## 3. Performance

### Backend

- **Queries** com índices adequados; revisar `EXPLAIN` das quentes.
- **Paginação** sempre em listagens (padrão 20).
- **Projeções** (DTO direto do JPQL) em telas com muitos registros.
- **N+1** combatido com `@EntityGraph` ou `JOIN FETCH` (com cuidado).
- **Cache** selectivo: catálogos ERP (Caffeine TTL 3 min), prompts IA.
- **Async/@Scheduled** para tarefas longas; nunca bloquear o thread HTTP.
- **Transações curtas**; leitura pesada fora de TX escrita.
- **Batch insert**: `hibernate.jdbc.batch_size = 50`, `order_inserts`.

### Frontend

- **Code splitting** por rota.
- **Lazy loading** de módulos pesados (calendário, gráficos).
- **Memoização** baseada em profiling, não preventiva.
- **Requisições** agrupadas via TanStack Query; staleTime configurado.
- **Imagens** em WebP/AVIF; lazy loading nativo.
- **Bundle budget**: < 250 KB gzip por rota; CI falha se exceder.
- **Evitar re-renders** grandes: `React.memo` + `useMemo` onde mensurado.

### Banco

- **Estatísticas** atualizadas semanalmente.
- **Índices ausentes** monitorados em `sys.dm_db_missing_index_details`.
- **Fragmentação** revisada mensalmente.
- **Parameter sniffing**: usar `OPTION (RECOMPILE)` apenas como último
  recurso; preferir hints específicos.
- **Tempo limite** em queries ERP (10 s hard cap).

---

## 4. Manutenção

- **Documentação próxima ao código** — README por módulo.
- **Docs arquiteturais** (este repositório) versionadas e obrigatórias
  em PRs que alterem contratos.
- **ADRs** (Architecture Decision Records) em `docs/adr/NNNN-...md` para
  decisões de impacto.
- **Dependências** atualizadas trimestralmente em janela dedicada.
- **Dead code** removido agressivamente; nada de "pode ser útil um dia".
- **Feature flags** com *owner* e *expiração*; flags vivas > 6 meses
  sem uso são revisadas.
- **Data hygiene** — job mensal de verificação de integridade.

---

## 5. Escalabilidade

### Ponto de Partida

- Backend **stateless** (JWT, sem sessões).
- Banco **relacional forte** (SQL Server).
- Observabilidade desde o dia 1.

### Ponto de Inflexão (quando escalar)

- **HTTP 95th > 1s sustentado** → profiling + índice + cache.
- **DB CPU > 70%** sustentado → read replicas ou sharding lógico.
- **Thread pool esgotado** → async + filas.
- **Tráfego > capacidade** → mais instâncias + balanceador.

### Padrões Já Instalados

- **Outbox Pattern** (ERP) → idempotência e desacoplamento.
- **Event-driven interno** (Spring Events) → evoluir para RabbitMQ/Kafka
  quando necessário, trocando o publisher.
- **Pool de conexões** distintos por responsabilidade.
- **Migrações versionadas** (Flyway) → deploy previsível.

---

## 6. Testes

### Backend

- **Unit**: serviços com regras complexas (100% branches em regras
  críticas — cálculo de pedido, desconto, verba, conflito de agenda).
- **Integração**: repositórios com Testcontainers SQL Server;
  controladores com `@SpringBootTest` + `MockMvc`.
- **Contrato**: consumer-driven tests com o ERP (`erp_ro.vw_*`).
- **Segurança**: testes explícitos de autorização (`@WithMockUser` +
  falhas esperadas).
- **E2E**: Playwright rodando HML a cada deploy.

### Frontend

- **Unit**: utilitários e hooks puros.
- **Componente**: React Testing Library nos de maior lógica.
- **E2E**: Playwright cobrindo fluxos críticos (login, criação de
  pedido, uso da IA).
- **Acessibilidade**: axe-core no CI das páginas principais.

### Meta de Cobertura

| Escopo | Meta |
|--------|------|
| Regras de negócio críticas (service/comercial, agenda, segurança) | 100% branches |
| Backend geral | ≥ 70% linhas |
| Frontend utilitários | ≥ 80% |
| Frontend componentes | smoke + fluxos críticos |

---

## 7. Documentação

- **OpenAPI** para cada endpoint, atualizada automaticamente.
- **README** por módulo com propósito, diagramas e exemplos.
- **ADR** para decisões arquiteturais.
- **Manual do Usuário** (Notion/GitBook) atualizado a cada release.
- **Runbook Operacional** com:
  - Como reiniciar serviços.
  - Como investigar erro 5xx.
  - Como rotacionar secrets.
  - Como rodar carga manual.
  - Como fazer rollback.

---

## 8. Ética de Dados e IA

- Respostas da IA **são sugestões**, não decisões — sempre com humano
  no loop em operações sensíveis.
- **Nunca** enviar dados sensíveis além do necessário ao modelo.
- **Consentimento** e opt-out respeitados.
- **Viés**: revisão trimestral de respostas por amostragem.
- **Transparência**: usuário vê indicador "Gerado por IA" e pode abrir
  o contexto enviado (perfil `IA_EXPORTAR_CONTEXTO`).

---

## 9. Política de Model Upgrade

- Atualizações de modelo da Anthropic aplicadas em HML por 2 semanas
  com A/B test (prompt versão antiga vs. nova).
- Critério para promover: custo por consulta não aumenta > 20% *e*
  feedback médio (thumbs up%) não cai > 5 p.p.
- Default hoje: `claude-sonnet-4-6`. Upgrades futuros revisados
  explicitamente.

---

## 10. Checklist de Release

Antes de cada deploy para produção:

- [ ] CI verde em `main`.
- [ ] Migrações Flyway sem pendências destrutivas não aprovadas.
- [ ] Smoke tests E2E passando em HML.
- [ ] Métricas de HML normais (erros, latência).
- [ ] Aprovação do PO registrada.
- [ ] Comunicação no canal de ops.
- [ ] Janela de deploy dentro do acordado.
- [ ] Rollback plan documentado para a release.
