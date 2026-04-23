# 10. Mapeamento de Telas

Convenção: cada tela informa **objetivo**, **campos/áreas principais**,
**ações** (botões/operações) e **permissões** necessárias (ver [§07](./07-seguranca.md)).

---

## Autenticação

### 1. `LoginPage` — `/login`
- **Objetivo**: autenticar usuário.
- **Campos**: e-mail, senha, "manter conectado".
- **Ações**: Entrar, Esqueci minha senha.
- **Permissões**: pública.

### 2. `ForgotPasswordPage` — `/forgot`
- **Objetivo**: iniciar reset.
- **Campos**: e-mail.
- **Ações**: Enviar link.
- **Permissões**: pública.

### 3. `ResetPasswordPage` — `/reset?token=...`
- **Objetivo**: redefinir senha.
- **Campos**: nova senha, confirmação.
- **Ações**: Salvar.
- **Permissões**: token válido.

---

## Dashboard e Navegação

### 4. `DashboardPage` — `/`
- **Objetivo**: visão consolidada por perfil.
- **Áreas**:
  - Metas do mês (representante/equipe).
  - Próximos agendamentos (7 dias).
  - Pedidos por status.
  - Top compradores.
  - Alertas da IA.
- **Ações**: atalhos para criar pedido, abrir agenda, novo agendamento.
- **Permissões**: autenticado (widgets filtrados por permissão).

---

## Agenda

### 5. `AgendaPage` — `/agenda`
- **Objetivo**: visualizar e gerir compromissos (calendário mensal/semanal/diário).
- **Componentes**: FullCalendar + filtros (representante, tipo, status, marca, comprador).
- **Ações**:
  - Criar agendamento.
  - Arrastar para remarcar (se `AGENDA_EDITAR_*`).
  - Cancelar, confirmar presença, registrar visita.
- **Permissões**: `AGENDA_VER_*`, `AGENDA_EDITAR_*`.

### 6. `AgendamentoFormPage` — `/agenda/novo` / `/agenda/:id/editar`
- **Objetivo**: criar/editar compromisso.
- **Campos**: representante, comprador, título, tipo, início/fim, local,
  descrição, lembretes, anexos, recorrência, status.
- **Ações**: Salvar, Cancelar, Excluir, Duplicar.
- **Permissões**: `AGENDA_CRIAR` / `AGENDA_EDITAR_*`.

### 7. `AgendamentoDetailDrawer` — drawer em `/agenda/:id`
- **Objetivo**: ver detalhes e agir rápido.
- **Ações**: Marcar como realizado, gerar registro no diário, enviar
  e-mail ao comprador, abrir IA "Resumo do comprador".

---

## Cadastros

### 8. `RepresentanteListPage` — `/representantes`
- **Objetivo**: listar representantes.
- **Campos**: código, nome, região, supervisor, ativo.
- **Filtros**: região, marca, supervisor, ativo.
- **Ações**: Criar, Editar, Inativar, Exportar.
- **Permissões**: `REPRESENTANTE_VER`.

### 9. `RepresentanteFormPage` — `/representantes/novo` / `:id/editar`
- **Campos**: código, nome, CPF, celular, e-mail, endereço, região, supervisor,
  marcas, data de admissão, meta mensal.
- **Permissões**: `REPRESENTANTE_EDITAR`.

### 10. `RepresentanteDetailPage` — `/representantes/:id`
- **Abas**: Dados, Marcas, Metas, Agendamentos, Pedidos.
- **Permissões**: `REPRESENTANTE_VER`.

### 11. `CompradorListPage` — `/compradores`
- **Campos**: código ERP, razão, CNPJ, cidade/UF, categoria, status.
- **Filtros**: região, categoria, departamento, status, rede.
- **Ações**: Criar, Editar, Bloquear, Abrir.
- **Permissões**: `COMPRADOR_VER`.

### 12. `CompradorDetailPage` — `/compradores/:id`
- **Abas**:
  - **Resumo** (dados + IA de briefing).
  - **Contatos**.
  - **Agendamentos**.
  - **Pedidos**.
  - **Solicitações**.
  - **Acordos de verba**.
  - **Diário**.
  - **Documentos**.
- **Ações**: Editar, Criar agendamento, Criar pedido, Abrir IA.
- **Permissões**: `COMPRADOR_VER`.

### 13. `MarcaListPage` + `MarcaFormPage` — `/marcas`
- **Objetivo**: administrar marcas.
- **Campos**: código, nome, departamento, categoria, política de desconto,
  logo, ativo.
- **Permissões**: `MARCA_VER/EDITAR`.

### 14. `ContatoListPage` + `ContatoFormPage` — `/contatos`
- **Objetivo**: CRM de contatos.
- **Filtros**: origem (manual/scanner), comprador, tag.
- **Permissões**: `CONTATO_VER/EDITAR`.

### 15. `CategoriaListPage`, `DepartamentoListPage` — `/taxonomia`
- **Objetivo**: manter taxonomia comercial.
- **Permissões**: `CATEGORIA_*`.

---

## Comercial

### 16. `PedidoListPage` — `/pedidos`
- **Campos**: número, data, comprador, marca, representante, status, valor líquido.
- **Filtros**: período, status, comprador, marca, representante.
- **Ações**: Criar, Abrir, Exportar, Aprovar em massa (gerente).
- **Permissões**: `PEDIDO_VER`.

### 17. `PedidoFormPage` — `/pedidos/novo` / `:id/editar`
- **Seções**:
  - Cabeçalho: comprador, marca, condição de pagamento, previsão de entrega.
  - Itens: autocomplete de produto (`erp_ro.vw_produto`), quantidade,
    preço, desconto — total recalculado em tempo real.
  - Acordo de verba: selecionável, exibe saldo.
  - Observações, anexos.
  - Resumo: bruto, desconto, líquido.
