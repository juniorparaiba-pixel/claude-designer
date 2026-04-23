# 09. Módulo de IA — Assistente

## Princípios

1. **Toda chamada de IA acontece no backend.** O frontend nunca fala
   diretamente com a Claude API.
2. **Contexto é montado pelo backend** a partir do perfil do usuário,
   aplicando as mesmas regras de escopo de dados do sistema.
3. **Prompts versionados** em arquivos estáticos (`ai/prompts/*.md`) e
   também persistidos em `ia.prompt_template` para A/B test controlado.
4. **Tudo é logado** em `ia.ia_log` — perguntas, custo em tokens, feedback.
5. **PII é minimizada** antes de sair do perímetro (nunca enviar CPF, RG,
   e-mail pessoal se não necessário para o caso de uso).
6. **Prompt caching** da Anthropic ligado para reduzir custo em 50%+ e
   latência em 2-4x.
7. **Fail-open conservador**: se a IA estiver fora, o sistema continua
   funcionando; apenas o widget de IA mostra indisponibilidade.

---

## Arquitetura do Módulo

```
AssistenteController (/api/v1/ia/*)
        │
        ▼
AssistenteService ──► CasoUso handler ◄─── PromptTemplateService
        │                  │                      │
        │                  ▼                      ▼
        │           ContextoBuilder       ai/prompts/*.md (versão N)
        │                  │
        │                  ▼
        │           PiiSanitizer
        │                  │
        │                  ▼
        └────────►  ClaudeClient ─────────► api.anthropic.com
                          │
                          ▼
                   IaLogRepository  (ia.ia_log)
```

---

## Casos de Uso Iniciais

| Caso de Uso | Código | Entrada | Saída |
|-------------|--------|---------|-------|
| Análise de agenda | `AGENDA_ANALISE` | intervalo + representante | sugestões de reorganização, conflitos, gaps |
| Diagnóstico comercial | `DIAGNOSTICO_COMERCIAL` | período + escopo | pontos de atenção por comprador/marca |
| Sugestão de ações | `SUGESTAO_ACAO` | contexto comprador | 3-5 próximas ações priorizadas |
| Alertas | `ALERTA` | dados periódicos (scheduler) | notificações para usuário |
| Resumo do comprador | `RESUMO_COMPRADOR` | comprador_id | resumo textual para visita |
| Extração de cartão | `SCANNER_CARTAO` | imagem (base64) | JSON estruturado de contato |

---

## Fluxo Detalhado (exemplo: Diagnóstico Comercial)

```
POST /api/v1/ia/assistente
{
  "casoUso": "DIAGNOSTICO_COMERCIAL",
  "parametros": {
    "periodoInicio": "2026-01-01",
    "periodoFim":    "2026-03-31",
    "representanteId": "uuid-...",
    "marcaId": "uuid-..."
  },
  "pergunta": "Quais compradores apresentam maior risco de churn?"
}

Backend:
 1. PermissaoIaGuard:
    - Valida IA_DIAGNOSTICO_COMERCIAL no usuário.
    - Valida escopo (usuário tem acesso ao representante informado?).
 2. ContextoBuilder.build(casoUso, parametros):
    - Consulta comercial.vw_meta_realizada
    - Consulta agenda (frequência, último contato)
    - Consulta diário (sentimento médio)
    - Consulta erp_ro.vw_faturamento (tendência)
    - Monta tabela resumida (JSON tabular).
 3. PiiSanitizer.sanitize(contexto):
    - Remove CPFs/CNPJs? Não — aqui são legítimos (relatório comercial).
    - Mascara dados pessoais de contato (telefone/email) se não
      necessários.
 4. PromptTemplateService.carregar(DIAGNOSTICO_COMERCIAL, versao=ativa)
    - Template com placeholders {{contexto}}, {{pergunta}}, {{data}}.
    - Marca trechos como cache_control para Anthropic prompt caching.
 5. ClaudeClient.message({
       model: "claude-sonnet-4-6",
       system: [{ type: "text", text: system_prompt,
                  cache_control: { type: "ephemeral" } }],
       messages: [ ... ],
       max_tokens: 2048
    })
 6. Resposta streamada via SSE para o frontend.
 7. IaLogRepository.save(
       usuarioId, casoUso, tokens, custo, cacheHit, tempoMs,
       respostaResumo (4000 chars)
    )
```

---

## Montagem do Contexto

O `ContextoBuilder` é **factory strategy** — uma implementação por caso
de uso. Cada handler sabe **exatamente** quais dados busca e com qual
escopo.

Princípios de construção:

- **Dados tabulares > texto livre**. Entregar ao modelo CSV/JSON bem
  formatado reduz tokens e melhora precisão.
- **Hard cap por chamada**: máximo 40k tokens de contexto (parametrizável).
- **Top-N filtering**: agregar/reduzir antes de enviar (ex.: top 20
  compradores por faturamento).
- **Escopo de permissão aplicado** antes do SQL — não depois.
- **Valores monetários formatados** com moeda (BRL).

Exemplo de contexto (saída abreviada):

```json
{
  "periodo": "2026-01-01..2026-03-31",
  "representante": { "codigo": "REP-042", "nome": "João Silva" },
  "metaTrimestre": 450000.00,
  "realizado": 312000.00,
  "compradoresTop": [
    { "codigo": "CLI-101", "razao": "Rede X",
      "faturamento3m": 85000.00, "tendencia": "QUEDA_20%",
      "ultimaVisita": "2026-02-12", "sentimentoMedio": "NEUTRO" },
    ...
  ],
  "agendamentos": { "realizados": 48, "cancelados": 9, "noShow": 3 }
}
```

