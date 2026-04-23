# 04. Modelagem do Banco — SQL Server

## Estratégia de Schemas

Todos os objetos são criados em **schemas segregados por responsabilidade**.
Isso permite permissões granulares, backups diferenciados e evita colisão
com o ERP existente.

| Schema | Finalidade | Acesso do backend |
|--------|-----------|-------------------|
| `seguranca` | Usuários, perfis, permissões, sessões | RW |
| `agenda` | Agendamentos, regiões, representantes | RW |
| `comercial` | Pedidos, solicitações, metas, verbas, promoções | RW |
| `cadastro` | Compradores, marcas, contatos, categorias, departamentos | RW |
| `evento` | Eventos, treinamentos, inscrições | RW |
| `auditoria` | Logs de auditoria (particionados por mês) | RW |
| `ia` | Logs de IA, templates de prompt | RW |
| `integracao` | Outbox/inbox ERP, jobs, filas | RW |
| `config` | Parametrizações | RW |
| `erp_ro` | Views e stored procs sobre o ERP | **RO** |

### Usuários SQL dedicados

| Usuário | Permissões |
|---------|-----------|
| `svc_agenda_app` | RW em todos os schemas exceto `erp_ro` (que é RO) |
| `svc_agenda_readonly` | RO em todos (BI, relatórios externos) |
| `svc_agenda_migration` | DDL — usado apenas pelo Flyway |

---

## Convenções

- **Nomes**: snake_case, singular (`comercial.pedido`), inglês somente para
  termos já consagrados na empresa.
- **PKs**: `uniqueidentifier` (UUID v4) gerado na aplicação. Evita contenção
  de sequences e facilita merge entre ambientes.
- **FKs**: sufixo `_id`, `ON DELETE NO ACTION` por padrão.
- **Timestamps**: `datetime2(3)` em UTC.
- **Dinheiro**: `decimal(18,4)` — 4 casas para evitar erros de arredondamento
  em produtos de baixo valor unitário.
- **Booleanos**: `bit NOT NULL DEFAULT 0`.
- **Auditoria**: colunas padrão `criado_em`, `criado_por`, `atualizado_em`,
  `atualizado_por`, `versao` (rowversion/optimistic lock).
- **Soft delete**: coluna `ativo bit NOT NULL DEFAULT 1`.
- **Indexação**: toda FK indexada; índices compostos para consultas
  frequentes (ver seção de índices).

---

## DDL — Seleção Representativa

> O DDL completo vive em `database/migrations/` como scripts Flyway
> (`V001__baseline.sql`, `V002__...`). Aqui um recorte didático.

### Schema `seguranca`

