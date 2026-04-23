# 05. Estrutura do Backend — Spring Boot

## Stack

- **Java 21** (LTS).
- **Spring Boot 3.3.x**.
- **Spring Modules**: Web, Security, Data JPA, Validation, Actuator, Cache.
- **Hibernate 6.x**.
- **Driver SQL Server**: `com.microsoft.sqlserver:mssql-jdbc:12.x`.
- **Migrations**: Flyway.
- **Observabilidade**: Micrometer + Prometheus + OpenTelemetry.
- **Testes**: JUnit 5, Mockito, Testcontainers (SQL Server em container).
- **Auth**: JWT via `io.jsonwebtoken:jjwt` + `spring-security`.
- **OpenAPI**: `springdoc-openapi-starter-webmvc-ui`.
- **IA**: `com.anthropic:anthropic-java-sdk` (cliente oficial Claude API).
- **Build**: Maven (configurável para Gradle).

## Estrutura de Pastas (Multi-Módulo Maven)

```
backend/
├── pom.xml                                # Parent POM
├── README.md
├── app/                                   # Módulo executável
│   ├── pom.xml
│   └── src/
│       ├── main/
│       │   ├── java/br/com/empresa/agenda/
│       │   │   └── AgendaApplication.java
│       │   └── resources/
│       │       ├── application.yml
│       │       ├── application-dev.yml
│       │       ├── application-hml.yml
│       │       ├── application-prd.yml
│       │       ├── db/migration/          # Flyway scripts
│       │       │   └── V001__baseline.sql
│       │       ├── ai/prompts/
│       │       │   ├── agenda_analise.v1.md
│       │       │   └── diagnostico_comercial.v1.md
│       │       └── logback-spring.xml
│       └── test/
├── core/                                  # Cross-cutting
│   └── src/main/java/br/com/empresa/agenda/core/
│       ├── config/
│       │   ├── JpaConfig.java
│       │   ├── ErpReadOnlyDataSourceConfig.java
│       │   ├── SecurityConfig.java
│       │   ├── OpenApiConfig.java
│       │   ├── CacheConfig.java
│       │   └── ObjectMapperConfig.java
│       ├── domain/
│       │   ├── BaseEntity.java
│       │   ├── AuditableEntity.java
│       │   └── DomainException.java
│       ├── error/
│       │   ├── GlobalExceptionHandler.java  # @ControllerAdvice → RFC 7807
│       │   ├── BusinessException.java
│       │   ├── NotFoundException.java
│       │   └── ConflictException.java
│       ├── util/
│       │   ├── Cpf.java
│       │   ├── Cnpj.java
│       │   └── MoneyUtils.java
│       └── web/
│           ├── ApiPage.java                 # DTO de paginação
│           └── CorrelationIdFilter.java
├── security/                              # Módulo de segurança
│   └── src/main/java/.../security/
│       ├── jwt/
│       │   ├── JwtService.java
│       │   ├── JwtAuthenticationFilter.java
│       │   └── JwtProperties.java
│       ├── rbac/
│       │   ├── Permissao.java              # enum
│       │   └── PermissaoEvaluator.java
│       ├── auth/
│       │   ├── AuthController.java         # /api/v1/auth/*
│       │   ├── AuthService.java
│       │   ├── LoginRequest.java
│       │   ├── TokenResponse.java
│       │   └── RefreshTokenService.java
│       └── user/
│           ├── UsuarioController.java
│           ├── UsuarioService.java
│           ├── UsuarioRepository.java
│           ├── UsuarioEntity.java
│           └── dto/
├── audit/                                 # Auditoria transversal
│   └── src/main/java/.../audit/
│       ├── AuditLogEntity.java
│       ├── AuditLogRepository.java
│       ├── AuditService.java
│       ├── AuditAspect.java               # @Audited
│       ├── Audited.java                   # annotation
│       └── AuditableEntityListener.java   # JPA listener
├── cadastro/                              # Representante, Comprador, Marca...
│   └── src/main/java/.../cadastro/
│       ├── representante/
│       │   ├── RepresentanteController.java
│       │   ├── RepresentanteService.java
│       │   ├── RepresentanteRepository.java
│       │   ├── RepresentanteEntity.java
│       │   ├── RepresentanteMapper.java
│       │   └── dto/
│       │       ├── RepresentanteRequest.java
│       │       └── RepresentanteResponse.java
│       ├── comprador/
│       ├── marca/
│       ├── contato/
│       ├── categoria/
│       └── departamento/
├── agenda/                                # Agendamentos
│   └── src/main/java/.../agenda/
│       ├── AgendamentoController.java
│       ├── AgendamentoService.java
│       ├── AgendamentoRepository.java
│       ├── AgendamentoEntity.java
│       ├── conflito/
│       │   └── ConflitoAgendaChecker.java
│       ├── recorrencia/
│       │   └── RruleExpander.java
│       └── dto/
├── comercial/                             # Pedidos, Solicitações, Metas, Verbas
│   └── src/main/java/.../comercial/
│       ├── pedido/
│       │   ├── PedidoController.java
│       │   ├── PedidoService.java
│       │   ├── PedidoRepository.java
│       │   ├── PedidoEntity.java
│       │   ├── PedidoItemEntity.java
│       │   ├── regras/
│       │   │   ├── CalculoPedidoStrategy.java
│       │   │   ├── ValidadorDescontoMarca.java
│       │   │   └── ValidadorAcordoVerba.java
│       │   └── eventos/
│       │       └── PedidoCriadoEvent.java
│       ├── solicitacao/
│       ├── sugestao/
│       ├── meta/
│       ├── acordoverba/
│       └── promocao/
├── evento/                                # Eventos e treinamentos
│   └── src/main/java/.../evento/
│       ├── EventoController.java
│       ├── TreinamentoController.java
│       └── ...
├── diario/                                # Registro do comprador
│   └── src/main/java/.../diario/
│       ├── RegistroCompradorController.java
│       └── ...
├── scanner/                               # Scanner de cartões
│   └── src/main/java/.../scanner/
│       ├── ScannerController.java
│       ├── OcrService.java                # delega Claude vision
│       └── CartaoExtractor.java
├── notificacao/
│   └── src/main/java/.../notificacao/
│       ├── NotificacaoService.java
│       ├── canal/
│       │   ├── EmailCanal.java
│       │   ├── WhatsAppCanal.java
│       │   └── InAppCanal.java
│       └── ...
├── parametro/
│   └── src/main/java/.../parametro/
│       ├── ParametroController.java
│       ├── ParametroService.java
│       └── ...
├── integracao/                            # ERP + sistemas externos
│   └── src/main/java/.../integracao/
│       ├── erp/
│       │   ├── ErpReadOnlyRepository.java  # JdbcTemplate dedicado
│       │   ├── ErpProdutoView.java
│       │   ├── ErpCompradorView.java
│       │   ├── ErpFaturamentoView.java
│       │   └── ErpPedidoSender.java        # grava outbox
│       ├── outbox/
│       │   ├── OutboxEntity.java
│       │   ├── OutboxRepository.java
│       │   └── OutboxProcessor.java        # @Scheduled
│       └── whatsapp/
├── ia/                                    # Módulo de IA
│   └── src/main/java/.../ia/
│       ├── AssistenteController.java      # /api/v1/ia/assistente
│       ├── AssistenteService.java
│       ├── PromptTemplateService.java
│       ├── ContextoBuilder.java
│       ├── casosuso/
│       │   ├── CasoUso.java               # enum
│       │   ├── AgendaAnaliseHandler.java
│       │   ├── DiagnosticoComercialHandler.java
│       │   ├── SugestaoAcaoHandler.java
│       │   └── ResumoCompradorHandler.java
│       ├── cliente/
│       │   ├── ClaudeClient.java
│       │   └── ClaudeProperties.java
│       ├── seguranca/
│       │   ├── PiiSanitizer.java
│       │   └── PermissaoIaGuard.java
│       └── log/
│           ├── IaLogEntity.java
│           └── IaLogRepository.java
├── relatorio/
│   └── src/main/java/.../relatorio/
│       ├── RelatorioController.java
│       ├── RelatorioService.java
│       └── exportador/
│           ├── ExcelExportador.java
│           └── PdfExportador.java
└── ops/
    └── src/main/java/.../ops/
        ├── HealthController.java           # /api/v1/ops/health
        ├── InfoController.java
        └── FeatureFlagController.java
```

