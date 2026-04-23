# 06. Estrutura do Frontend — React + Vite + Tailwind

## Stack

| Biblioteca | Finalidade |
|------------|-----------|
| **React 18** | Framework base |
| **Vite 5** | Bundler e dev server |
| **TypeScript** | Tipagem estática |
| **Tailwind CSS 3** | Utility-first CSS |
| **shadcn/ui** | Biblioteca de componentes (via Radix) |
| **React Router 6** | Roteamento SPA |
| **TanStack Query 5** | Cache/estado de servidor |
| **Zustand** | Estado client-side (auth, UI) |
| **React Hook Form + Zod** | Formulários e validação |
| **Axios** | HTTP client |
| **Day.js** | Datas |
| **Recharts** | Gráficos |
| **FullCalendar** | Calendário de agenda |
| **TanStack Table** | Tabelas com filtros/sort/paginação |
| **Vitest + Testing Library** | Testes |
| **MSW** | Mocks de API em dev/test |

## Princípios

- **Nunca** chamar o banco; somente `/api/v1/*`.
- **Nunca** armazenar senhas ou chaves no código/localStorage.
- Access token em memória (Zustand); refresh token em cookie httpOnly
  emitido pelo backend.
- Rotas protegidas por `RequireAuth` + `RequirePermission`.
- Componentes stateless sempre que possível.
- Feature-first (módulos por domínio), **não** type-first.
- Design system unificado (tokens Tailwind + shadcn).

## Estrutura de Pastas

```
frontend/
├── index.html
├── vite.config.ts
├── tailwind.config.ts
├── tsconfig.json
├── package.json
├── .env.example
├── public/
│   └── favicon.svg
└── src/
    ├── main.tsx
    ├── App.tsx
    ├── router.tsx
    ├── app/
    │   ├── layouts/
    │   │   ├── AppLayout.tsx            # sidebar + topbar + outlet
    │   │   ├── AuthLayout.tsx
    │   │   └── FullLayout.tsx
    │   ├── providers/
    │   │   ├── QueryProvider.tsx
    │   │   ├── AuthProvider.tsx
    │   │   ├── ThemeProvider.tsx
    │   │   └── ToastProvider.tsx
    │   └── guards/
    │       ├── RequireAuth.tsx
    │       └── RequirePermission.tsx
    ├── lib/
    │   ├── api/
    │   │   ├── client.ts                # Axios com interceptors (JWT, 401 → refresh, RFC 7807)
    │   │   ├── errors.ts
    │   │   └── types.ts
    │   ├── auth/
    │   │   ├── store.ts                 # Zustand: user, permissions, token
    │   │   ├── login.ts
    │   │   ├── logout.ts
    │   │   └── refresh.ts
    │   ├── utils/
    │   │   ├── format.ts                # moeda, data, cpf, cnpj
    │   │   ├── permissions.ts           # hasPermission()
    │   │   └── cn.ts                    # clsx + tailwind-merge
    │   └── validation/
    │       └── schemas/                 # Zod compartilhados
    ├── design-system/
    │   ├── tokens.ts                    # cores/espaços (espelha Tailwind)
    │   ├── components/
    │   │   ├── Button.tsx
    │   │   ├── Input.tsx
    │   │   ├── Select.tsx
    │   │   ├── DataTable.tsx
    │   │   ├── FormField.tsx
    │   │   ├── Dialog.tsx
    │   │   ├── Drawer.tsx
    │   │   ├── Badge.tsx
    │   │   ├── EmptyState.tsx
    │   │   ├── PageHeader.tsx
    │   │   └── ...
    │   └── icons/
    ├── modules/
    │   ├── auth/
    │   │   ├── pages/LoginPage.tsx
    │   │   ├── pages/ForgotPasswordPage.tsx
    │   │   └── components/
    │   ├── dashboard/
    │   │   ├── pages/DashboardPage.tsx
    │   │   ├── widgets/
    │   │   │   ├── MetaMensalWidget.tsx
    │   │   │   ├── PedidosWidget.tsx
    │   │   │   └── AgendaProximaWidget.tsx
    │   │   └── hooks/useDashboardData.ts
    │   ├── representantes/
    │   │   ├── pages/RepresentanteListPage.tsx
    │   │   ├── pages/RepresentanteFormPage.tsx
    │   │   ├── pages/RepresentanteDetailPage.tsx
    │   │   ├── components/RepresentanteTable.tsx
    │   │   ├── hooks/useRepresentantes.ts
    │   │   ├── api/representanteApi.ts
    │   │   └── schemas/representanteSchema.ts
    │   ├── compradores/
    │   ├── marcas/
    │   ├── contatos/
    │   ├── agenda/
    │   │   ├── pages/AgendaPage.tsx              # FullCalendar
    │   │   ├── pages/AgendamentoFormPage.tsx
    │   │   ├── components/CalendarToolbar.tsx
    │   │   └── hooks/useAgendamentos.ts
    │   ├── pedidos/
    │   │   ├── pages/PedidoListPage.tsx
    │   │   ├── pages/PedidoFormPage.tsx
    │   │   ├── pages/PedidoDetailPage.tsx
    │   │   ├── components/PedidoItensGrid.tsx
    │   │   └── hooks/usePedidos.ts
    │   ├── solicitacoes/
    │   ├── sugestoes/
    │   ├── eventos/
    │   ├── treinamentos/
    │   ├── scanner/
    │   │   ├── pages/ScannerPage.tsx              # câmera / upload
    │   │   └── components/OcrResultPreview.tsx
    │   ├── diario/
    │   ├── relatorios/
    │   ├── parametros/
    │   ├── usuarios/
    │   ├── perfis/
    │   ├── ia/
    │   │   ├── components/IaChatDrawer.tsx       # drawer lateral
    │   │   ├── components/IaChatMessage.tsx
    │   │   ├── hooks/useIaAssistente.ts
    │   │   └── api/iaApi.ts
    │   └── ops/                                   # health, feature flags
    ├── routes/
    │   ├── index.tsx                              # consolidação das rotas
    │   └── paths.ts                               # constantes de rotas
    └── styles/
        └── globals.css                            # Tailwind base
```