```sql
CREATE SCHEMA seguranca;
GO

CREATE TABLE seguranca.usuario (
    id               uniqueidentifier NOT NULL CONSTRAINT pk_usuario PRIMARY KEY,
    email            varchar(255)     NOT NULL,
    nome_completo    nvarchar(200)    NOT NULL,
    senha_hash       varchar(100)     NULL,
    mfa_secret       varbinary(256)   NULL,
    tipo             varchar(20)      NOT NULL,
    representante_id uniqueidentifier NULL,
    comprador_id     uniqueidentifier NULL,
    ultimo_login_em  datetime2(3)     NULL,
    bloqueado_ate    datetime2(3)     NULL,
    ativo            bit              NOT NULL CONSTRAINT df_usuario_ativo DEFAULT 1,
    criado_em        datetime2(3)     NOT NULL CONSTRAINT df_usuario_ce DEFAULT SYSUTCDATETIME(),
    criado_por       uniqueidentifier NULL,
    atualizado_em    datetime2(3)     NULL,
    atualizado_por   uniqueidentifier NULL,
    versao           rowversion       NOT NULL
);

CREATE UNIQUE INDEX ux_usuario_email ON seguranca.usuario(email) WHERE ativo = 1;
CREATE INDEX ix_usuario_representante ON seguranca.usuario(representante_id);

CREATE TABLE seguranca.perfil_acesso (
    id           uniqueidentifier NOT NULL CONSTRAINT pk_perfil PRIMARY KEY,
    nome         varchar(80)      NOT NULL,
    descricao    nvarchar(400)    NULL,
    sistema      bit              NOT NULL DEFAULT 0,
    criado_em    datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    versao       rowversion       NOT NULL
);
CREATE UNIQUE INDEX ux_perfil_nome ON seguranca.perfil_acesso(nome);

CREATE TABLE seguranca.permissao (
    codigo       varchar(80)      NOT NULL CONSTRAINT pk_permissao PRIMARY KEY,
    descricao    nvarchar(400)    NOT NULL,
    modulo       varchar(40)      NOT NULL
);

CREATE TABLE seguranca.perfil_permissao (
    perfil_id     uniqueidentifier NOT NULL,
    permissao     varchar(80)      NOT NULL,
    CONSTRAINT pk_perfil_permissao PRIMARY KEY (perfil_id, permissao),
    CONSTRAINT fk_pp_perfil    FOREIGN KEY (perfil_id) REFERENCES seguranca.perfil_acesso(id),
    CONSTRAINT fk_pp_permissao FOREIGN KEY (permissao) REFERENCES seguranca.permissao(codigo)
);

CREATE TABLE seguranca.usuario_perfil (
    usuario_id uniqueidentifier NOT NULL,
    perfil_id  uniqueidentifier NOT NULL,
    CONSTRAINT pk_usuario_perfil PRIMARY KEY (usuario_id, perfil_id),
    CONSTRAINT fk_up_usuario FOREIGN KEY (usuario_id) REFERENCES seguranca.usuario(id),
    CONSTRAINT fk_up_perfil  FOREIGN KEY (perfil_id)  REFERENCES seguranca.perfil_acesso(id)
);

CREATE TABLE seguranca.refresh_token (
    id           uniqueidentifier NOT NULL CONSTRAINT pk_refresh PRIMARY KEY,
    usuario_id   uniqueidentifier NOT NULL,
    jti          varchar(64)      NOT NULL,
    emitido_em   datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    expira_em    datetime2(3)     NOT NULL,
    revogado_em  datetime2(3)     NULL,
    ip           varchar(45)      NULL,
    user_agent   nvarchar(400)    NULL,
    CONSTRAINT fk_refresh_usuario FOREIGN KEY (usuario_id) REFERENCES seguranca.usuario(id)
);
CREATE UNIQUE INDEX ux_refresh_jti ON seguranca.refresh_token(jti);
```

### Schema `cadastro`

```sql
CREATE SCHEMA cadastro;
GO

CREATE TABLE cadastro.representante (
    id                 uniqueidentifier NOT NULL CONSTRAINT pk_representante PRIMARY KEY,
    codigo             varchar(20)      NOT NULL,
    nome               nvarchar(200)    NOT NULL,
    cpf                varchar(14)      NOT NULL,
    email              varchar(255)     NULL,
    celular            varchar(20)      NULL,
    regiao_id          uniqueidentifier NULL,
    supervisor_id      uniqueidentifier NULL,
    meta_mensal_padrao decimal(18,4)    NULL,
    data_admissao      date             NULL,
    data_desligamento  date             NULL,
    ativo              bit              NOT NULL DEFAULT 1,
    criado_em          datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    atualizado_em      datetime2(3)     NULL,
    versao             rowversion       NOT NULL,
    CONSTRAINT fk_rep_supervisor FOREIGN KEY (supervisor_id) REFERENCES cadastro.representante(id),
    CONSTRAINT ck_rep_cpf       CHECK (len(cpf) = 14)
);
CREATE UNIQUE INDEX ux_rep_codigo ON cadastro.representante(codigo);
CREATE UNIQUE INDEX ux_rep_cpf    ON cadastro.representante(cpf);

CREATE TABLE cadastro.comprador (
    id               uniqueidentifier NOT NULL CONSTRAINT pk_comprador PRIMARY KEY,
    codigo_erp       varchar(20)      NOT NULL,
    razao_social     nvarchar(250)    NOT NULL,
    nome_fantasia    nvarchar(250)    NULL,
    cnpj             varchar(18)      NOT NULL,
    status           varchar(20)      NOT NULL DEFAULT 'ATIVO',
    categoria_id     uniqueidentifier NULL,
    departamento_id  uniqueidentifier NULL,
    rede             nvarchar(150)    NULL,
    grupo_economico  nvarchar(150)    NULL,
    endereco_json    nvarchar(max)    NULL,
    dados_erp_json   nvarchar(max)    NULL,
    ativo            bit              NOT NULL DEFAULT 1,
    criado_em        datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    atualizado_em    datetime2(3)     NULL,
    versao           rowversion       NOT NULL
);
CREATE UNIQUE INDEX ux_comprador_codigo_erp ON cadastro.comprador(codigo_erp);
CREATE UNIQUE INDEX ux_comprador_cnpj       ON cadastro.comprador(cnpj);
CREATE INDEX ix_comprador_status            ON cadastro.comprador(status) INCLUDE (razao_social, nome_fantasia);

CREATE TABLE cadastro.marca (...);
CREATE TABLE cadastro.contato (...);
CREATE TABLE cadastro.categoria (...);
CREATE TABLE cadastro.departamento (...);
CREATE TABLE cadastro.representante_marca (
    representante_id uniqueidentifier NOT NULL,
    marca_id         uniqueidentifier NOT NULL,
    CONSTRAINT pk_rep_marca PRIMARY KEY (representante_id, marca_id)
);
```

