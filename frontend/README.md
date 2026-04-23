# Frontend — React + Vite + Tailwind

Implementação frontend do sistema. Ver
[`docs/06-frontend-estrutura.md`](../docs/06-frontend-estrutura.md) para a
especificação completa.

## Stack

- React 18 · TypeScript · Vite 5
- Tailwind CSS 3 · shadcn/ui · Radix
- React Router 6 · TanStack Query 5 · Zustand
- React Hook Form · Zod · Axios · Day.js
- FullCalendar · Recharts · TanStack Table
- Vitest · Testing Library · MSW

## Estrutura (planejada)

```
frontend/
├── public/
└── src/
    ├── app/            # layouts, providers, guards
    ├── lib/            # api client, auth, utils, validation
    ├── design-system/  # componentes e tokens
    ├── modules/        # feature-first (auth, dashboard, agenda, pedidos, IA, ...)
    ├── routes/         # consolidação de rotas + constantes
    └── styles/
```

## Comandos

```bash
npm install
npm run dev            # http://localhost:5173
npm run build
npm run preview
npm run test
```

## Variáveis de Ambiente

Ver `.env.example` (a ser criado na Fase 1) — `VITE_API_BASE_URL` é o
único obrigatório.

## Próximos Passos de Scaffold

Bootstrap com `npm create vite@latest` + configuração Tailwind + shadcn
na Fase 1 do [roadmap](../docs/15-roadmap.md).
