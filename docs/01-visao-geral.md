# 01. Visão Geral do Sistema

## Objetivo

Reconstruir, a partir do zero, o sistema de **Agenda e Gestão de Representantes
Comerciais** hoje hospedado no Base44, transformando-o em uma solução
corporativa de nível enterprise — com backend próprio, banco SQL Server como
fonte única de verdade, integração nativa com o ERP já existente e camada de
IA controlada.

O novo sistema será o **hub operacional** dos representantes comerciais:
onde a agenda é gerida, os pedidos e solicitações são registrados, os eventos
e treinamentos são planejados, os compradores e marcas são cadastrados e as
decisões comerciais são suportadas por inteligência artificial.

## Missão do Redesenho

- Eliminar a dependência do Base44 e das limitações da plataforma no-code.
- Dar à empresa **controle total** sobre código, dados, regras e integrações.
- Estabelecer uma **fundação técnica** capaz de sustentar o crescimento de
  funcionalidades, volume de usuários e integrações por vários anos.
- Integrar, de forma segura e desacoplada, com o ERP existente.
- Incorporar IA como **diferencial competitivo controlado** — não como feature
  experimental de frontend.

## Público-Alvo

| Perfil | Descrição | Uso principal |
|--------|-----------|---------------|
| Representante Comercial | Usuário operacional de campo | Agenda, pedidos, diário do comprador, scanner de cartões |
| Gerente Comercial | Supervisiona equipe de representantes | Dashboard, relatórios, metas, aprovações |
| Comprador | Cliente B2B que recebe atendimento | Acesso limitado a solicitações e eventos |
| Administrador | Responsável pela parametrização | Usuários, perfis, permissões, parâmetros |
| Diretoria | Visão estratégica | Dashboards analíticos, IA diagnóstica |
| Integração | Sistema externo (ERP, BI) | APIs autenticadas |

## Escopo Funcional

### Módulos Core

1. **Segurança** — usuários, perfis, permissões, RBAC, auditoria, sessão.
2. **Cadastros** — representantes, compradores, marcas, contatos, categorias,
   departamentos, produtos (via ERP).
3. **Agenda** — agendamentos, compromissos, visitas, bloqueios, recorrências.
4. **Comercial** — pedidos, solicitações, sugestões de produtos, metas,
   acordos de verba, ações promocionais.
5. **Eventos** — feiras, eventos corporativos, participações.
6. **Treinamentos** — cadastro de treinamentos, inscrições, certificados.
7. **Diário do Comprador** — registros contínuos por comprador.
8. **Scanner de Cartões** — captura via OCR, conversão em contato estruturado.
9. **Relatórios e Dashboard** — analítico, operacional, gerencial.
10. **Parametrização** — parâmetros de negócio, feature flags.
11. **Assistente de IA** — análise de agenda, sugestões, alertas, diagnóstico.
12. **Integrações** — ERP (leitura), BI (extração), e-mail/WhatsApp (envio).

### Fora do Escopo (v1)

- Emissão fiscal (permanece no ERP).
- Financeiro/contábil (permanece no ERP).
- App mobile nativo (v2 — a versão web será responsiva PWA).

## Premissas

- O ERP e seu banco SQL Server **continuam sendo a fonte de verdade** para
  dados fiscais, financeiros e de produtos.
- O novo sistema **não altera** o schema do ERP — apenas lê via views/procs
  num schema `erp_ro` (read-only).
- A empresa operará ambos os sistemas em paralelo durante a transição.
- O novo sistema cria seus próprios schemas (`seguranca`, `agenda`, `comercial`
  etc.) no mesmo SQL Server ou em instância separada, conforme decisão
  de infra.

## Indicadores de Sucesso

| Métrica | Meta v1 |
|---------|---------|
| Disponibilidade | 99,5% mensal |
| Tempo médio de resposta API | < 300 ms (P95) |
| Tempo de carregamento de tela | < 1,5 s (P95) |
| Cobertura de testes backend | ≥ 70% linhas, 100% regras críticas |
| Incidentes de segurança | Zero (crítico ou alto) |
| Satisfação usuário (NPS interno) | ≥ 50 após 3 meses |