---

## Estrutura de Prompt Template

```md
<!-- ai/prompts/diagnostico_comercial.v1.md -->
Você é um assistente sênior de análise comercial B2B.
Analise estritamente os dados fornecidos. Não invente informações.
Se os dados não suportarem uma conclusão, diga explicitamente.

Formato de resposta (obrigatório):
1. **Resumo executivo** (≤ 3 linhas)
2. **Alertas críticos** (lista, com justificativa numérica)
3. **Oportunidades** (lista priorizada)
4. **Próximas ações sugeridas** (3 a 5, acionáveis)
5. **Indicadores de confiança** (alto/médio/baixo + motivo)

Sempre cite o dado que suporta cada afirmação.
Nunca recomende ações que violem políticas comerciais (desconto máximo,
prazos de pagamento).

### Contexto
{{contexto}}

### Pergunta
{{pergunta}}

### Metadados
- Usuário: {{usuario.perfil}}
- Data: {{data}}
```

- Versionado: incrementar o `v1` para `v2` ao mudar instrucionamento.
- `ia.prompt_template` guarda histórico completo e permite rollout
  gradual (`ativo = 1` em uma versão por caso de uso).

---

## Prompt Caching (Anthropic)

Trechos estáveis do prompt (instruções do sistema, formato de resposta,
glossário) são marcados com `cache_control: { type: "ephemeral" }`.

| Bloco | Cached? |
|-------|---------|
| System prompt | Sim |
| Formato de resposta | Sim |
| Glossário de termos de negócio | Sim |
| Contexto dinâmico | Não |
| Pergunta do usuário | Não |

Meta: **> 70% cache hit rate** no steady state. Monitorado por
`ia.cache_hit_rate` em Grafana.

---

## Segurança de Dados

### PII Sanitizer

```java
public String sanitize(String raw, CasoUso casoUso) {
  return switch (casoUso) {
    case SCANNER_CARTAO -> raw;                          // precisa de PII
    case RESUMO_COMPRADOR -> maskTelefones(maskEmails(raw));
    default -> maskCpf(maskTelefonesPessoais(raw));
  };
}
```

### Guardrails na Resposta

- Parse da resposta: se o modelo retornar dado não solicitado (ex.: CPF),
  `ResponseScanner` alerta e trunca.
- Logs não guardam a resposta completa (só primeiros 4000 chars).

### Controle por Perfil

- `IA_ASSISTENTE_USAR` → casos de uso básicos (resumo, sugestão).
- `IA_DIAGNOSTICO_COMERCIAL` → análise que cruza várias fontes.
- `IA_EXPORTAR_CONTEXTO` → permite ver o contexto enviado (debug, audit).

### Quotas

Parâmetros em `config.parametrizacao`:

- `ia.quota.mensal.usuario` (padrão 200 requisições).
- `ia.quota.mensal.org` (padrão 10.000).
- Alerta em 80%; bloqueio em 100% (exceto admin).

### Opt-Out

Usuário com consentimento revogado (parâmetro por usuário) não tem
IA ativada e menus são ocultados. Todas as chamadas passam por
`PermissaoIaGuard` que honra essa flag.

---

## Logs e Observabilidade

Cada chamada grava linha em `ia.ia_log` com:

- `caso_uso`, `prompt_template_versao`, `modelo`.
- `tokens_entrada`, `tokens_saida`, `custo_usd` (calculado via tabela
  de preços).
- `cache_hit` (bool).
- `tempo_ms`.
- `resposta_resumo` (primeiros 4k chars).
- `feedback` e `feedback_texto` (se coletado).

Dashboard Grafana:

- Custo diário / mensal.
- Tokens por caso de uso.
- Taxa de cache hit.
- Latência P50/P95/P99.
- Feedback (thumbs up vs down).
- Top-N usuários por volume.

---

## Casos de Uso — Detalhes Operacionais

### 1. Análise de Agenda

- Entrada: `representante_id`, `periodo`.
- Retorno: gaps > 2h sem visita, regiões com viagem ineficiente, clientes
  sem contato > 30 dias, sugestão de 3 remarcações.

### 2. Diagnóstico Comercial

- Usado por gerentes/diretores em reuniões mensais.
- Cruza meta × realizado × agenda × diário × faturamento ERP.

### 3. Sugestão de Ações

- Após o usuário abrir um comprador, botão "Próximas ações" consulta IA
  com contexto do registro + histórico.
- Saída: 3-5 ações (e-mail, ligação, oferta, visita).

### 4. Alertas (scheduler, sem usuário online)

- Jobs Quartz diários rodam `AlertaHandler` para cada representante.
- IA ranqueia anomalias (queda de 25%, cliente sem contato, meta em
  risco). Gera `Notificacao` in-app.

### 5. Resumo do Comprador

- Usado antes de uma visita. IA compila últimos registros do diário +
  pedidos recentes + acordo de verba em um briefing de 10 linhas.

### 6. Extração de Cartão (Vision)

- Upload da imagem → `ScannerController`.
- Claude com imagem extrai nome/cargo/email/telefone/empresa em JSON.
- Frontend confirma os campos antes de persistir em `Contato`.

---

## Rollout e Controle de Custo

- **Feature flag** global `ia.enabled`.
- **Kill switch** por caso de uso.
- **Throttling** por usuário (token bucket).
- **Modelo padrão**: Claude Sonnet 4.6 (`claude-sonnet-4-6`). Opus (`claude-opus-4-7`)
  habilitado apenas para caso `DIAGNOSTICO_COMERCIAL` em diretoria.
- **Revisão mensal** de custo + precisão (análise de feedback).
