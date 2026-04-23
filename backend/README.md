# Backend — Java Spring Boot

Implementação backend do sistema. Ver
[`docs/05-backend-estrutura.md`](../docs/05-backend-estrutura.md) para a
especificação completa (estrutura de pastas, camadas, convenções).

## Stack

- Java 21 · Spring Boot 3.3 · Spring Security · Spring Data JPA
- SQL Server (JDBC driver `mssql-jdbc`)
- Flyway para migrações
- JWT (jjwt) + RBAC + ACL por ação
- Anthropic Java SDK para IA
- Micrometer · Prometheus · OpenTelemetry

## Estrutura (planejada)

```
backend/
├── pom.xml                    # parent multi-módulo
├── app/                       # módulo executável
├── core/                      # utilidades e domain base
├── security/                  # JWT + RBAC + Auth
├── audit/                     # auditoria transversal
├── cadastro/                  # representantes, compradores, marcas, contatos, taxonomia
├── agenda/                    # agendamentos, recorrência
├── comercial/                 # pedidos, solicitações, metas, verbas, promoções, diário
├── evento/                    # eventos e treinamentos
├── scanner/                   # scanner de cartões (OCR via IA)
├── notificacao/               # multi-canal (in-app, e-mail, WhatsApp)
├── parametro/                 # parametrizações
├── integracao/                # ERP (read-only + outbox), WhatsApp, webhooks
├── ia/                        # assistente Claude, prompt templates, logs
├── relatorio/                 # exportação PDF/Excel
└── ops/                       # health, feature flags, info
```

## Perfis de Execução

- `dev` — local, SQL Server em container (`docker compose -f ../infra/docker-compose.dev.yml up`).
- `hml` — homologação, banco HML.
- `prd` — produção.

## Comandos

```bash
# Build
mvn -B clean package

# Rodar dev
mvn -pl app spring-boot:run -Dspring-boot.run.profiles=dev

# Testes
mvn test
```

## Próximos Passos de Scaffold

Este diretório está inicialmente vazio. Na Fase 1 do
[roadmap](../docs/15-roadmap.md), popular com o projeto Maven
multi-módulo conforme estrutura acima.