### Schema `agenda`

```sql
CREATE SCHEMA agenda;
GO

CREATE TABLE agenda.agendamento (
    id                uniqueidentifier NOT NULL CONSTRAINT pk_agendamento PRIMARY KEY,
    representante_id  uniqueidentifier NOT NULL,
    comprador_id      uniqueidentifier NULL,
    titulo            nvarchar(200)    NOT NULL,
    descricao         nvarchar(max)    NULL,
    tipo              varchar(20)      NOT NULL,
    inicio            datetime2(3)     NOT NULL,
    fim               datetime2(3)     NOT NULL,
    local             nvarchar(250)    NULL,
    endereco_json     nvarchar(max)    NULL,
    status            varchar(20)      NOT NULL DEFAULT 'AGENDADO',
    rrule             varchar(500)     NULL,
    lembretes_json    nvarchar(1000)   NULL,
    anexos_json       nvarchar(max)    NULL,
    motivo_cancel     nvarchar(500)    NULL,
    ativo             bit              NOT NULL DEFAULT 1,
    criado_em         datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    criado_por        uniqueidentifier NULL,
    atualizado_em     datetime2(3)     NULL,
    atualizado_por    uniqueidentifier NULL,
    versao            rowversion       NOT NULL,
    CONSTRAINT fk_ag_rep       FOREIGN KEY (representante_id) REFERENCES cadastro.representante(id),
    CONSTRAINT fk_ag_comprador FOREIGN KEY (comprador_id)     REFERENCES cadastro.comprador(id),
    CONSTRAINT ck_ag_fim       CHECK (fim > inicio)
);
CREATE INDEX ix_agendamento_rep_periodo ON agenda.agendamento(representante_id, inicio, fim)
    INCLUDE (status, comprador_id)
    WHERE ativo = 1;
CREATE INDEX ix_agendamento_comprador ON agenda.agendamento(comprador_id, inicio);
```

### Schema `comercial`

Tabelas centrais: `pedido`, `pedido_item`, `solicitacao`, `sugestao_produto`,
`meta`, `acordo_verba`, `acao_promocional`, `registro_comprador`.

```sql
CREATE TABLE comercial.pedido (
    id                 uniqueidentifier NOT NULL CONSTRAINT pk_pedido PRIMARY KEY,
    numero             int              NOT NULL,
    ano                smallint         NOT NULL,
    representante_id   uniqueidentifier NOT NULL,
    comprador_id       uniqueidentifier NOT NULL,
    marca_id           uniqueidentifier NOT NULL,
    data               date             NOT NULL,
    previsao_entrega   date             NULL,
    status             varchar(20)      NOT NULL DEFAULT 'RASCUNHO',
    valor_bruto        decimal(18,4)    NOT NULL DEFAULT 0,
    desconto           decimal(18,4)    NOT NULL DEFAULT 0,
    valor_liquido      decimal(18,4)    NOT NULL DEFAULT 0,
    condicao_pagamento varchar(40)      NULL,
    observacoes        nvarchar(max)    NULL,
    acordo_verba_id    uniqueidentifier NULL,
    erp_enviado_em     datetime2(3)     NULL,
    erp_numero         varchar(40)      NULL,
    erp_retorno_json   nvarchar(max)    NULL,
    ativo              bit              NOT NULL DEFAULT 1,
    criado_em          datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    criado_por         uniqueidentifier NULL,
    atualizado_em      datetime2(3)     NULL,
    atualizado_por     uniqueidentifier NULL,
    versao             rowversion       NOT NULL
);
CREATE UNIQUE INDEX ux_pedido_numero_ano ON comercial.pedido(numero, ano);
CREATE INDEX ix_pedido_comprador_data    ON comercial.pedido(comprador_id, data DESC);
CREATE INDEX ix_pedido_rep_data          ON comercial.pedido(representante_id, data DESC);
CREATE INDEX ix_pedido_status            ON comercial.pedido(status) INCLUDE (data, valor_liquido);
```

