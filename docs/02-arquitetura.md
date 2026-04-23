# 02. Arquitetura Completa

## Visão Geral

O sistema segue uma arquitetura **multi-camada, stateless, orientada a
domínio**, com separação rígida entre frontend, backend e persistência.
Comunicação 100% via API REST sobre HTTPS.

## Diagrama Lógico (textual)

```
 ┌───────────────────────────────────────────────────────────────────────┐
 │                              USUÁRIO                                  │
 │           (Representante, Gerente, Admin, Diretoria, Comprador)       │
 └──────────────────────────────┬────────────────────────────────────────┘
                                │ HTTPS
                                ▼
 ┌───────────────────────────────────────────────────────────────────────┐
 │                           NGINX (Reverse Proxy)                       │
 │   · TLS termination  · Rate limiting  · Gzip  · Static frontend       │
 └──────────┬──────────────────────────────────────────┬─────────────────┘
            │ /api/v1/*                                │ /* (SPA)
            ▼                                          ▼
 ┌───────────────────────────────┐        ┌───────────────────────────────┐
 │   BACKEND Spring Boot 3.3     │        │  FRONTEND React + Vite SPA    │
 │   (Java 21 / systemd)         │        │   (build estático servido     │
 │                               │        │    pelo Nginx)                │
 │  ┌─────────────────────────┐  │        │                               │
 │  │ Security (JWT + RBAC)   │  │        │  ├─ Pages/Modules             │
 │  ├─────────────────────────┤  │        │  ├─ Components                │
 │  │ Controller (REST)       │  │        │  ├─ Services (API client)     │
 │  ├─────────────────────────┤  │        │  ├─ Stores (Zustand)          │
 │  │ Service (business)      │  │        │  └─ Query (TanStack)          │
 │  ├─────────────────────────┤  │        └───────────────────────────────┘
 │  │ Domain (entities)       │  │
 │  ├─────────────────────────┤  │
 │  │ Repository (JPA)        │  │
 │  ├─────────────────────────┤  │
 │  │ Integration (ERP)       │  │
 │  ├─────────────────────────┤  │
 │  │ Audit + Observability   │  │
 │  ├─────────────────────────┤  │
 │  │ AI Orchestration        │──┼─────────► Claude API (Anthropic)
 │  └─────────────────────────┘  │
 └──────────────┬────────────────┘
                │ JDBC (TDS 8, TLS)
                ▼
 ┌───────────────────────────────────────────────────────────────────────┐
 │                         SQL SERVER (único)                            │
 │   ┌──────────────┐ ┌───────────────┐ ┌──────────────┐ ┌────────────┐  │
 │   │ seguranca.*  │ │ agenda.*      │ │ comercial.*  │ │ auditoria.*│  │
 │   ├──────────────┤ ├───────────────┤ ├──────────────┤ ├────────────┤  │
 │   │ ia.*         │ │ integracao.*  │ │ erp_ro.*     │ │ config.*   │  │
 │   │              │ │               │ │ (read-only)  │ │            │  │
 │   └──────────────┘ └───────────────┘ └──────┬───────┘ └────────────┘  │
 └──────────────────────────────────────────────┼────────────────────────┘
                                                │ views / procedures
                                                ▼
                                 ┌──────────────────────────────┐
                                 │   ERP (banco legado)         │
                                 │   Acesso somente leitura via │
                                 │   schema erp_ro isolado      │
                                 └──────────────────────────────┘
```

## Camadas do Sistema

### 1. Camada de Apresentação (Frontend)
- SPA React, isolada, se comunica apenas com `/api/v1/*`.
- Nunca executa regra de negócio crítica.
- Nunca recebe PII do ERP além do estritamente necessário.

