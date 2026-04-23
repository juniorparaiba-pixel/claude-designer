# 14. Estratégia de Migração do Base44

## Princípios

1. **Operação paralela, não big-bang.** O Base44 continua no ar durante a
   transição. Usuários são migrados por grupos/módulos.
2. **ETL versionado e repetível.** Scripts de migração rodam múltiplas
   vezes em ambiente HML até homologação.
3. **Validação automatizada** comparando totais e amostras.
4. **Rollback sempre possível** em cada fase.

---

## Fases da Migração

### Fase 0 — Inventário e Discovery

- Catalogar *todos* os dados do Base44 por entidade.
- Mapear campos → destino (`agenda.*`, `cadastro.*`, `comercial.*`).
- Identificar lacunas (campos existentes no Base44 sem correspondência).
- Entrevistar key users para validar regras informais (descontos por
  comprador, fluxos não documentados).
- Artefato: `docs/migracao/mapa-campos.md` e planilha de decisões.

### Fase 1 — Extração

- Base44 expõe export JSON/CSV por entidade (via suas APIs ou painel).
- Automatizar exports com tokens rotacionáveis.
- Extrair para área de stage local: `database/migration/stage/`
  (versionada apenas em estrutura, dados em storage privado).

### Fase 2 — Transformação

- Scripts Python ou Java isolados em `database/migration/scripts/`.
- Converter tipos, normalizar, gerar UUIDs, resolver relações.
- Regras típicas:
  - E-mails → lowercase.
  - CPF/CNPJ → formato `000.000.000-00` / `00.000.000/0000-00`.
  - Datas → UTC.
  - Chaves Base44 → guardadas em coluna `origem_ref` (campo auxiliar
    temporário, dropado após go-live final).

### Fase 3 — Carga (Load)

- Em HML: carregar em tabelas de stage `migr.*`, depois `INSERT ... SELECT`
  com `TRY...CATCH` e relatórios de erro.
- Rodar Flyway *antes* da carga para garantir schema.
- Carga incremental baseada em `atualizado_em` do Base44 para migrações
  subsequentes.

### Fase 4 — Validação

- **Contagens**: `count(*)` por entidade, cruzando Base44 × sistema novo
  (tolerância 0 para entidades críticas: usuário, comprador, pedido).
- **Checksums**: SHA-256 de campos críticos (CNPJ, CPF, número do pedido).
- **Amostragem estratificada**: 5% aleatório validado manualmente por
  key user.
- **Relatórios de divergência** gerados automaticamente.
- Critério para avançar: 0 divergências críticas, < 0,1% divergências
  menores.

### Fase 5 — Integração com ERP e Validação Cruzada

- Após carga, validar que referências ao ERP (`codigo_erp`) existem em
  `erp_ro.vw_comprador` / `vw_produto`.
- Órfãos → relatório + correção manual ou criação de registros
  "transitórios".

### Fase 6 — Dry-run Operacional

- Usuários chave operam uma semana em HML com dados reais migrados.
- Coleta de bugs, ajuste de regras, nova carga incremental.

### Fase 7 — Go-live

Estratégia **dark-launch + switch**:

```
T-24h  : freeze no Base44 para alterações estruturais.
T-12h  : carga incremental final.
T-6h   : validação final + smoke tests.
T-0    : redirecionamento DNS para nova aplicação.
         · Base44 permanece em modo read-only por 30 dias.
         · Acesso restrito a admin para consulta histórica.
T+30d  : descomissionar Base44.
T+90d  : remover colunas `origem_ref` do schema.
```

### Fase 8 — Pós-Go-Live

- Monitoramento intensivo por 2 semanas (war room).
- SLA de resposta a incidentes reduzido.
- Coleta estruturada de feedback (forms + entrevistas).
- Backlog de ajustes priorizado.

---

## Integração com SQL Server Atual

O sistema novo usa o SQL Server onde o ERP já reside (ou instância
nova) — ver [§08](./08-integracao-sqlserver.md). A migração aqui se
refere apenas aos **dados do Base44**, não ao ERP (que permanece fonte
de verdade).

### Schema `migr` (temporário)