### Schema `auditoria` (particionado)

```sql
CREATE SCHEMA auditoria;
GO

CREATE PARTITION FUNCTION pf_audit_mes (datetime2(3))
AS RANGE RIGHT FOR VALUES
    ('2026-01-01','2026-02-01','2026-03-01','2026-04-01','2026-05-01',
     '2026-06-01','2026-07-01','2026-08-01','2026-09-01','2026-10-01',
     '2026-11-01','2026-12-01');

CREATE PARTITION SCHEME ps_audit_mes
AS PARTITION pf_audit_mes ALL TO ([PRIMARY]);

CREATE TABLE auditoria.audit_log (
    id           bigint           IDENTITY(1,1) NOT NULL,
    criado_em    datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    usuario_id   uniqueidentifier NULL,
    ip           varchar(45)      NULL,
    user_agent   nvarchar(400)    NULL,
    acao         varchar(20)      NOT NULL,
    entidade     varchar(80)      NULL,
    entidade_id  uniqueidentifier NULL,
    antes_json   nvarchar(max)    NULL,
    depois_json  nvarchar(max)    NULL,
    duracao_ms   int              NULL,
    resultado    varchar(10)      NOT NULL,
    correlation_id varchar(64)    NULL,
    CONSTRAINT pk_audit PRIMARY KEY CLUSTERED (criado_em, id)
        ON ps_audit_mes(criado_em)
);
CREATE INDEX ix_audit_entidade ON auditoria.audit_log(entidade, entidade_id)
    ON ps_audit_mes(criado_em);
CREATE INDEX ix_audit_usuario  ON auditoria.audit_log(usuario_id, criado_em DESC)
    ON ps_audit_mes(criado_em);
```

> Job mensal (SQL Agent) cria automaticamente a partição do próximo mês e
> arquiva partições > 5 anos para *filegroup* frio.

### Schema `ia`

```sql
CREATE SCHEMA ia;
GO

CREATE TABLE ia.prompt_template (
    id           uniqueidentifier NOT NULL PRIMARY KEY,
    caso_uso     varchar(60)      NOT NULL,
    versao       int              NOT NULL,
    conteudo     nvarchar(max)    NOT NULL,
    modelo       varchar(40)      NOT NULL,
    criado_em    datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    ativo        bit              NOT NULL DEFAULT 1,
    CONSTRAINT ux_prompt UNIQUE (caso_uso, versao)
);

CREATE TABLE ia.ia_log (
    id                 uniqueidentifier NOT NULL PRIMARY KEY,
    usuario_id         uniqueidentifier NOT NULL,
    caso_uso           varchar(60)      NOT NULL,
    prompt_template_id uniqueidentifier NULL,
    modelo             varchar(40)      NOT NULL,
    tokens_entrada     int              NULL,
    tokens_saida       int              NULL,
    custo_usd          decimal(12,6)    NULL,
    cache_hit          bit              NOT NULL DEFAULT 0,
    tempo_ms           int              NULL,
    resposta_resumo    nvarchar(4000)   NULL,
    feedback           tinyint          NULL,  -- 0=down, 1=up, NULL=sem
    feedback_texto     nvarchar(1000)   NULL,
    criado_em          datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME()
);
CREATE INDEX ix_ia_log_usuario ON ia.ia_log(usuario_id, criado_em DESC);
CREATE INDEX ix_ia_log_caso    ON ia.ia_log(caso_uso, criado_em DESC);
```

