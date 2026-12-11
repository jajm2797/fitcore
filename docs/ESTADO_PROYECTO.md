# Estado del Proyecto — FitCore

_Última actualización: 2026-12-10_

## Stack
| Capa | Tecnología |
|---|---|
| Móvil | Flutter (Feature-First + Clean Architecture) |
| API | Go 1.27, chi, GORM, JWT, Google Sign-In, Gemini (genai) |
| BD | PostgreSQL 17 (dev: docker; prod objetivo: Neon) |
| Infra | Docker Compose (dev), Dockerfile multi-stage (prod), GitHub Actions + Render (planeado) |

## Decisiones vigentes
- IDs: **UUIDv7** en todas las PK. Migraciones SQL versionadas.
- Autenticación: **Google Sign-In + JWT** (sustituye el login email/contraseña descrito originalmente en CU-01 del PDF de arranque).
- Entidades de dominio sin etiquetas GORM; modelos de persistencia separados.
- Documento fuente: `docs/Documentación de Arranque - App Fitness (Flutter + Go + PostgreSQL).pdf`.

## Progreso
| Área | Estado |
|---|---|
| Monorepo, .gitattributes, .gitignore, docker-compose | ✅ Hecho |
| Backend: esqueleto hexagonal + `GET /api/v1/health` (Handler→UseCase→Repository→PostgreSQL) | ✅ Hecho |
| Backend: modelo base GORM con UUIDv7 | ✅ Hecho |
| Migración `000001_create_users_table` + runner golang-migrate (iofs embebido, `cmd/migrate`, auto-run al iniciar la API; `MIGRATE_ON_START=false` lo desactiva) | ✅ Hecho (el resto del esquema pendiente) |
| `UserModel` GORM (+ entidad de dominio `user` sin GORM) | ✅ Hecho |
| Mobile: proyecto Flutter real (`com.fitcore.fitcore_mobile`, Android) + estructura Feature-First restaurada | ✅ Hecho |
| Sprint 1 — Android nativo, `User`, Google Sign-In + JWT (CU-01 backend, CU-02 `GET /users/me`) | ✅ Cerrado y auditado en backend + Android nativo (UI Flutter de login pendiente para Sprint 2) |
| CU-02 … CU-15 (MVP) | ⬜ Pendiente (CU-01 y CU-02 parciales, ver Sprint 1) |
| CU-16, CU-17 (Fase 2) | ⬜ Backlog |
| CI/CD (GitHub Actions, golangci-lint) | ⬜ Pendiente |

## Próximos pasos sugeridos
1. Flutter: pantalla de login (Google Sign-In → `POST /auth/google`), `flutter_secure_storage`, interceptor Dio con refresh, `core/theme` (skills frontend-design / ui-ux-pro-max).
2. Configurar `GOOGLE_CLIENT_ID` real (Google Cloud) y probar el flujo extremo a extremo.
3. Migraciones del resto del modelo de datos (ver PDF) y CU-02/03/04.

## Verificación Sprint 0 (2026-12-10)
- **Flutter**: `flutter create . --org com.fitcore --project-name fitcore_mobile --platforms android`; `lib/core` y `lib/features/*` restaurados. Dependencias añadidas: flutter_bloc, equatable, dio, get_it, dartz, google_sign_in, flutter_secure_storage, health, flutter_local_notifications, fl_chart, google_fonts. `flutter pub get` OK; `flutter analyze`: **No issues found**.
- **Docker**: `docker compose up -d --build` → `fitcore-db` (postgres:17-alpine) **healthy**, `fitcore-api` (air) up.
- **Health real**: `GET http://localhost:8080/api/v1/health` → **200 OK** `{"status":"ok","database":"up"}` contra PostgreSQL real.
- **Corrección**: el puerto 5432 del host estaba ocupado por otro contenedor (`go-venfintech-postgresdb-1`); el puerto publicado de la BD ahora es `${DB_PORT:-5433}` (en `docker-compose.yml`, `.env.example`). La API sigue usando `db:5432` internamente.
- `go vet` y `go test ./...` OK. Pendiente: commit tras dictamen de auditoría.

## Correcciones de auditoría Sprint 0 (2026-12-10)
1. **Migraciones**: `backend/migrations/000001_create_users_table.{up,down}.sql` (id UUID PK sin DEFAULT, email, full_name, avatar_url, auth_provider con CHECK google/local, google_sub UNIQUE, timestamps, deleted_at + índice). Runner en `internal/infrastructure/persistence/migrator` (golang-migrate + iofs + driver postgres, con advisory lock), `cmd/migrate` y ejecución automática al arrancar la API. Verificado en el contenedor `db`:
```
 Schema |       Name        | Type  |  Owner
 public | schema_migrations | table | fitcore
 public | users             | table | fitcore
```
   `\d users` muestra las 9 columnas, `idx_users_deleted_at`, UNIQUE en email y google_sub y `users_auth_provider_check`; `schema_migrations` = versión 1, dirty=false. Health sigue en 200 tras el arranque con migraciones.
2. **Modelo GORM**: `model.UserModel` (embebe `Base` UUIDv7, `AuthProvider` `default:'google'`, `GoogleSub` `uniqueIndex`, `DeletedAt` indexado). `internal/domain` sin imports ni tags de GORM.
3. **Estructura en Git**: `.gitkeep` en todas las carpetas vacías de `/backend` y `/mobile/lib`.

