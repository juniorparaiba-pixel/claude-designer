# 07. Segurança e Controle de Acesso

## Modelo de Autenticação

### JWT com Access + Refresh

| Token | TTL | Armazenamento | Conteúdo |
|-------|-----|---------------|----------|
| Access | 15 minutos | Memória do cliente (Zustand) | `sub`, `name`, `perfis[]`, `permissoes[]`, `repId?`, `iss`, `iat`, `exp`, `jti` |
| Refresh | 30 dias | Cookie **httpOnly + Secure + SameSite=Strict** | `sub`, `jti`, `iat`, `exp` |

- Assinatura **HS512** (chave 512 bits em `JWT_SECRET`, rotacionável).
- Todo refresh token é **persistido** em `seguranca.refresh_token`. Revogação é
  efetiva imediatamente via blacklist do `jti`.
- Rotação: a cada `/auth/refresh`, emite novo refresh + revoga o anterior.
- Reuso detectado (mesmo `jti` usado duas vezes) ⇒ **revoga todas as sessões**
  do usuário + alerta de segurança.

### Fluxo de Login

```
POST /api/v1/auth/login  { email, senha }
  ↓
- Hash BCrypt (cost 12) validado.
- Tentativas erradas: 5 → bloqueio por 15 min (incremental).
- Se sucesso → emite access + refresh.
- Refresh → Set-Cookie httpOnly /api/v1/auth
- Response → { accessToken, user, perfis, permissoes }
- AuditLog(LOGIN, SUCESSO/ERRO).
```

### MFA (v2)

- TOTP (Google Authenticator/Authy).
- `mfa_secret` criptografado em repouso (AES-GCM, chave derivada do
  `MASTER_KEY` do ambiente).
- Obrigatório para perfis `ADMIN` e opcional para demais.

### Recuperação de Senha

- `POST /auth/forgot` emite token de uso único com TTL 30 min.
- Enviado por e-mail; link com JWT curto assinado apenas para esse fluxo.
- `POST /auth/reset` exige token válido + nova senha (política abaixo).

### Política de Senha

- Mínimo 10 caracteres.
- Pelo menos 1 maiúscula, 1 minúscula, 1 dígito, 1 símbolo.
- Histórico das últimas 5 senhas (não pode repetir).
- Expiração opcional (parâmetro `seguranca.senha_expira_dias`, padrão desligado
  para representantes, 90 dias para admins).

---

## Modelo de Autorização

### RBAC (papel) + ACL (ação) + Escopo (dados)

**Três camadas combinadas**:

1. **Perfil de Acesso** (RBAC) → conjunto de `permissões` (strings).
2. **Permissão** → controla `módulo + ação` (`PEDIDO_CRIAR`, `COMPRADOR_EXCLUIR`).
3. **Escopo de Dados** (ABAC leve) → restringe *quais registros* o usuário vê
   (ex.: representante vê apenas seus próprios agendamentos).

### Catálogo de Permissões (seed)

