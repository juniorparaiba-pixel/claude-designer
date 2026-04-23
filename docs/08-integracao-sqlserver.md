# 08. Integração com SQL Server (incluindo ERP)

## Princípio Fundamental

**O sistema novo não altera o schema do ERP.** Toda leitura é feita através
de objetos isolados no schema `erp_ro` (read-only). Toda escrita no ERP é
feita via um ponto único — a *Outbox* — e sincronizada por procedures ou
serviços de integração controlados.

```
┌──────────────────────────────┐     ┌────────────────────────────────┐
│ Backend (Spring Boot)        │     │ SQL Server                     │
│                              │     │                                │
│ ┌──────────────────────────┐ │     │  ┌──────────────────────────┐  │
│ │ ErpReadOnlyRepository    │─┼─────┼─►│ erp_ro.vw_produto        │  │
│ │ (svc_agenda_erp_ro)      │ │     │  │ erp_ro.vw_comprador      │  │
│ │ JdbcTemplate separado    │ │     │  │ erp_ro.vw_faturamento    │  │
│ └──────────────────────────┘ │     │  │ erp_ro.sp_faturamento_mes│  │
│                              │     │  └──────────────────────────┘  │
│ ┌──────────────────────────┐ │     │  ┌──────────────────────────┐  │
│ │ OutboxProcessor          │─┼────►│  │ integracao.outbox_erp    │  │
│ │ (svc_agenda_app)         │ │     │  └──────────────────────────┘  │
│ └──────────────────────────┘ │     │             │                  │
│                              │     │             ▼                  │
│                              │     │  ┌──────────────────────────┐  │
│                              │     │  │ SQL Agent / Service Broker│ │
│                              │     │  │ replica para ERP         │  │
│                              │     │  └──────────────────────────┘  │
└──────────────────────────────┘     └────────────────────────────────┘
```

---

## Schema `erp_ro` — apenas leitura

Contém:

- **Views** que expõem campos necessários, com tipos estabilizados.
- **Stored procedures** para agregações pesadas (ex.: faturamento por
  período).
- **Zero tabelas** — nenhuma escrita.

### Convenções

- Todas as views prefixadas com `vw_`.
- Todos os procs prefixados com `sp_`.
- Nenhum objeto de `erp_ro` faz `JOIN` com schemas do novo sistema.
- DDL do `erp_ro` versionado em `database/erp_ro/` (Flyway com repeatable
  migrations `R__*.sql`).

### Exemplos

```sql
-- Produto (espelha a tabela do ERP com tipos normalizados)
CREATE OR ALTER VIEW erp_ro.vw_produto AS
SELECT
    p.CD_PRODUTO      AS codigo,
    p.DS_PRODUTO      AS descricao,
    p.DS_MARCA        AS marca,
    p.DS_CATEGORIA    AS categoria,
    CAST(p.VL_TABELA  AS decimal(18,4))  AS preco_tabela,
    CAST(p.QT_ESTOQUE AS int)            AS estoque,
    CASE WHEN p.ST_ATIVO = 'S' THEN 1 ELSE 0 END AS ativo
FROM ERP.dbo.PRODUTO p;
GO

-- Comprador (espelho para consultas de referência)
CREATE OR ALTER VIEW erp_ro.vw_comprador AS
SELECT
    c.CD_CLIENTE     AS codigo_erp,
    c.NM_RAZAO       AS razao_social,
    c.NM_FANTASIA    AS nome_fantasia,
    c.NR_CNPJ        AS cnpj,
    c.NM_CIDADE      AS cidade,
    c.DS_UF          AS uf,
    CASE WHEN c.ST_BLOQUEADO = 'S' THEN 'BLOQUEADO' ELSE 'ATIVO' END AS status
FROM ERP.dbo.CLIENTE c;
GO

-- Faturamento por período (proc para evitar JOIN pesado em query ad-hoc)
CREATE OR ALTER PROCEDURE erp_ro.sp_faturamento_mes
    @data_ini date,
    @data_fim date,
    @representante_cd varchar(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        v.CD_REPRESENTANTE AS representante,
        CAST(DATEADD(day, 1-DAY(v.DT_EMISSAO), v.DT_EMISSAO) AS date) AS mes,
        SUM(v.VL_TOTAL) AS valor
    FROM ERP.dbo.VENDA v WITH (READUNCOMMITTED)
    WHERE v.DT_EMISSAO BETWEEN @data_ini AND @data_fim
      AND (@representante_cd IS NULL OR v.CD_REPRESENTANTE = @representante_cd)
      AND v.ST_VENDA = 'F'
    GROUP BY v.CD_REPRESENTANTE, CAST(DATEADD(day, 1-DAY(v.DT_EMISSAO), v.DT_EMISSAO) AS date);
END;
GO
```

