# 11. Fluxos Operacionais

Fluxos principais descritos de forma executável, indicando quem faz,
qual a regra de negócio aplicada e quais auditorias geradas.

---

## 1. Agendamento

### 1.1 Criar Agendamento

**Ator**: Representante (ou Gerente para equipe).

```
1. Usuário abre AgendaPage ou CompradorDetailPage > Agendamentos > Novo.
2. Preenche AgendamentoFormPage (título, tipo, início, fim, comprador,
   local, lembretes, recorrência).
3. POST /api/v1/agendamentos
   ├─ Validação:
   │    · fim > inicio
   │    · representante_id do usuário (a menos que AGENDA_EDITAR_OUTROS)
   │    · comprador ativo (se informado)
   │    · conflito de horário (ConflitoAgendaChecker)
   │        · Se conflito e sem AGENDA_SOBREPOR → 409.
   ├─ Expansão de recorrência (até 1 ano à frente) em entradas virtuais.
   ├─ Persiste em agenda.agendamento.
   ├─ Auditoria CREATE.
   └─ Dispara NotificacaoEvent (se comprador com e-mail/WhatsApp habilitado).
4. 201 Created → frontend invalida cache de agenda.
```

### 1.2 Alterar / Remarcar

- Drag-and-drop no calendário → PATCH com novos `inicio`/`fim`.
- Regra: mesma validação de conflito.
- Auditoria UPDATE com diff.

### 1.3 Cancelar

- Exige `motivo_cancel`.
- Status passa para `CANCELADO`.
- Notifica comprador (se configurado).
- Bloqueia geração automática de registro do diário.

### 1.4 Realizar (check-in)

- Botão "Marcar como realizado" no drawer.
- Cria automaticamente um `RegistroComprador` em rascunho (abre modal
  para o representante completar).

### 1.5 Recorrência

- Armazena `RRULE` iCal (ex.: `FREQ=WEEKLY;BYDAY=TU`).
- Expandida sob demanda para visualização (não persistimos milhares de
  linhas).
- Alterações em ocorrência individual criam *exception* (padrão iCal).

---

## 2. Pedido

### 2.1 Criar Pedido

**Ator**: Representante.

```
1. Usuário em PedidoFormPage seleciona comprador + marca.
2. Adiciona itens:
   · autocomplete chama GET /api/v1/erp/produtos?q=...
     (cache Caffeine 3 min, consulta erp_ro.vw_produto).
   · quantidade, preço, desconto do item.
3. Sistema recalcula em tempo real (frontend mostra; backend valida).
4. Seleciona acordo de verba opcional.
5. Clica "Enviar".
6. POST /api/v1/pedidos
   ├─ SecurityContext: representante do usuário.
   ├─ PedidoService.criar (transação única):
   │   · Carrega comprador (valida status != BLOQUEADO).
   │   · Carrega marca.
   │   · Para cada item: valida produto em erp_ro, preço >= mínimo,
   │     desconto item <= marca.politica_desconto_max.
   │   · Recalcula valor_liquido (NUNCA confia no frontend).
   │   · Se acordo_verba_id: SELECT ... FOR UPDATE, valida saldo,
   │     UPDATE valor_consumido + versao.
   │   · Gera numero sequencial do ano (tabela de sequência dedicada).
   │   · INSERT comercial.pedido + itens.
   │   · INSERT integracao.outbox_erp (se status ENVIADO).
   │   · Auditoria CREATE.
   └─ Publica PedidoCriadoEvent.
7. 201 Created.
```

### 2.2 Aprovar Pedido (gerente)

```
1. Gerente em PedidoListPage filtra status=ENVIADO, abre.
2. Revisa itens, clica Aprovar.
3. POST /api/v1/pedidos/{id}/aprovar
   ├─ @PreAuthorize PEDIDO_APROVAR
   ├─ PedidoService.aprovar:
   │   · Lock otimista (@Version).
   │   · Transição válida: ENVIADO → APROVADO.
   │   · INSERT outbox_erp tipo PEDIDO_APROVADO.
   │   · Auditoria UPDATE (status diff).
   └─ Notifica representante.
```

### 2.3 Envio ao ERP (assíncrono, idempotente)

```
OutboxProcessor (scheduler 30s):
  SELECT ... FROM integracao.outbox_erp
  WHERE status IN ('PENDENTE','ERRO') AND proxima_em <= now()
  ORDER BY criado_em LIMIT 100

Para cada mensagem:
  1. Delegar ao ErpPedidoSender (handler registrado por tipo).
  2. Chamar erp_ro.sp_pedido_importar(payload) ou API ERP.
  3. Se sucesso:
       UPDATE comercial.pedido SET erp_numero=?, erp_enviado_em=now(), erp_retorno_json=?
       UPDATE integracao.outbox_erp SET status='ENVIADO', processado_em=now()
  4. Se falha:
       UPDATE outbox_erp SET status='ERRO', tentativas+=1,
                             proxima_em = now() + 2^tentativas min,
                             ultimo_erro=?
       Após 10 tentativas → alerta operacional.
```

### 2.4 Faturamento (no ERP)

- ERP fatura normalmente.
- Views `erp_ro.vw_faturamento` refletem os dados reais.
- Job noturno atualiza `comercial.meta` com faturado realizado.