## Convenções de Camadas

| Camada | Regras |
|--------|--------|
| `controller` | Apenas mapeia HTTP ↔ DTO. Nunca contém `if` de regra. Sempre `@PreAuthorize`. |
| `service` | Onde vivem regras de negócio. Sempre `@Transactional` explícito. |
| `repository` | Interface Spring Data JPA + métodos de consulta. Queries complexas em `@Query` ou `JdbcTemplate`. |
| `domain` | Entidades ricas (podem conter métodos de invariante), value objects, enums. |
| `dto` | Request/Response imutáveis (Java `record`). `@Valid` na entrada. |
| `mapper` | MapStruct para conversão entidade ↔ DTO. |
| `integration` | Adapters para sistemas externos. DataSource dedicado para `erp_ro`. |
| `security` | Filters, JwtService, PermissaoEvaluator. Não depende de outras camadas de negócio. |
| `audit` | Aspect + annotation + service. Aplicação transparente. |
| `ai` | Isolado; não chamado diretamente por outros services; entra via `AssistenteService`. |

## Tratamento de Erros

`GlobalExceptionHandler` (`@RestControllerAdvice`) converte exceções em
respostas padrão RFC 7807:

| Exceção | HTTP | Tipo |
|---------|------|------|
| `NotFoundException` | 404 | `/errors/not-found` |
| `BusinessException` | 422 | `/errors/business` |
| `ConflictException` | 409 | `/errors/conflict` |
| `AccessDeniedException` | 403 | `/errors/access-denied` |
| `MethodArgumentNotValidException` | 400 | `/errors/validation` (com `errors[]`) |
| `DataIntegrityViolationException` | 409 | `/errors/integrity` |
| `Exception` (fallback) | 500 | `/errors/internal`, com `traceId` |