- **Ações**: Salvar rascunho, Enviar, Cancelar.
- **Permissões**: `PEDIDO_CRIAR`.

### 18. `PedidoDetailPage` — `/pedidos/:id`
- **Abas**: Itens, Histórico (status), Integração ERP, Auditoria.
- **Ações**: Aprovar, Rejeitar, Cancelar, Duplicar, Reenviar ao ERP.
- **Permissões**: `PEDIDO_VER/APROVAR/CANCELAR`.

### 19. `SolicitacaoListPage` + `SolicitacaoDetailPage` — `/solicitacoes`
- **Campos**: número, tipo, prioridade, responsável, SLA, status.
- **Ações**: Criar, Atribuir, Evoluir status, Concluir.
- **Permissões**: `SOLICITACAO_*`.

### 20. `SugestaoProdutoPage` — `/sugestoes`
- **Objetivo**: representante sugere produtos.
- **Ações**: Criar, Acompanhar status, Anexar docs.

### 21. `MetaPage` — `/metas`
- **Objetivo**: consultar e ajustar metas.
- **Campos**: representante, marca, categoria, período, valor meta, realizado.
- **Ações**: Editar (gerente), Recalcular.
- **Permissões**: `META_VER/EDITAR`.

### 22. `AcordoVerbaPage` — `/verbas`
- **Objetivo**: gerenciar verbas negociadas.
- **Campos**: comprador, marca, período, valor total, consumido, disponível.
- **Ações**: Criar, Editar, Encerrar.

### 23. `AcaoPromocionalPage` — `/promocoes`
- **Objetivo**: cadastrar promoções e regras.

---

## Eventos e Treinamentos

### 24. `EventoListPage` + `EventoFormPage` — `/eventos`
- **Campos**: nome, tipo, local, cidade/UF, datas, público, custo, status.
- **Ações**: Criar, Confirmar presenças, Anexar materiais.
- **Permissões**: `EVENTO_*`.

### 25. `TreinamentoListPage` + `TreinamentoDetailPage` — `/treinamentos`
- **Campos**: título, carga horária, modalidade, instrutor, inscritos.
- **Ações**: Inscrever, Emitir certificado.
- **Permissões**: `TREINAMENTO_*`.

---

## Diário do Comprador

### 26. `DiarioPage` — `/diario` ou aba em `CompradorDetailPage`
- **Objetivo**: histórico contínuo.
- **Campos**: data, tipo, sentimento, resumo, detalhes, anexos.
- **Ações**: Novo registro, Editar, Excluir (próprio), IA "Resumir".
- **Permissões**: `DIARIO_*`.

---

## Scanner de Cartões

### 27. `ScannerPage` — `/scanner`
- **Fluxo**:
  1. Capturar foto (câmera) ou upload.
  2. Backend chama IA `SCANNER_CARTAO`.
  3. Frontend exibe campos extraídos (nome, cargo, e-mail, telefone, empresa).
  4. Usuário revisa e confirma — cria `Contato`.
- **Permissões**: `SCANNER_USAR`.

---

## Relatórios

### 28. `RelatorioPage` — `/relatorios`
- **Categorias**: Operacional, Gerencial, Executivo.
- **Relatórios** (catálogo inicial):
  - Faturamento por representante.
  - Pedidos por status.
  - Agenda x realização.
  - Metas atingidas.
  - Verbas utilizadas.
  - Top compradores/marcas.
- **Ações**: Gerar, Exportar (PDF/Excel), Agendar envio.
- **Permissões**: `RELATORIO_*`.

---

## Parametrização

### 29. `ParametroPage` — `/parametros`
- **Objetivo**: gerenciar parâmetros (chave-valor, por escopo).
- **Campos**: chave, valor, tipo, escopo, descrição.
- **Permissões**: `PARAMETRO_VER/EDITAR`.

### 30. `FeatureFlagPage` — `/feature-flags`
- **Objetivo**: ligar/desligar features por ambiente.

---

## Segurança e Admin

### 31. `UsuarioListPage` + `UsuarioFormPage` — `/usuarios`
- **Objetivo**: criar e editar usuários, atribuir perfis.
- **Ações**: Bloquear/desbloquear, Resetar senha, Forçar MFA.
- **Permissões**: `USUARIO_*`.

### 32. `PerfilAcessoPage` — `/perfis`
- **Objetivo**: criar/editar perfis e atribuir permissões.
- **Permissões**: `PERFIL_*`.

### 33. `AuditoriaPage` — `/auditoria`
- **Objetivo**: consultar logs de auditoria.
- **Filtros**: usuário, ação, entidade, período, resultado.
- **Permissões**: `AUDITORIA_CONSULTAR`.

### 34. `IaLogPage` — `/ia/logs`
- **Objetivo**: consultar histórico de uso de IA.
- **Permissões**: `IA_LOG_VER`.

---

## Assistente de IA (ubíquo)

### 35. `IaChatDrawer` — overlay
- **Gatilho**: ícone de IA na topbar.
- **Objetivo**: conversar com o assistente no contexto da tela atual.
- **Comportamento**:
  - Detecta rota atual e monta contexto (`caso_uso`).
  - Streaming da resposta.
  - Thumbs up/down para feedback.
- **Permissões**: `IA_ASSISTENTE_USAR`.

---

## Utilitárias

### 36. `NotFoundPage` — `*`
- **Objetivo**: 404.

### 37. `ForbiddenPage` — `/403`
- **Objetivo**: acesso negado.

### 38. `ProfilePage` — `/perfil`
- **Objetivo**: editar dados pessoais, trocar senha, MFA, notificações.
- **Permissões**: autenticado.
