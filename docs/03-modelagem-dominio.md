# 03. Modelagem de Domínio

Esta seção descreve cada entidade do domínio de negócio, seus campos
principais, relacionamentos e regras invariantes. A modelagem física
(tabelas, índices, FKs) está em [§04](./04-modelagem-banco.md).

> **Convenção**: toda entidade de negócio persistida herda de `BaseEntity`
> (id UUID, `criado_em`, `criado_por`, `atualizado_em`, `atualizado_por`,
> `versao` para optimistic locking). Entidades auditáveis adicionalmente
> recebem `ativo` (soft delete) e possuem tabela histórico.

---

## 1. Usuario

**Descrição.** Representa qualquer pessoa que se autentica no sistema.

| Campo | Tipo | Observações |
|-------|------|-------------|
| id | UUID | PK |
| email | string | Único, lowercase, usado como login |
| nome_completo | string | Obrigatório |
| senha_hash | string | BCrypt 12 rounds |
| mfa_secret | string? | TOTP (v2) |
| tipo | enum | `REPRESENTANTE`, `GERENTE`, `ADMIN`, `COMPRADOR`, `SISTEMA` |
| representante_id | UUID? | FK para Representante (quando aplicável) |
| comprador_id | UUID? | FK para Comprador (quando aplicável) |
| ultimo_login_em | timestamp? | Atualizado em cada login |
| bloqueado_ate | timestamp? | Política de tentativas |
| ativo | boolean | Soft delete |

**Relacionamentos.** N:M com `PerfilAcesso`; 1:N com `AuditLog`.

**Regras.**
- `email` normalizado em lowercase antes de salvar.
- Senha obrigatória apenas para tipos não `SISTEMA`.
- Um usuário `REPRESENTANTE` *deve* ter `representante_id`.
- Desbloqueio automático após `bloqueado_ate` vencido.
- **Auditável.**

---

## 2. PerfilAcesso

**Descrição.** Conjunto nomeado de permissões (RBAC).

| Campo | Tipo | Observações |
|-------|------|-------------|
| id | UUID | PK |
| nome | string | Único (ex.: `REPRESENTANTE_PADRAO`) |
| descricao | string | Humano |
| permissoes | set<string> | Ex.: `PEDIDO_CRIAR`, `AGENDA_EDITAR_OUTROS` |
| sistema | boolean | Perfis nativos (não deletáveis) |

**Relacionamentos.** N:M com `Usuario`.
**Auditável.**

---

## 3. Representante

**Descrição.** Pessoa física que atua em campo representando marcas.

| Campo | Tipo |
|-------|------|
| id, codigo, nome, cpf, rg, celular, email |
| endereco (embedded) |
| regiao_id (FK `agenda.regiao`) |
| marcas (N:M com `Marca`) |
| supervisor_id (FK `Representante` — gerente) |
| data_admissao, data_desligamento |
| meta_mensal_padrao (decimal) |
| ativo |

**Regras.**
- CPF único e validado (dígitos).
- Não pode ser seu próprio supervisor.
- Desligamento marca todos os agendamentos futuros como `PENDENTE_REALOCACAO`.
- **Auditável.**

---

## 4. Comprador

**Descrição.** Cliente B2B (pessoa jurídica com PF como contato principal).

| Campo | Tipo |
|-------|------|
| id, codigo_erp, razao_social, nome_fantasia, cnpj |
| inscricao_estadual, regime_tributario |
| endereco (embedded) |
| categoria_id, departamento_id |
| contato_principal_id (FK `Contato`) |
| rede, grupo_economico |
| status (enum: `ATIVO`, `INATIVO`, `PROSPECT`, `BLOQUEADO`) |
| dados_erp (JSON espelho) |

**Regras.**
- `codigo_erp` único e imutável — chave de correlação com ERP.
- `cnpj` validado (mod 11).
- Alteração de `status` para `BLOQUEADO` impede criação de pedidos.
- **Auditável.**

---

## 5. Marca

**Descrição.** Marca representada (ex.: catálogo de fornecedores).

| Campo | Tipo |
|-------|------|
| id, codigo, nome, descricao |
| departamento_id, categoria_id |
| politica_desconto_max (decimal) |
| logo_url |
| ativo |

**Regras.** Desconto de pedido não pode exceder `politica_desconto_max`.

---

## 6. Contato

**Descrição.** Pessoa de contato (pode ou não estar ligada a Comprador).

| Campo | Tipo |
|-------|------|
| id, nome, cargo, email, celular, telefone |
| comprador_id? |
| origem (enum: `MANUAL`, `SCANNER_CARTAO`, `IMPORTACAO`) |
| cartao_url? (imagem original do scanner) |
| tags (array) |