### 2.5 Cancelamento

- Apenas status `RASCUNHO` ou `ENVIADO` (não aprovado) → cancela sem
  impacto ERP.
- `APROVADO` → permite cancelar com perfil `PEDIDO_CANCELAR`; envia
  outbox de cancelamento; devolve valor ao acordo de verba.

---

## 3. Solicitação

### 3.1 Criar

**Ator**: representante ou comprador.

```
1. Cria com tipo (TROCA, AMOSTRA, DEVOLUCAO, SUPORTE, CADASTRO_PRODUTO),
   prioridade, título, descrição, anexos.
2. Sistema define SLA conforme tabela de parâmetros por tipo.
3. POST /api/v1/solicitacoes → insere e atribui ao responsável default.
4. Notifica responsável.
```

### 3.2 Triagem e Evolução

- Responsável muda para `EM_ANALISE`.
- Pode reatribuir (registra evento em `historico`).
- Aprovação/Rejeição → mudança de status + comentário obrigatório.

### 3.3 SLA

- Scheduler roda hourly: `SolicitacaoSlaMonitor`.
- Marca em atraso → notifica responsável + gerente.

---

## 4. Cadastro (Comprador)

### 4.1 Import Inicial (ETL)

- Script Flyway seed (`V999__seed_compradores.sql`) carrega de
  `erp_ro.vw_comprador` para `cadastro.comprador` se não existir
  (`codigo_erp` como chave).

### 4.2 Cadastro Manual (prospect)

- Permite `codigo_erp = 'PRO-' + seq` temporário até virar cliente no
  ERP.
- Ao virar cliente, campo é atualizado via tela administrativa.

### 4.3 Sincronização

- Job diário consulta `erp_ro.vw_comprador` e atualiza campos não-locais
  (razão social, CNPJ, endereço) no `cadastro.comprador`.
- Campos locais (categoria, tags, notas) não sobrescritos.
- Conflito (ex.: CNPJ mudou no ERP) gera alerta.

---

## 5. Eventos

### 5.1 Planejar Evento

1. Admin cria evento em `EventoFormPage`.
2. Define participantes: seleção individual ou por regra (todos
   representantes da região X).
3. Envia convites.

### 5.2 Confirmação de Presença

- Cada participante recebe link seguro (JWT curto).
- Clica → registra `presenca_confirmada`.

### 5.3 Execução

- No dia, sistema permite check-in (admin ou auto por QR code).

### 5.4 Pós-evento

- Upload de relatório, fotos, feedbacks.
- Fechamento de custos (comparação com custo estimado).

---

## 6. Treinamentos

Fluxo análogo ao de Eventos, com adição de:

- Inscrição aberta/fechada (regra por vagas).
- Avaliação opcional (nota 0-100).
- Geração de certificado ao concluir (PDF via backend, storage seguro).

---

## 7. Scanner de Cartões

```
1. Usuário em /scanner captura foto (webcam / upload).
2. Frontend → POST /api/v1/scanner/cartao (multipart/form-data).
3. Backend salva imagem em storage (criptografada).
4. ScannerController → OcrService.extrair(imagem):
   - Chama ClaudeClient com imagem + prompt estruturado.
   - Parse do JSON retornado.
   - IaLogRepository.save.
5. Response: { nome, cargo, empresa, email, telefone, ... }
6. Frontend preenche ContatoFormPage; usuário confirma.
7. POST /api/v1/contatos → persiste.
```

---

## 8. Diário do Comprador

- Entradas livres por representante vinculadas a `comprador_id`.
- Campo `sentimento` influencia dashboards e contexto da IA.
- Sempre auditável; edição pelo próprio autor nas primeiras 24 h; depois,
  apenas `ADMIN`.

---

## 9. Uso da IA

### 9.1 Chat Contextual

```
1. Usuário clica no ícone de IA na topbar (IaChatDrawer).
2. Frontend envia rota atual + params como hint.
3. POST /api/v1/ia/assistente { casoUso, parametros, pergunta }
4. Backend monta contexto, chama Claude (ver §09).
5. Resposta streamada via SSE.
6. Usuário dá feedback (thumbs up/down + texto).
```

### 9.2 Alertas Proativos

- Scheduler noturno roda `AlertaHandler` por representante.
- Resultado: notificações in-app no dashboard do dia seguinte.

---

## 10. Fluxos Transversais

### 10.1 Upload de Arquivo

1. Frontend pede pré-assinada: `POST /api/v1/arquivos/upload-url`.
2. Backend valida cota, gera URL temporária (Azure Blob / S3 / NFS).
3. Frontend faz upload direto.
4. Frontend confirma: `POST /api/v1/arquivos/confirmar` com metadados.
5. Backend registra em `arquivo` e vincula à entidade dona.

### 10.2 Exportação

- Endpoint `POST /api/v1/relatorios/{id}/exportar` retorna job id.
- `GET /api/v1/relatorios/jobs/{id}` para polling.
- Arquivo final em URL temporária.

### 10.3 Notificações

- Serviço central `NotificacaoService` com adaptadores `InAppCanal`,
  `EmailCanal`, `WhatsAppCanal`.
- Preferências por usuário (canal por tipo de notificação).
