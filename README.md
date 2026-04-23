# Sistema Corporativo de Agenda e Gestão de Representantes Comerciais

> Redesenho completo de um sistema corporativo para gestão de representantes
> comerciais, agenda, compradores, pedidos, eventos, treinamentos e assistente
> de IA. Construído com arquitetura moderna, backend Java Spring Boot, banco
> SQL Server e frontend React + Vite + Tailwind.

Este repositório contém a **especificação arquitetural completa** e o
**scaffold inicial** do novo sistema. O sistema legado (Base44) é utilizado
apenas como referência funcional — nenhum código, modelo ou padrão do sistema
antigo é reaproveitado.

---

## Stack Oficial

| Camada            | Tecnologia                                                    |
|-------------------|---------------------------------------------------------------|
| Frontend          | React 18, Vite, TailwindCSS, React Router, TanStack Query     |
| Backend           | Java 21, Spring Boot 3.3, Spring Security, Spring Data JPA    |
| Banco de Dados    | Microsoft SQL Server (schemas segregados)                     |
| Autenticação      | JWT (access + refresh) + RBAC + ACL por ação                  |
| IA                | Serviço backend (Claude API) isolado com controle por perfil  |
| Observabilidade   | Micrometer + Prometheus + Loki + Grafana                      |
| Hospedagem        | VPS Linux (HostGator) + Nginx + systemd                       |
| CI/CD             | GitHub Actions + deploy via SSH                               |

---

## Princípios de Arquitetura

1. **Zero acoplamento com o ERP** — o ERP é um sistema externo lido
   exclusivamente via views/procedures em um schema isolado (`erp_ro`).
2. **Frontend nunca acessa o banco** — toda regra de negócio vive no backend.
3. **Schemas SQL Server segregados** por responsabilidade
   (`seguranca`, `agenda`, `comercial`, `auditoria`, `ia`, `integracao`, `erp_ro`).
4. **Auditoria obrigatória** em todas as entidades sensíveis com tabela
   histórico dedicada (`<entidade>_hist`).
5. **IA sempre no backend** — nunca no frontend; prompts montados por
   templates versionados e com controle de PII.
6. **API REST versionada** (`/api/v1/...`) com contratos documentados em
   OpenAPI/Swagger.
7. **Escalabilidade horizontal** — backend stateless, JWT, cache Redis
   opcional, pronto para múltiplas instâncias atrás de Nginx.

---

## Navegação da Documentação

A especificação completa está em [`docs/`](./docs):

| # | Documento | Conteúdo |
|---|-----------|----------|
| 01 | [Visão Geral](./docs/01-visao-geral.md) | Objetivo, público, escopo funcional |
| 02 | [Arquitetura](./docs/02-arquitetura.md) | Diagrama lógico, fluxos, camadas |
| 03 | [Modelagem de Domínio](./docs/03-modelagem-dominio.md) | Entidades, campos, relacionamentos, regras |
| 04 | [Modelagem do Banco](./docs/04-modelagem-banco.md) | Schemas, tabelas, FKs, índices, histórico |
| 05 | [Estrutura do Backend](./docs/05-backend-estrutura.md) | Spring Boot por camadas |
| 06 | [Estrutura do Frontend](./docs/06-frontend-estrutura.md) | React, páginas, componentes, estado |
| 07 | [Segurança e Controle de Acesso](./docs/07-seguranca.md) | JWT, RBAC, ACL, auditoria |
| 08 | [Integração SQL Server](./docs/08-integracao-sqlserver.md) | Views, procedures, leitura do ERP |
| 09 | [Módulo de IA](./docs/09-modulo-ia.md) | Assistente, contexto, segurança |
| 10 | [Mapeamento de Telas](./docs/10-mapeamento-telas.md) | Telas, campos, ações, permissões |
| 11 | [Fluxos Operacionais](./docs/11-fluxos-operacionais.md) | Agenda, pedido, solicitação, eventos |
| 12 | [Logs e Auditoria](./docs/12-logs-auditoria.md) | Estratégia, estrutura, monitoramento |
| 13 | [Hospedagem](./docs/13-hospedagem.md) | VPS, Nginx, systemd, variáveis |
| 14 | [Migração do Base44](./docs/14-migracao.md) | Sair do Base44, validar, go-live |
| 15 | [Roadmap](./docs/15-roadmap.md) | Fases de implementação |
| 16 | [Backlog Inicial](./docs/16-backlog.md) | Funcionalidades priorizadas |
| 17 | [Padrões e Boas Práticas](./docs/17-padroes-boas-praticas.md) | Código, segurança, performance |

---

## Estrutura do Repositório

```
claude-designer/
├── README.md                       # Este arquivo
├── docs/                           # Especificação arquitetural (17 documentos)
├── backend/                        # Java Spring Boot (scaffold inicial)
│   └── README.md
├── frontend/                       # React + Vite + Tailwind (scaffold inicial)
│   └── README.md
├── database/                       # Scripts DDL SQL Server e migrações Flyway
│   └── README.md
└── infra/                          # Nginx, systemd, deploy, CI/CD
    └── README.md
```

---

## Como Ler Esta Documentação

- Se você é **arquiteto/tech lead**: comece em
  [`02-arquitetura`](./docs/02-arquitetura.md),
  [`04-modelagem-banco`](./docs/04-modelagem-banco.md) e
  [`07-seguranca`](./docs/07-seguranca.md).
- Se você é **backend**: [`05-backend-estrutura`](./docs/05-backend-estrutura.md)
  e [`08-integracao-sqlserver`](./docs/08-integracao-sqlserver.md).
- Se você é **frontend**: [`06-frontend-estrutura`](./docs/06-frontend-estrutura.md)
  e [`10-mapeamento-telas`](./docs/10-mapeamento-telas.md).
- Se você é **PO/PM**: [`01-visao-geral`](./docs/01-visao-geral.md),
  [`15-roadmap`](./docs/15-roadmap.md),
  [`16-backlog`](./docs/16-backlog.md).
- Se você é **DevOps**: [`13-hospedagem`](./docs/13-hospedagem.md) e
  [`14-migracao`](./docs/14-migracao.md).