**Auditável.** OCR confiança armazenada para reabertura.

---

## 7. Agendamento

**Descrição.** Compromisso na agenda de um representante.

| Campo | Tipo |
|-------|------|
| id, representante_id, comprador_id? |
| titulo, descricao |
| tipo (enum: `VISITA`, `REUNIAO`, `EVENTO`, `TREINAMENTO`, `BLOQUEIO`) |
| inicio, fim (timestamps com timezone) |
| local, endereco |
| status (enum: `AGENDADO`, `CONFIRMADO`, `REALIZADO`, `CANCELADO`, `NAO_COMPARECEU`) |
| recorrencia (RRULE iCal) |
| lembretes (array) |
| anexos (array de URLs) |

**Regras.**
- `fim > inicio`.
- Conflito de horário bloqueado, salvo perfil com `AGENDA_SOBREPOR`.
- Cancelamento exige motivo.
- `REALIZADO` libera criação de `RegistroComprador` automático.
- **Auditável.**

---

## 8. Pedido

**Descrição.** Pedido comercial criado pelo representante para um comprador.

| Campo | Tipo |
|-------|------|
| id, numero (sequencial por ano) |
| representante_id, comprador_id, marca_id |
| data, previsao_entrega |
| status (enum: `RASCUNHO`, `ENVIADO`, `APROVADO`, `REJEITADO`, `FATURADO`, `CANCELADO`) |
| valor_bruto, desconto, valor_liquido |
| condicao_pagamento, observacoes |
| acordo_verba_id? |
| itens: coleção de `PedidoItem` |
| integracao_erp (embedded: `enviado_em`, `numero_erp`, `retorno_erp`) |

**PedidoItem**:
`id, pedido_id, produto_codigo_erp, descricao, quantidade, preco_unitario,
desconto_item, valor_total`.

**Regras.**
- Total calculado no backend — nunca confiar no frontend.
- Desconto do item ≤ `marca.politica_desconto_max`.
- Envio para ERP idempotente (chave `pedido.id`).
- `APROVADO` trava edição.
- **Auditável** (toda transição de status).

---

## 9. Solicitacao

**Descrição.** Pedido genérico feito por representante ou comprador (troca,
amostra, suporte, devolução, cadastro novo produto etc.).

| Campo | Tipo |
|-------|------|
| id, numero, tipo, prioridade |
| origem_usuario_id, comprador_id? |
| titulo, descricao |
| anexos |
| status (enum: `ABERTA`, `EM_ANALISE`, `APROVADA`, `REJEITADA`, `CONCLUIDA`) |
| responsavel_id, sla_previsto |
| historico (coleção `SolicitacaoEvento`) |

**Auditável.** SLA monitorado por scheduler.

---

## 10. SugestaoProduto

**Descrição.** Representante sugere a inclusão de novo produto no portfólio
da marca.

| Campo | Tipo |
|-------|------|
| id, representante_id, marca_id |
| descricao, categoria_id, preco_estimado |
| justificativa, concorrente |
| anexos, status (enum: `ABERTA`, `EM_ANALISE`, `APROVADA`, `REJEITADA`) |
| parecer_tecnico |

---

## 11. Categoria / Departamento

**Descrição.** Taxonomia comercial hierárquica.

- `Categoria`: `id, nome, departamento_id, codigo_erp?`.
- `Departamento`: `id, nome, codigo_erp?`.

**Auditáveis** (baixo volume de mudança).

---

## 12. Evento

**Descrição.** Feira, convenção ou evento promocional.

| Campo | Tipo |
|-------|------|
| id, nome, tipo, local, cidade, uf |
| inicio, fim, publico_alvo |
| custo_estimado, custo_real |
| status (enum: `PLANEJADO`, `CONFIRMADO`, `EM_ANDAMENTO`, `CONCLUIDO`, `CANCELADO`) |
| participantes: coleção de `EventoParticipante` |

---

## 13. Treinamento

| Campo | Tipo |
|-------|------|
| id, titulo, descricao, carga_horaria |
| modalidade (enum: `PRESENCIAL`, `ONLINE`, `HIBRIDO`) |
| inicio, fim, instrutor |
| vagas_max |
| inscricoes: coleção `TreinamentoInscricao` (status, nota, certificado_url) |

**Regras.** Inscrições travadas após início; certificado gerado ao
`CONCLUIDO`.

---

## 14. RegistroComprador (Diário do Comprador)

**Descrição.** Entrada livre no histórico de relacionamento com o comprador.