### 2. Camada de Borda (Nginx)
- Termina TLS (certificados Let's Encrypt).
- Serve o build estático do frontend.
- Faz proxy reverso para o backend Spring Boot (porta interna 8080).
- Aplica rate limiting, gzip, cache de assets.

### 3. Camada de Aplicação (Backend)
Organizada em subcamadas:

| Subcamada | Responsabilidade |
|-----------|------------------|
| `controller` | Expor REST; validar entrada; mapear DTO ↔ domínio |
| `service` | Orquestrar regras de negócio; transações |
| `domain` | Entidades JPA e regras invariantes |
| `repository` | Acesso ao banco via Spring Data / consultas nativas |
| `integration` | Acesso ao ERP (schema `erp_ro`), e-mail, WhatsApp |
| `security` | Autenticação JWT, autorização RBAC/ACL |
| `audit` | Registro automático de auditoria |
| `ai` | Orquestração do assistente (Claude API) |
| `config` | Parametrização, feature flags |

### 4. Camada de Persistência (SQL Server)
- Schemas isolados por domínio (ver [§04](./04-modelagem-banco.md)).
- `erp_ro` contém apenas views/procs de leitura do ERP — nunca tabelas.
- Histórico (`*_hist`) para entidades auditáveis.

### 5. Camada de IA
- Isolada em módulo próprio dentro do backend.
- Recebe *prompt intent* + `context scope` do perfil do usuário.
- Nunca expõe chaves de API ao frontend.
- Todas as chamadas são logadas em `ia.ia_log`.

## Fluxo de Dados (exemplo: criação de pedido)

```
1. Usuário (Representante) preenche formulário no frontend.
2. Frontend envia POST /api/v1/pedidos com JWT no header Authorization.
3. Nginx valida TLS, aplica rate limit, encaminha para backend.
4. SecurityFilter valida JWT, carrega principal + permissões.
5. @PreAuthorize("hasAuthority('PEDIDO_CRIAR')") libera o método.
6. PedidoController valida DTO (Bean Validation) e chama PedidoService.
7. PedidoService:
     - Abre transação.
     - Carrega Representante e Comprador do repositório.
     - Valida regras (limite de desconto, acordo de verba, metas).
     - Consulta erp_ro.vw_produto para validar SKU, preço e estoque.
     - Persiste Pedido + Itens em comercial.pedido / comercial.pedido_item.
     - AuditAspect registra em auditoria.audit_log.
     - Dispara evento de domínio (PedidoCriado) assíncrono.
8. Resposta 201 Created com Location: /api/v1/pedidos/{id}.
9. Frontend atualiza cache (TanStack Query invalidation).
```

## Comunicação Frontend ↔ Backend

- **Protocolo**: HTTPS (TLS 1.2+).
- **Formato**: JSON (UTF-8).
- **Autenticação**: JWT Bearer no header `Authorization`.
- **Versionamento**: prefixo `/api/v1/` — mudanças breaking ⇒ `/api/v2/`.
- **Documentação**: OpenAPI 3.1 (springdoc) em `/api/docs`.
- **Erros**: padrão [RFC 7807](https://www.rfc-editor.org/rfc/rfc7807)
  (`application/problem+json`).
- **Paginação**: `?page=0&size=20&sort=campo,asc` (padrão Spring).
- **Filtros**: querystring tipada; operadores por sufixo (`?nome.ilike=...`).

## Comunicação Backend ↔ SQL Server

- Pool de conexões HikariCP.
- Transações gerenciadas por `@Transactional` (isolamento `READ_COMMITTED`).
- JDBC driver `mssql-jdbc` com `encrypt=true;trustServerCertificate=false`.
- Separação de DataSources:
  - `primaryDataSource` → schemas do novo sistema (leitura/escrita).
  - `erpReadOnlyDataSource` → `erp_ro` (somente leitura, credencial
    restrita).

## Comunicação Backend ↔ IA (Claude API)

- Chamadas via SDK oficial da Anthropic no backend.
- Prompts construídos a partir de **templates versionados** em
  `src/main/resources/ai/prompts/*.md`.
- Sanitização de PII antes do envio quando aplicável.
- Respostas streamadas via SSE para o frontend quando necessário.
- Cache de prompts do Anthropic ativado (prompt caching) para reduzir
  custo.

## Eventos de Domínio

Para desacoplar efeitos colaterais (notificações, cálculo de metas, envio
para ERP), usamos Spring Events síncronos por padrão e `@Async` ou
fila (RabbitMQ futuramente) para operações pesadas.

| Evento | Origem | Consumidores |
|--------|--------|--------------|
| `PedidoCriadoEvent` | `PedidoService.criar` | Notificação, Metas, ERP Outbox |
| `AgendamentoAlteradoEvent` | `AgendamentoService` | Notificação, IA (recomputo) |
| `UsuarioAutenticadoEvent` | `AuthService` | Auditoria de acesso |
| `SolicitacaoAprovadaEvent` | `SolicitacaoService` | Notificação, Pedido |

## Ambientes

| Ambiente | Finalidade | Banco | URL |
|----------|-----------|-------|-----|
| `dev` | Desenvolvimento local | SQL Server em container | `http://localhost:5173` |
| `hml` | Homologação | Instância HML no SQL Server | `https://hml.dominio.com.br` |
| `prd` | Produção | Instância PRD | `https://app.dominio.com.br` |

## Requisitos Não-Funcionais

| RNF | Meta |
|-----|------|
| Disponibilidade | 99,5% |
| Latência P95 API | < 300 ms |
| Throughput | 200 req/s sustentado por instância |
| RPO (backup) | 15 minutos |
| RTO (recuperação) | 1 hora |
| Retenção de logs | 90 dias (auditoria: 5 anos) |