## Roteamento

```tsx
// src/router.tsx
const router = createBrowserRouter([
  { path: '/login',  element: <AuthLayout />, children: [{ index: true, element: <LoginPage /> }] },
  {
    element: <RequireAuth><AppLayout/></RequireAuth>,
    children: [
      { path: '/',                element: <DashboardPage /> },
      { path: '/agenda',          element: <Permit perm="AGENDA_VER"><AgendaPage/></Permit> },
      { path: '/representantes',  element: <Permit perm="REPRESENTANTE_VER"><RepresentanteListPage/></Permit> },
      { path: '/compradores/:id', element: <Permit perm="COMPRADOR_VER"><CompradorDetailPage/></Permit> },
      { path: '/pedidos/novo',    element: <Permit perm="PEDIDO_CRIAR"><PedidoFormPage/></Permit> },
      // ...
    ],
  },
  { path: '*', element: <NotFoundPage /> },
]);
```

## Padrão de Data Fetching

```ts
// modules/pedidos/hooks/usePedidos.ts
export function usePedidos(filtros: PedidoFiltros) {
  return useQuery({
    queryKey: ['pedidos', filtros],
    queryFn: () => pedidoApi.list(filtros),
    staleTime: 30_000,
  });
}

export function useCriarPedido() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: pedidoApi.criar,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['pedidos'] }),
  });
}
```

Regras:
- Toda listagem usa `useQuery` com chave estável.
- Toda mutação invalida queries relevantes no `onSuccess`.
- Nunca manter lista em `useState` quando a fonte é o servidor.

## Cliente HTTP (interceptors)

```ts
// lib/api/client.ts
import axios from 'axios';
import { authStore } from '@/lib/auth/store';

export const api = axios.create({ baseURL: import.meta.env.VITE_API_BASE_URL });

api.interceptors.request.use((config) => {
  const token = authStore.getState().accessToken;
  if (token) config.headers.Authorization = `Bearer ${token}`;
  config.headers['X-Correlation-Id'] = crypto.randomUUID();
  return config;
});

api.interceptors.response.use(
  (r) => r,
  async (err) => {
    if (err.response?.status === 401 && !err.config._retry) {
      err.config._retry = true;
      await authStore.getState().refresh();
      return api(err.config);
    }
    return Promise.reject(toDomainError(err));  // RFC 7807 → DomainError
  },
);
```

## Gestão de Estado

| Estado | Onde mora |
|--------|-----------|
| Dados do servidor | TanStack Query (cache, dedupe, retry) |
| Auth (user, perms, tokens) | Zustand (`authStore`) persistido parcial |
| UI local (modais, drawers) | `useState` do componente |
| Preferências do usuário | Zustand persistido (localStorage) |
| Form | React Hook Form |

## Design System

- Baseado em **shadcn/ui** (Radix + Tailwind) para garantir acessibilidade.
- Tokens Tailwind espelham identidade visual corporativa.
- Modo escuro opt-in (via `ThemeProvider`, classe `.dark` na raiz).
- Componentes críticos: `DataTable`, `FormField`, `PageHeader`,
  `EmptyState`, `Dialog`, `Drawer`, `Toast`, `Combobox`, `DatePicker`,
  `TimePicker`, `CurrencyInput`, `PermissionGate`.

## Layout Padrão (AppLayout)

```
┌──────────────────────────────────────────────────────────────────┐
│  Topbar:  logo · busca global · notificações · usuário · IA 💬   │
├──────────┬───────────────────────────────────────────────────────┤
│          │                                                       │
│ Sidebar  │                 Conteúdo da página (Outlet)           │
│ modular  │                                                       │
│ por      │                                                       │
│ permissão│                                                       │
│          │                                                       │
└──────────┴───────────────────────────────────────────────────────┘
```

- Sidebar itens filtrados por `hasPermission()`.
- Ícone de IA fixo na topbar abre o `IaChatDrawer` (quando permissão
  `IA_ASSISTENTE_USAR`).

## Acessibilidade

- WCAG 2.1 AA como alvo.
- Todo input tem `label` associado.
- Navegação por teclado em tabelas e dialogs.
- `aria-live` para notificações/toasts.
- Contraste mínimo 4.5:1.

## Performance

- Code splitting por rota (`React.lazy` + `Suspense`).
- `React.memo` apenas em componentes pesados comprovados por profiling.
- Imagens em WebP/AVIF via CDN.
- Bundle-analyzer checked no CI; budget por rota (< 250 KB gzip).

## `.env.example`

```
VITE_API_BASE_URL=https://app.dominio.com.br/api/v1
VITE_APP_NAME=Agenda Comercial
VITE_SENTRY_DSN=
```

## Build e Deploy

- `npm run build` gera `dist/` estático.
- Nginx serve `dist/` com `try_files $uri /index.html` (SPA fallback).
- Cache agressivo de assets com hash; `index.html` sem cache.