> `READUNCOMMITTED` usado apenas em views de consulta *aproximada* para
> relatórios não-transacionais, evitando contenção no ERP. Para dados
> transacionais, usar `READCOMMITTEDLOCK`.

### Permissões

```sql
CREATE LOGIN svc_agenda_erp_ro WITH PASSWORD = '...';
CREATE USER  svc_agenda_erp_ro FOR LOGIN svc_agenda_erp_ro;

GRANT SELECT  ON SCHEMA::erp_ro TO svc_agenda_erp_ro;
GRANT EXECUTE ON SCHEMA::erp_ro TO svc_agenda_erp_ro;
DENY  INSERT, UPDATE, DELETE ON SCHEMA::ERP TO svc_agenda_erp_ro;
```

O usuário **não tem permissão** nem em `dbo` nem em schemas do ERP
diretamente — apenas no wrapper `erp_ro`.

---

## Camada de Integração no Backend

### DataSource dedicado

```java
@Configuration
public class ErpReadOnlyDataSourceConfig {

  @Bean @ConfigurationProperties("app.erp.datasource")
  public DataSource erpDataSource() {
    HikariDataSource ds = (HikariDataSource) DataSourceBuilder.create()
        .type(HikariDataSource.class).build();
    ds.setReadOnly(true);
    ds.setAutoCommit(true);
    ds.setMaximumPoolSize(10);
    ds.setConnectionTimeout(5_000);
    ds.setLeakDetectionThreshold(30_000);
    return ds;
  }

  @Bean("erpJdbc")
  public NamedParameterJdbcTemplate erpJdbc(@Qualifier("erpDataSource") DataSource ds) {
    NamedParameterJdbcTemplate t = new NamedParameterJdbcTemplate(ds);
    t.getJdbcTemplate().setQueryTimeout(10);   // segundos
    return t;
  }
}
```

### Repositório de leitura

```java
@Repository
public class ErpProdutoRepository {

  private final NamedParameterJdbcTemplate jdbc;

  public Optional<ErpProduto> buscarPorCodigo(String codigo) {
    return jdbc.query(
      "SELECT TOP 1 codigo, descricao, marca, categoria, preco_tabela, estoque, ativo " +
      "FROM erp_ro.vw_produto WHERE codigo = :codigo",
      Map.of("codigo", codigo),
      (rs, i) -> new ErpProduto(
        rs.getString("codigo"),
        rs.getString("descricao"),
        rs.getString("marca"),
        rs.getBigDecimal("preco_tabela"),
        rs.getInt("estoque"),
        rs.getBoolean("ativo"))
    ).stream().findFirst();
  }

  public List<ErpFaturamento> faturamentoPorRepresentante(LocalDate ini, LocalDate fim, String repCd) {
    return jdbc.query(
      "EXEC erp_ro.sp_faturamento_mes :ini, :fim, :rep",
      Map.of("ini", ini, "fim", fim, "rep", repCd),
      (rs, i) -> new ErpFaturamento(
        rs.getString("representante"),
        rs.getDate("mes").toLocalDate(),
        rs.getBigDecimal("valor")));
  }
}
```

### Regras

- Toda query do ERP **tem timeout explícito**.
- Queries que possam varrer tabelas enormes **usam procs** com parâmetros.
- Nenhuma query ERP dentro de transação que escreve no schema local.
- Falhas de leitura do ERP **degradam a feature com graça** (mostra aviso
  "Consulta ERP indisponível") em vez de quebrar a tela.
- Cache local opcional (Caffeine) com TTL curto (1-5 min) para catálogos
  estáveis (produto, categoria).

---

## Escrita no ERP — via Outbox

O backend **nunca escreve direto** no ERP. Quando uma ação precisa refletir
lá (ex.: pedido aprovado), o serviço grava em `integracao.outbox_erp` na
mesma transação do pedido. Um processor agenda o envio real, com retry
exponencial e idempotência.

