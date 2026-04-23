# Database — SQL Server

Scripts DDL e migrações Flyway. Ver
[`docs/04-modelagem-banco.md`](../docs/04-modelagem-banco.md) e
[`docs/08-integracao-sqlserver.md`](../docs/08-integracao-sqlserver.md).

## Estrutura (planejada)

```
database/
├── migrations/              # Scripts Flyway do novo sistema (V{n}__*.sql)
│   ├── V001__baseline.sql
│   ├── V002__seguranca_core.sql
│   ├── V003__cadastro_core.sql
│   ├── V004__agenda_core.sql
│   ├── V005__comercial_pedido.sql
│   ├── V006__auditoria_particionada.sql
│   ├── V007__ia_log_e_templates.sql
│   ├── V008__integracao_outbox.sql
│   └── ...
├── erp_ro/                  # Views/procs sobre o ERP (Flyway repeatable R__*.sql)
│   ├── R__vw_produto.sql
│   ├── R__vw_comprador.sql
│   ├── R__vw_faturamento.sql
│   └── R__sp_faturamento_mes.sql
├── seed/                    # Seeds de ambiente
│   ├── S001__permissoes_perfis.sql
│   └── S002__parametros_iniciais.sql
├── migration/               # Scripts de migração Base44 → schema novo
│   ├── scripts/
│   └── stage/               # (gitignored)
└── docker-compose.dev.yml   # SQL Server para desenvolvimento local
```

## Convenções

- `V{numero}__{descricao}.sql` — migrações versionadas aplicadas uma vez.
- `R__{descricao}.sql` — repeatable (views, procs) reaplicadas quando mudam.
- `S{numero}__{descricao}.sql` — seeds de dados.
- Uma migração por PR; nunca editar migrations já aplicadas em produção.

## Schemas

- `seguranca` · `cadastro` · `agenda` · `comercial` · `evento`
- `auditoria` · `ia` · `integracao` · `config`
- `erp_ro` (somente leitura, isolamento do ERP)

## Desenvolvimento Local

```bash
docker compose -f docker-compose.dev.yml up -d
# SQL Server em localhost:1433 com sa/Agenda@Dev2026
```