| Campo | Tipo |
|-------|------|
| id, comprador_id, representante_id |
| data, tipo (enum: `VISITA`, `LIGACAO`, `EMAIL`, `WHATSAPP`, `NOTA`) |
| sentimento (enum: `POSITIVO`, `NEUTRO`, `NEGATIVO`) |
| resumo, detalhes, anexos |
| agendamento_id? (origem) |

**Uso.** Base de contexto para o Assistente de IA (texto agregado por
comprador, com filtros de permissão).

---

## 15. Notificacao

| Campo | Tipo |
|-------|------|
| id, usuario_id, canal (enum: `IN_APP`, `EMAIL`, `WHATSAPP`) |
| titulo, mensagem, link |
| lida, lida_em |
| criado_em, expirada_em |

---

## 16. Parametrizacao

**Descrição.** Chave-valor global ou por escopo (usuário, representante,
empresa).

| Campo | Tipo |
|-------|------|
| id, chave, valor (JSON), escopo, escopo_id? |
| tipo_dado (string, number, boolean, json) |
| descricao, editavel |

**Regra.** Auditável; uso via `ParametroService.get(chave, escopo)`.

---

## 17. AuditLog

| Campo | Tipo |
|-------|------|
| id, usuario_id, ip, user_agent |
| acao (enum: `LOGIN`, `CREATE`, `UPDATE`, `DELETE`, `READ_SENSITIVE`, `EXPORT`, `AI_QUERY`) |
| entidade, entidade_id |
| antes (JSON), depois (JSON) |
| duracao_ms, resultado (enum: `SUCESSO`, `ERRO`, `NEGADO`) |
| criado_em |

**Regra.** Tabela particionada por mês em SQL Server.

---

## 18. IA_Log

| Campo | Tipo |
|-------|------|
| id, usuario_id, perfil_id |
| caso_uso (enum: `AGENDA_ANALISE`, `DIAGNOSTICO_COMERCIAL`, `SUGESTAO_ACAO`, `ALERTA`, `RESUMO_COMPRADOR`) |
| prompt_template_versao |
| tokens_entrada, tokens_saida, custo_estimado |
| resposta_resumo (primeiros 4k) |
| tempo_ms, modelo, cache_hit |
| feedback (thumb up/down + comentário) |

---

## 19. Meta

| Campo | Tipo |
|-------|------|
| id, representante_id, marca_id?, categoria_id? |
| periodo (mes/ano) |
| valor_meta (decimal), valor_realizado |
| indicador (enum: `FATURAMENTO`, `POSITIVACOES`, `MIX_PRODUTO`, `VISITAS`) |

**Recalculada** via scheduler a partir de `Pedido` e `erp_ro.vw_faturamento`.

---

## 20. AcordoVerba

**Descrição.** Verba negociada com comprador, consumida em pedidos.

| Campo | Tipo |
|-------|------|
| id, comprador_id, marca_id, periodo |
| valor_total, valor_consumido, valor_disponivel (derivado) |
| condicoes (texto estruturado) |
| status (enum: `VIGENTE`, `ESGOTADO`, `ENCERRADO`) |

**Auditável.** Consumo atômico (update com lock otimista) durante criação
de pedido.

---

## 21. AcaoPromocional

| Campo | Tipo |
|-------|------|
| id, nome, marca_id, inicio, fim |
| tipo (enum: `DESCONTO`, `BRINDE`, `COMBO`, `LEVE_PAGUE`) |
| regras (JSON estruturado) |
| compradores_elegiveis (coleção ou regra) |
| status |

---

## Matriz de Auditabilidade

| Entidade | Auditável | Motivo |
|----------|-----------|--------|
| Usuario | Sim | Segurança, LGPD |
| PerfilAcesso | Sim | Segurança |
| Representante | Sim | Impacto comercial |
| Comprador | Sim | LGPD |
| Marca | Sim | Impacto em política |
| Contato | Sim | LGPD |
| Agendamento | Sim | Compliance operacional |
| Pedido | Sim | Finanças |
| Solicitacao | Sim | SLA |
| SugestaoProduto | Sim | Rastreabilidade |
| Categoria/Departamento | Sim | Baixa volumetria, alto impacto |
| Evento | Sim | Orçamento |
| Treinamento | Sim | Certificação |
| RegistroComprador | Sim | Contexto IA |
| Notificacao | Não | Efêmera |
| Parametrizacao | Sim | Operação |
| Meta | Não (recalculada) | Derivada |
| AcordoVerba | Sim | Financeiro |
| AcaoPromocional | Sim | Comercial |