### Schema `integracao` — Outbox/Inbox

```sql
CREATE SCHEMA integracao;
GO

CREATE TABLE integracao.outbox_erp (
    id              uniqueidentifier NOT NULL PRIMARY KEY,
    agregador       varchar(40)      NOT NULL,       -- 'Pedido', 'Comprador'
    agregador_id    uniqueidentifier NOT NULL,
    tipo_evento     varchar(40)      NOT NULL,
    payload_json    nvarchar(max)    NOT NULL,
    status          varchar(20)      NOT NULL DEFAULT 'PENDENTE',
    tentativas      int              NOT NULL DEFAULT 0,
    proxima_em      datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
    ultimo_erro     nvarchar(max)    NULL,
    processado_em   datetime2(3)     NULL,
    criado_em       datetime2(3)     NOT NULL DEFAULT SYSUTCDATETIME()
);
CREATE INDEX ix_outbox_proxima ON integracao.outbox_erp(status, proxima_em)
    WHERE status IN ('PENDENTE','ERRO');
```

---

## Estratégia de Histórico

Toda entidade auditável tem tabela `<entidade>_hist` no mesmo schema.

```sql
CREATE TABLE cadastro.comprador_hist (
    hist_id       bigint IDENTITY(1,1) NOT NULL PRIMARY KEY,
    id            uniqueidentifier     NOT NULL,
    operacao      char(1)              NOT NULL,  -- I, U, D
    alterado_em   datetime2(3)         NOT NULL DEFAULT SYSUTCDATETIME(),
    alterado_por  uniqueidentifier     NULL,
    snapshot_json nvarchar(max)        NOT NULL
);
```

**Duas opções implementadas**:

1. **Temporal Tables** do SQL Server (preferencial) — automatiza histórico,
   consulta com `FOR SYSTEM_TIME AS OF ...`.
2. **Trigger + JSON snapshot** — para tabelas onde temporal não é viável
   (ex.: com `rowversion`).

Para tabelas grandes e críticas (pedido, agendamento), usar **Temporal
Tables**:

```sql
ALTER TABLE comercial.pedido
ADD sys_start datetime2(3) GENERATED ALWAYS AS ROW START HIDDEN
    CONSTRAINT df_pedido_sysstart DEFAULT SYSUTCDATETIME(),
    sys_end datetime2(3) GENERATED ALWAYS AS ROW END HIDDEN
    CONSTRAINT df_pedido_sysend DEFAULT CONVERT(datetime2(3),'9999-12-31 23:59:59.999'),
    PERIOD FOR SYSTEM_TIME (sys_start, sys_end);

ALTER TABLE comercial.pedido
SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = comercial.pedido_history));
```

---

## Índices — Heurísticas

1. Toda FK recebe índice.
2. Consultas listadas como "quente" em [§11](./11-fluxos-operacionais.md)
   têm índice composto (`INCLUDE` nas colunas retornadas).
3. Índices filtrados (`WHERE ativo = 1`) para tabelas soft-deleted grandes.
4. Revisar estatísticas semanalmente (`sp_updatestats`).
5. Monitorar via `sys.dm_db_missing_index_details` — revisão mensal.

---

## Integridade e Validação

- **FKs** com `NO ACTION`; deletes lógicos via `ativo = 0`.
- **CHECK constraints** para enums (`status IN ('ABERTA','EM_ANALISE',...)`).
- **Triggers** evitadas — preferir regras na camada de serviço; quando
  inevitável (histórico), manter triggers *idempotentes* e sem lógica.
- **Isolation level** `READ COMMITTED SNAPSHOT` ativado no banco:
  ```sql
  ALTER DATABASE agenda SET READ_COMMITTED_SNAPSHOT ON;
  ```

---

## Estratégia de Migração de Schema

- Ferramenta: **Flyway** (scripts `V{versao}__{descricao}.sql`).
- Pipeline CI roda `flyway info` em todo PR e `flyway migrate` no deploy HML.
- **Nunca editar migração já aplicada em produção** — sempre criar nova.
- Migrações *destrutivas* exigem script `U{versao}__undo.sql` (documentado).