```
MODULO      | AÇÃO          | CÓDIGO
------------+---------------+---------------------------
AGENDA      | VER_PROPRIA   | AGENDA_VER_PROPRIA
AGENDA      | VER_EQUIPE    | AGENDA_VER_EQUIPE
AGENDA      | VER_TODOS     | AGENDA_VER_TODOS
AGENDA      | CRIAR         | AGENDA_CRIAR
AGENDA      | EDITAR_PROPRIA| AGENDA_EDITAR_PROPRIA
AGENDA      | EDITAR_OUTROS | AGENDA_EDITAR_OUTROS
AGENDA      | SOBREPOR      | AGENDA_SOBREPOR
PEDIDO      | VER           | PEDIDO_VER
PEDIDO      | CRIAR         | PEDIDO_CRIAR
PEDIDO      | APROVAR       | PEDIDO_APROVAR
PEDIDO      | CANCELAR      | PEDIDO_CANCELAR
PEDIDO      | EXPORTAR      | PEDIDO_EXPORTAR
COMPRADOR   | VER           | COMPRADOR_VER
COMPRADOR   | CRIAR         | COMPRADOR_CRIAR
COMPRADOR   | EDITAR        | COMPRADOR_EDITAR
COMPRADOR   | EXCLUIR       | COMPRADOR_EXCLUIR
REPRESENTANTE|  ...          | REPRESENTANTE_*
MARCA       | ...           | MARCA_*
SOLICITACAO | ...           | SOLICITACAO_*
EVENTO      | ...           | EVENTO_*
TREINAMENTO | ...           | TREINAMENTO_*
DIARIO      | VER_PROPRIO   | DIARIO_VER_PROPRIO
DIARIO      | VER_TODOS     | DIARIO_VER_TODOS
DIARIO      | CRIAR         | DIARIO_CRIAR
SCANNER     | USAR          | SCANNER_USAR
RELATORIO   | OPERACIONAL   | RELATORIO_OPERACIONAL
RELATORIO   | GERENCIAL     | RELATORIO_GERENCIAL
RELATORIO   | EXECUTIVO     | RELATORIO_EXECUTIVO
RELATORIO   | EXPORTAR      | RELATORIO_EXPORTAR
PARAMETRO   | VER           | PARAMETRO_VER
PARAMETRO   | EDITAR        | PARAMETRO_EDITAR
USUARIO     | ...           | USUARIO_*
PERFIL      | ...           | PERFIL_*
IA          | ASSISTENTE_USAR          | IA_ASSISTENTE_USAR
IA          | DIAGNOSTICO_COMERCIAL    | IA_DIAGNOSTICO_COMERCIAL
IA          | EXPORTAR_CONTEXTO        | IA_EXPORTAR_CONTEXTO
AUDITORIA   | CONSULTAR     | AUDITORIA_CONSULTAR
```

### Perfis de Exemplo (seed)

| Perfil | Permissões chave |
|--------|------------------|
| `REPRESENTANTE_PADRAO` | `AGENDA_*_PROPRIA`, `PEDIDO_VER/CRIAR`, `DIARIO_*`, `SCANNER_USAR`, `IA_ASSISTENTE_USAR` |
| `REPRESENTANTE_SENIOR` | acima + `RELATORIO_OPERACIONAL` |
| `GERENTE_COMERCIAL` | `AGENDA_VER_EQUIPE`, `PEDIDO_APROVAR`, `RELATORIO_GERENCIAL`, `META_*` |
| `DIRETOR` | `*_VER`, `RELATORIO_EXECUTIVO`, `IA_DIAGNOSTICO_COMERCIAL` |
| `ADMIN` | Todas exceto `PEDIDO_CRIAR` |
| `COMPRADOR` | `SOLICITACAO_VER/CRIAR`, `EVENTO_VER` |

### Escopo de Dados — regras

| Entidade | Regra para `REPRESENTANTE_PADRAO` |
|----------|-----------------------------------|
| `Agendamento` | `representante_id = usuario.representante_id` |
| `Pedido` | idem |
| `Comprador` | Apenas compradores onde há `Agendamento` ou `Pedido` do representante |
| `RegistroComprador` | `representante_id = usuario.representante_id` |

| Entidade | Regra para `GERENTE_COMERCIAL` |
|----------|-------------------------------|
| `Agendamento` / `Pedido` | `representante_id IN (equipe do gerente)` |

**Implementação**: via `@Filter` Hibernate ou `Specification` dinâmica
construída a partir do `SecurityContext`. **Toda query que lista registros de
negócio sensíveis** passa por `ScopeAppender` centralizado.

---

## Implementação no Spring Security

```java
@Bean
SecurityFilterChain chain(HttpSecurity http, JwtAuthenticationFilter jwt) throws Exception {
  http.csrf(c -> c.disable())
      .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
      .authorizeHttpRequests(a -> a
          .requestMatchers("/api/v1/auth/**", "/actuator/health", "/api/docs/**").permitAll()
          .anyRequest().authenticated())
      .addFilterBefore(jwt, UsernamePasswordAuthenticationFilter.class)
      .exceptionHandling(e -> e
          .authenticationEntryPoint(new Http401EntryPoint())
          .accessDeniedHandler(new Http403AccessDeniedHandler()));
  return http.build();
}
```

No controller:

```java
@PostMapping
@PreAuthorize("hasAuthority('PEDIDO_CRIAR')")
public ResponseEntity<PedidoResponse> criar(@Valid @RequestBody PedidoRequest req) { ... }

@GetMapping("/{id}")
@PreAuthorize("hasAuthority('PEDIDO_VER') and @pedidoScope.podeVer(#id, principal)")
public PedidoResponse ver(@PathVariable UUID id) { ... }
```

`pedidoScope` é um `@Component` que aplica as regras de escopo.

---

## Headers de Segurança (Nginx + Spring)

```
Strict-Transport-Security: max-age=31536000; includeSubDomains; preload
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: strict-origin-when-cross-origin
Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; connect-src 'self' https://api.anthropic.com
Permissions-Policy: geolocation=(), microphone=(), camera=(self)
```

> `camera=(self)` para permitir o scanner de cartões.

CSP `unsafe-inline` em `style-src` é temporário — remover após migrar
estilos Tailwind para nonce-based.

---

## Proteções Específicas

- **CORS**: apenas origens conhecidas (`app.dominio.com.br`, `hml.*`).
- **Rate limit** (Nginx + Spring):
  - `/auth/login`: 10 req/min por IP.
  - `/auth/refresh`: 30 req/min por usuário.
  - `/api/v1/*`: 120 req/min por usuário.
- **Lockout** por tentativas de login (5 → 15 min progressivo até 24 h).
- **CSRF**: não aplicável a APIs stateless com JWT em header; ativa apenas
  para cookie de refresh.
- **SQL Injection**: impossível via JPA parametrizado; `JdbcTemplate`
  sempre usa `?`.
- **XSS**: React escapa por padrão; proibir `dangerouslySetInnerHTML`;
  sanitizar HTML recebido (DOMPurify) caso necessário.
- **Upload**: validar MIME + magic bytes + tamanho máximo (10 MB);
  armazenar em bucket sem execução; nome gerado (UUID).
- **Mass assignment**: DTOs explícitos sem `@ModelAttribute` em objetos
  de domínio.

---

## Auditoria de Acesso

Registros mínimos em `auditoria.audit_log`:

| Evento | Severidade |
|--------|-----------|
| Login sucesso | INFO |
| Login falha | WARN (inclui IP) |
| Lockout | ALERT |
| Refresh token reuso | CRITICAL |
| Permissão negada | WARN |
| Alteração de perfil/usuário | INFO |
| Leitura de dados sensíveis (CPF/CNPJ em bulk, exportação) | INFO |
| Consulta de IA | INFO (com `caso_uso`) |

Queries de auditoria em `/api/v1/auditoria/consultar` (perfil `AUDITORIA_CONSULTAR`).

---

## LGPD

- **Base legal**: execução de contrato (funcionários) + legítimo interesse
  (compradores B2B).
- **Direitos do titular**:
  - Acesso: endpoint `/api/v1/lgpd/export` (ZIP JSON).
  - Correção: via suporte + auditoria.
  - Eliminação: soft delete + anonimização após retenção legal.
- **Minimização**: não armazenar dados desnecessários; evitar CPF em logs.
- **DPO**: e-mail configurado em parâmetro para alertas automáticos.
- **Criptografia em repouso**: TDE no SQL Server + coluna `mfa_secret` em AES.
- **Em trânsito**: TLS 1.2+ obrigatório.

---

## Gestão de Segredos

| Segredo | Onde | Rotação |
|---------|------|---------|
| `JWT_SECRET` | `/etc/agenda/env` (chmod 600) | 90 dias |
| `DB_PASS` / `ERP_DB_PASS` | idem | 90 dias |
| `ANTHROPIC_API_KEY` | idem | 90 dias ou em rotação de projeto |
| `MASTER_KEY` (criptografia) | Hashicorp Vault ou `/etc/agenda/keys` | 1 ano |

Nunca commitar segredos. `.env.example` documenta as chaves, nunca valores.

---

## Hardening do SQL Server

- Nenhum serviço usa `sa`.
- Login do app tem apenas permissões mínimas nos schemas alvo.
- `xp_cmdshell` desabilitado.
- `CONTROL SERVER` apenas para DBA.
- Backups criptografados (AES-256).
- Auditoria nativa do SQL Server ligada para `LOGIN_*` e `DDL`.