## Sprint 1 — Android, User y Auth (2026-12-10) — ✅ Cerrado
**A. Android (`mobile/android`)**: `minSdk = 26`, `targetSdk = 36`, `isCoreLibraryDesugaringEnabled = true` + `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")`. `MainActivity` extiende `FlutterFragmentActivity`. Manifest: INTERNET, CAMERA, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM, `health.READ_STEPS/READ_HEART_RATE/READ_ACTIVE_CALORIES_BURNED/READ_SLEEP`, `<queries>` con `<package android:name="com.google.android.apps.healthdata" />`, `intent-filter` `androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE` y `activity-alias` `VIEW_PERMISSION_USAGE` (Android 14+). Gradle configurado con `org.gradle.java.home` hacia el JBR JDK 17 de Android Studio y `mobile/android/build/` excluido en `.gitignore`. `flutter analyze`: sin errores; `flutter build apk --debug`: **OK**.

**B. Dominio y persistencia**: `domain/entity` (`User`, `RefreshToken`), `domain/repository` (`UserRepository`, `RefreshTokenRepository`), `domain/errors.go` (`ErrUserNotFound`, `ErrInvalidCredentials`, `ErrInvalidGoogleToken`, `ErrUnauthorized`). Sin imports/tags GORM en `domain` ni `application`. GORM: `PrimaryKey` (UUIDv7 en `BeforeCreate`) embebido en `Base`; `UserModel` y `RefreshTokenModel` con mappers `ToDomain`/`FromDomain`; `PostgresUserRepository` y `PostgresRefreshTokenRepository` (`Revoke` verifica `RowsAffected == 0` devolviendo `domain.ErrUnauthorized` para cerrar condiciones de carrera en rotación concurrente). Se eliminó el paquete provisional `domain/user`. Migración `000002_create_refresh_tokens_table` aplicada (`schema_migrations` v2, FK `ON DELETE CASCADE`, índice por `user_id`).

**C. Auth**: `security.GoogleTokenVerifier` (`idtoken.Validate` + exige `sub`, email y `email_verified`), `security.JWTProvider` (HS256, access 15 min, refresh 7 d con `jti` UUIDv7, claim `typ` para impedir usar un token por otro, rechaza `alg=none`). Casos de uso: `AuthenticateWithGoogleUseCase` (busca por `google_sub`, luego `email` y vincula; crea con UUIDv7; actualiza nombre/avatar; guarda **solo el hash SHA-256** del refresh), `RefreshSessionUseCase` (rotación atómica: revoca el presentado; reutilizar o concurrir sobre uno revocado → 401), `GetCurrentUserUseCase`. HTTP: `POST /api/v1/auth/google`, `POST /api/v1/auth/refresh`, `GET /api/v1/users/me` (middleware `Auth` con Bearer → `user_id` en contexto). Errores JSON `{"error":{"code","message"}}`; errores internos no se filtran. `JWT_SECRET` ahora es obligatorio; `GOOGLE_CLIENT_ID` vacío → advertencia y `/auth/google` rechaza todo.

**D. Pruebas**: `go vet ./...` y `go test -count=1 -v ./...` en verde (use cases incluyendo doble revocación y condición de carrera, JWT con TTL de 7 días, modelos/mappers/UUIDv7, handlers y middleware con fakes). Test de integración `TestPostgresRepositories` (se activa con `TEST_DATABASE_URL`) **PASS** contra PostgreSQL real: UUIDv7 en `Create`, búsquedas, `Update`, tokens y doble revocación (`ErrUnauthorized`). Humo HTTP en el stack Docker: `/auth/google` y `/auth/refresh` con tokens inválidos → 401; `/users/me` sin token → 401.

**E. Cierre de auditoría Sprint 1**:
1. Race condition en `PostgresRefreshTokenRepository.Revoke` cerrada (`RowsAffected == 0` → `domain.ErrUnauthorized`) + tests unitarios y de integración.
2. `RefreshTokenTTL` alineado a 7 días (`7 * 24 * time.Hour`) conforme a CU-01 y `GEMINI.md`.
3. Health Connect Android completado (`FlutterFragmentActivity` y visibilidad de paquete `com.google.android.apps.healthdata` en `<queries>`).
4. Gradle fijado a JDK 17 (`Android Studio\jbr`) en `mobile/android/gradle.properties` y `mobile/android/build/` añadido a `.gitignore` y limpiado del disco.
5. Directrices obligatorias añadidas a `GEMINI.md` (código/comentarios/commits 100 % en inglés y flujo Git basado en ramas `feat/sprint-X-...` con PR desde Sprint 2). Commit de cierre de Sprint 1 publicado en `main`.

**Limitaciones conocidas**
- El flujo con un `id_token` real de Google **no se ha probado** (requiere `GOOGLE_CLIENT_ID` y un token válido); solo está cubierto con fakes.
- No hay endpoint de logout/revocación explícita todavía (el refresh se revoca al rotar).
- Puerto del host de la BD movido a `${DB_PORT:-54329}`: un PostgreSQL nativo de Windows también escuchaba en 5433 y respondía en su lugar.