### Fluxo

```
PedidoService.aprovar(id)
  ├─ UPDATE comercial.pedido SET status='APROVADO' ...
  ├─ INSERT integracao.outbox_erp (agregador='Pedido', agregador_id=id,
  │                                tipo='PEDIDO_APROVADO', payload=json)
  └─ COMMIT

OutboxProcessor (@Scheduled fixedDelay=30s):
  ├─ SELECT ... FROM outbox_erp
  │    WHERE status IN ('PENDENTE','ERRO') AND proxima_em <= now()
  │    ORDER BY criado_em LIMIT 100 WITH (READPAST, UPDLOCK, ROWLOCK)
  ├─ Chama handler por tipo (PedidoErpSender.enviar(payload))
  │    - executa erp_ro.sp_pedido_importar (quando disponível)
  │    - OU chama API do ERP
  │    - sucesso → UPDATE status='ENVIADO', processado_em=now()
  │    - erro   → tentativas+1, proxima_em = now() + 2^tentativas min,
  │              status='ERRO' se tentativas >= 10
```

`WITH (READPAST, UPDLOCK, ROWLOCK)` permite múltiplas instâncias do
backend concorrerem sem conflito.

### Idempotência

Toda operação no ERP recebe a `outbox_id` como chave. O handler ERP
(proc ou API) valida se já processou — se sim, retorna sucesso sem
duplicar.

---

## Separação de Transações

```
                  ┌────────────────────────────────┐
TransactionManager│ primaryTx (JTA=não, local)     │
                  │  · seguranca, cadastro,        │
                  │    agenda, comercial, ...      │
                  │  · outbox_erp (mesma TX do     │
                  │    pedido — consistência)      │
                  └────────────────────────────────┘

                  ┌────────────────────────────────┐
TransactionManager│ erpReadOnlyTx (auto-commit)    │
                  │  · somente SELECT / EXEC proc  │
                  │  · read-only pool              │
                  └────────────────────────────────┘
```

Isso elimina a necessidade de XA/2PC (que acrescenta complexidade e risco).

---

## Views e Procedures do Novo Sistema

Dentro dos schemas do novo sistema (não `erp_ro`), **preferir** JPA/Hibernate
para CRUD. Usar views/procs **apenas** quando:

1. Agregações complexas que seriam ineficientes em JPQL.
2. Relatórios com muitos `JOIN`/`PIVOT`.
3. Cálculos de meta/faturamento que combinam dados próprios + `erp_ro`.

Exemplo:

```sql
CREATE OR ALTER VIEW comercial.vw_meta_realizada AS
SELECT
    m.id,
    m.representante_id,
    m.periodo_mes,
    m.valor_meta,
    ISNULL(p.valor_pedidos, 0)     AS realizado_pedidos,
    ISNULL(f.valor_faturado, 0)    AS realizado_faturado
FROM comercial.meta m
OUTER APPLY (
    SELECT SUM(valor_liquido) AS valor_pedidos
    FROM comercial.pedido
    WHERE representante_id = m.representante_id
      AND YEAR(data)*100 + MONTH(data) = m.periodo_mes
      AND status IN ('APROVADO','FATURADO')
) p
OUTER APPLY (
    SELECT SUM(valor) AS valor_faturado
    FROM erp_ro.vw_faturamento f
    -- ...
) f;
```

---

## Estratégia para Evitar Impacto no ERP

| Risco | Mitigação |
|-------|-----------|
| Lock prolongado no ERP | `READUNCOMMITTED` em views de leitura aproximada; procs com timeout |
| Query N+1 no ERP | Batch/IN-list + cache Caffeine de catálogos |
| Pico de carga | Rate limit no `erpJdbc` (max 10 conexões) |
| Alteração de schema no ERP | Views `erp_ro` isolam mudanças; teste automatizado valida assinatura |
| Senha exposta | Usuário `svc_agenda_erp_ro` com permissão mínima; rotação trimestral |

## Monitoramento

- Métricas Micrometer: `erp.query.duration`, `erp.query.errors`,
  `outbox.pending`, `outbox.retry.count`.
- Alertas Prometheus:
  - `outbox_pending > 500 by 10m` → Slack.
  - `erp_query_errors > 10 by 5m` → PagerDuty.
  - `erp_query_duration_p95 > 5s` → warn.