```sql
CREATE SCHEMA migr;

CREATE TABLE migr.comprador_stage (
    base44_id       varchar(64)  NOT NULL,
    razao_social    nvarchar(250) NULL,
    cnpj            varchar(18)   NULL,
    codigo_erp      varchar(20)   NULL,
    endereco_json   nvarchar(max) NULL,
    carga_em        datetime2(3)  NOT NULL DEFAULT SYSUTCDATETIME(),
    hash_snapshot   varbinary(32) NULL,
    status_migracao varchar(20)   NOT NULL DEFAULT 'PENDENTE',
    erro            nvarchar(max) NULL,
    CONSTRAINT pk_comprador_stage PRIMARY KEY (base44_id)
);
```

Após go-live definitivo, schema `migr` é mantido em backup e removido
ao final do T+90d.

---

## Validação Automatizada

Script `validate.sql` (exemplo) rodado após cada carga:

```sql
-- Totais por entidade
SELECT 'comprador' AS entidade, COUNT(*) AS total FROM cadastro.comprador
UNION ALL
SELECT 'agendamento', COUNT(*) FROM agenda.agendamento
UNION ALL
SELECT 'pedido', COUNT(*) FROM comercial.pedido;

-- Checksum CNPJs
SELECT HASHBYTES('SHA2_256',
       (SELECT STRING_AGG(cnpj, ',') WITHIN GROUP (ORDER BY cnpj)
        FROM cadastro.comprador)) AS hash_cnpj_total;

-- Órfãos ERP
SELECT c.codigo_erp
FROM cadastro.comprador c
LEFT JOIN erp_ro.vw_comprador e ON e.codigo_erp = c.codigo_erp
WHERE e.codigo_erp IS NULL
  AND c.codigo_erp NOT LIKE 'PRO-%';
```

Resultado comparado com export do Base44. Desvio > threshold → bloqueia
o avanço.

---

## Usuários e Senhas

- Senhas do Base44 **não** são migradas (hash próprio, incompatível).
- Cada usuário recebe e-mail de **primeira senha** com token de
  definição (TTL 7 dias).
- Admins criados via seed + envio de link pessoal.

---

## Matriz de Migração por Entidade

| Entidade Base44 | Entidade nova | Estratégia | Aprovador |
|-----------------|---------------|-----------|-----------|
| Usuário | `seguranca.usuario` | Migrar sem senha, reset forçado | RH + TI |
| Representante | `cadastro.representante` | Migração 1:1 | Comercial |
| Comprador | `cadastro.comprador` | Merge com ERP via `codigo_erp` | Comercial |
| Marca | `cadastro.marca` | 1:1 | Comercial |
| Contato | `cadastro.contato` | 1:1 | Comercial |
| Agenda | `agenda.agendamento` | 1:1 (últimos 6 meses) | Comercial |
| Pedido | `comercial.pedido` | Somente os não faturados; faturados via ERP | Financeiro |
| Solicitação | `comercial.solicitacao` | Em aberto + 30 dias resolvidas | Suporte |
| Sugestão | `comercial.sugestao_produto` | Em aberto | Comercial |
| Categoria/Departamento | `cadastro.*` | Deduplicação obrigatória | Comercial |
| Evento | `evento.evento` | 1:1 (futuros + 90 dias passados) | Marketing |
| Treinamento | `evento.treinamento` | idem | RH |
| Diário | `diario.registro_comprador` | Últimos 12 meses | Comercial |
| Notificações | — | Não migrar (efêmero) | — |
| Parâmetros | `config.parametrizacao` | Convertidos manualmente | TI |

---

## Riscos e Mitigações

| Risco | Mitigação |
|-------|-----------|
| Dados inconsistentes no Base44 (campos livres) | Normalização + intervenção manual em estação dedicada |
| Expectativa de paridade funcional | Lista de diferenças comunicada + treinamento |
| Resistência de usuários | Pilotos com power users + champion por equipe |
| Janela de indisponibilidade | Go-live em fim de semana; Base44 read-only como fallback |
| Dependência ERP | Testes de contrato com `erp_ro.vw_*` antes do go-live |
| Recarga incremental divergente | Checksums por entidade após cada carga |

---

## Comunicação e Treinamento

- **T-30d**: anúncio geral + agenda de treinamentos.
- **T-21d**: sessões de treinamento por perfil (3 turmas).
- **T-14d**: ambiente sandbox liberado para prática.
- **T-7d**: FAQ publicado + canal de dúvidas.
- **T-0**: guia rápido (1 página) entregue no login.
- **T+1 a T+14**: war room com suporte estendido.