Todos os erros incluem `traceId` (correlation id) para facilitar
cross-reference com logs.

## `application.yml` (trecho)

```yaml
spring:
  application:
    name: agenda-backend
  datasource:
    url: ${DB_URL}
    username: ${DB_USER}
    password: ${DB_PASS}
    hikari:
      maximum-pool-size: 20
      minimum-idle: 5
      connection-timeout: 5000
  jpa:
    hibernate.ddl-auto: validate
    open-in-view: false
    properties:
      hibernate.jdbc.batch_size: 50
      hibernate.order_inserts: true
  flyway:
    enabled: true
    locations: classpath:db/migration
    schemas: seguranca,cadastro,agenda,comercial,evento,auditoria,ia,integracao,config

app:
  jwt:
    issuer: agenda-backend
    access-ttl: PT15M
    refresh-ttl: P30D
    secret: ${JWT_SECRET}
  erp:
    datasource:
      url: ${ERP_DB_URL}
      username: ${ERP_DB_USER}
      password: ${ERP_DB_PASS}
  ai:
    enabled: true
    provider: anthropic
    model: claude-sonnet-4-6
    api-key: ${ANTHROPIC_API_KEY}
    prompt-caching: true
    max-tokens: 2048
  cors:
    allowed-origins:
      - https://app.dominio.com.br
      - https://hml.dominio.com.br
```

## Multi-DataSource (ERP read-only)

```java
@Configuration
public class ErpReadOnlyDataSourceConfig {

  @Bean @ConfigurationProperties("app.erp.datasource")
  public DataSource erpDataSource() {
    return DataSourceBuilder.create().build();
  }

  @Bean
  public JdbcTemplate erpJdbc(@Qualifier("erpDataSource") DataSource ds) {
    JdbcTemplate t = new JdbcTemplate(ds);
    t.setQueryTimeout(10);      // hard limit em segundos
    return t;
  }
}
```

Credencial do `erpDataSource` é `svc_agenda_erp_ro` — apenas `SELECT` nas
views do schema `erp_ro`. Nenhum `@Transactional` compartilha os dois
DataSources — são transações independentes.

## Estilo de Código

- **Imutabilidade** por padrão (Java `record`, `final`).
- **Lombok** *evitado* — preferir `record` e construtores explícitos.
- **Validação** via `jakarta.validation` (`@Valid`, `@NotBlank`, custom).
- **Logs**: SLF4J com MDC (`correlationId`, `userId`).
- **Nunca retornar entidades JPA** da controller — sempre DTO.
- **Nunca usar `@ManyToMany`** bidirecional em entidades grandes — usar
  tabela de associação explícita.

## Dependências Maven (trecho)

```xml
<dependencies>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-web</artifactId>
  </dependency>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-data-jpa</artifactId>
  </dependency>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-security</artifactId>
  </dependency>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-validation</artifactId>
  </dependency>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-actuator</artifactId>
  </dependency>
  <dependency>
    <groupId>com.microsoft.sqlserver</groupId>
    <artifactId>mssql-jdbc</artifactId>
  </dependency>
  <dependency>
    <groupId>org.flywaydb</groupId>
    <artifactId>flyway-sqlserver</artifactId>
  </dependency>
  <dependency>
    <groupId>io.jsonwebtoken</groupId>
    <artifactId>jjwt-impl</artifactId>
  </dependency>
  <dependency>
    <groupId>org.mapstruct</groupId>
    <artifactId>mapstruct</artifactId>
  </dependency>
  <dependency>
    <groupId>org.springdoc</groupId>
    <artifactId>springdoc-openapi-starter-webmvc-ui</artifactId>
  </dependency>
  <dependency>
    <groupId>io.micrometer</groupId>
    <artifactId>micrometer-registry-prometheus</artifactId>
  </dependency>
  <dependency>
    <groupId>com.anthropic</groupId>
    <artifactId>anthropic-java</artifactId>
  </dependency>
</dependencies>
```
