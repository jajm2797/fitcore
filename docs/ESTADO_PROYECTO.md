# Estado del Proyecto — FitCore

_Última actualización: 2026-12-14_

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
| Sprint 1 — Android nativo, `User`, Google Sign-In + JWT (CU-01 backend, CU-02 `GET /users/me`) | ✅ Cerrado y auditado |
| Sprint 2 — Antropometría & Cálculo Metabólico (Backend CU-03/04/05) + Sesión Google Sign-In/JWT, Login, Onboarding Biométrico y Resumen Metabólico (Mobile) | ✅ Listo para merge en rama `feat/sprint-2-anthropometry-auth-ui` (pendiente merge PR a `main`) |
| Sprint 3 — Nutrición diaria (registro manual + estimación por foto vía Gemini Vision API) e Hidratación (CU-06, CU-07, CU-09, CU-10) | ✅ Cerrado en `main` |
| Sprint 4 — Gráficas de evolución (`fl_chart`), módulo de entrenamientos/actividad física y corte diario en zona horaria local | ✅ Cerrado en `main` |
| Sprint 5 — Catálogo de alimentos por gramos (CU-06), platos frecuentes/favoritos (CU-07) y recordatorios inteligentes de hidratación (CU-10) | ✅ Cerrado en `main` |
| Sprint 6 — Catálogo de ejercicios por zona muscular (CU-11), rutina semanal (CU-12), sesión en vivo de sobrecarga progresiva (CU-13) y tracker de spinning (CU-14) | ✅ Cerrado en `main` |
| Sprint 7 — Sincronización con Android Health Connect (CU-15) y resumen semanal de adherencia con alertas de estancamiento (CU-16) | ✅ Implementado en `feat/sprint-7-health-connect-adherence` |
| Ronda UX/Bugfixes — Hoja de perfil reactiva en tema claro, acciones rápidas neutrales, permisos Android 13/14+ de hidratación, carga manual wearable, avatar Google y edición de perfil/metas | ✅ Cerrado en `main` |
| Sprint 8 — CU-17 Escáner de código de barras (Open Food Facts) y logo oficial de FitCore en Login | ✅ Implementado en `feat/cu17-barcode-scanner-and-login-logo` |
| Sprint 9 — Tutorial guiado (CU-30), alimentos frecuentes, OCR de tabla nutricional con Gemini, asistente calórico explicativo, rachas y estado de cold-start | ✅ Cerrado en `main` |
| Sprint 10 — Calendario semanal con anillos de adherencia, rachas e hitos/insignias, temporizador de descanso en segundo plano, media móvil de 7 días y fotos de progreso locales privadas | ✅ Implementado en `feat/sprint10-streak-rings-badges-rest-timer-photos` |
| Sprint 11 — Speed Dial FAB global (CU-31), registro de comida por voz con Gemini (speech_to_text + parse-text), horarios de comida y recordatorios (CU-33), recetas con cálculo por porción (CU-18) y copiar comidas de días anteriores (CU-19) | ✅ Implementado en `feat/sprint11-quick-actions-voice-and-schedules` |
| CU-17 (Fase 2) | ⬜ Backlog |
| CI/CD (GitHub Actions, golangci-lint) | ⬜ Pendiente |

## Próximos pasos sugeridos
1. Configurar `GOOGLE_CLIENT_ID` / `GOOGLE_SERVER_CLIENT_ID` real (Google Cloud) y validar el login de Google extremo a extremo en el emulador Pixel 7 Pro.
2. Revisar y fusionar el Pull Request de `feat/sprint-2-anthropometry-auth-ui` hacia `main`.
3. Sprint 3: Módulo de Nutrición & Escaneo IA con Gemini (CU-06, CU-07, CU-08, CU-09) + evolución histórica de peso con gráfica `fl_chart` (CU-05 UI).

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

## Sprint 2 — Antropometría, Cálculo Metabólico y Auth/Onboarding Mobile (2026-12-10) — ✅ Completado en `feat/sprint-2-anthropometry-auth-ui`
**A. Migraciones SQL (`backend/migrations`)**:
- `000003_create_user_biometrics_table.{up,down}.sql`: PK UUIDv7 sin `DEFAULT`, `user_id` `UNIQUE REFERENCES users(id) ON DELETE CASCADE`, `birth_date`, `biological_sex` (`male`/`female`), `height_cm > 0`, `activity_level` (`sedentary`..`very_active`), `goal_type` (`lose_fat`/`maintain`/`gain_muscle`), timestamps.
- `000004_create_weight_logs_table.{up,down}.sql`: PK UUIDv7, `user_id REFERENCES users(id) ON DELETE CASCADE`, `weight_kg > 0`, `body_fat_pct`, `waist_cm`, `notes`, `recorded_at`, `created_at` e índice compuesto `idx_weight_logs_user_recorded_at (user_id, recorded_at DESC)`.
- Aplicadas y verificadas en `fitcore-db` (`\dt`, `\d user_biometrics`, `\d weight_logs`, `schema_migrations` versión 4, `dirty=false`).

**B. Backend — Dominio, Persistencia GORM y Endpoints REST (`/api/v1/biometrics`)**:
- Dominio puro 100 % en inglés (`entity.UserBiometrics`, `entity.WeightLog`, `entity.MetabolicMetrics`, `domain.ValidationError`, `domain.ErrBiometricsNotFound`, `domain.ErrWeightLogNotFound`) sin etiquetas de persistencia/JSON.
- Servicio de dominio `service.MetabolicCalculator`: IMC + clasificación OMS (`underweight`, `normal`, `overweight`, `obese`), TMB (Mifflin-St Jeor `+5` / `-161`), TDEE (`1.2`–`1.9`), calorías objetivo (`-450` / `0` / `+300` con piso clínico de seguridad de `1200 kcal/día`) y reparto diario de proteínas/carbohidratos/grasas en gramos.
- Modelos GORM (`UserBiometricsModel`, `WeightLogModel`) con `BeforeCreate` UUIDv7, mappers explícitos `ToDomain`/`FromDomain` y repositorios PostgreSQL (`Upsert` con `ON CONFLICT (user_id)` preservando el UUIDv7 original).
- Rutas protegidas con `middleware.Auth`: `PUT /api/v1/biometrics/profile`, `GET /api/v1/biometrics/summary`, `POST /api/v1/biometrics/weights`, `GET /api/v1/biometrics/weights`.
- `go vet ./...` y `go test -count=1 -v ./...` (incluyendo `TestPostgresRepositories` contra PostgreSQL 17 real): **PASS**.

**C. Mobile — Sesión Auth/JWT, Sistema de Diseño Oscuro y Onboarding Biométrico (`/mobile`)**:
- `core/config`: `AppConfig` leyendo `--dart-define` (`API_BASE_URL` por defecto `http://10.0.2.2:8080/api/v1` y `GOOGLE_SERVER_CLIENT_ID`) e inyección de dependencias con `get_it` (`injection_container.dart`).
- `core/network`: `SecureTokenStorage` (`FlutterSecureStorage`) y `AuthInterceptor` sobre `Dio` con bloqueo single-flight (`Completer`) para refrescar tokens `401` concurrentes una sola vez contra `POST /auth/refresh` y reintentar las peticiones en cola.
- `core/theme`: identidad visual oscura de alto contraste estilo telemetría fisiológica (`AppColors`, `AppSpacing`, `AppRadii`, `AppMotion` con soporte `reduce motion`, Material 3, tipografía `Barlow Condensed` con cifras tabulares + `Barlow`, áreas táctiles ≥ 48 dp, iconos vectoriales sin emojis).
- Capas completas Clean Architecture para `features/auth` (`google_sign_in` v7 → `POST /auth/google`, `GET /users/me`, logout) y `features/anthropometry` (`MetabolicPreviewCalculator`, `AuthBloc`, `OnboardingBloc`).
- Pantallas implementadas: `SessionGatePage` (Splash), `LoginPage`, `BiometricOnboardingPage` (stepper de 3 pasos con barra de vista previa IMC/TDEE en tiempo real) y `MetabolicSummaryPage` (presupuesto calórico, IMC, TMB, TDEE, macros diarios y cierre de sesión).
- `flutter analyze`: **No issues found**; `flutter test` (unitarios de `AuthBloc`, `AuthInterceptor`, `OnboardingBloc` y widget tests de flujo completo y viewport compacto/reduced-motion): **PASS**.

**D. Ajustes de auditoría Sprint 2 (`feat/sprint-2-anthropometry-auth-ui`)**:
1. **Single-flight estricto en `AuthInterceptor._obtainFreshAccessToken`**: bloqueo síncrono de `_refreshCompleter` antes del primer `await` y lectura diferida de `readAccessToken()` dentro del bloque `try` (completando el `Completer` si una rotación previa ya actualizó el token). Test unitario reforzado con latencia simulada de Keystore (`5 ms`) y caso de reutilización de token ya rotado.
2. **Tokens, rangos biométricos y pull-to-refresh real en Mobile**: token semántico `AppColors.accentGlow` en `core/theme/app_tokens.dart` (cero hex hardcodeados en `TelemetryScaffold`); límites de sliders en `BiometricOnboardingPage` alineados con `BiometricBounds` (`100–250 cm` y `30–300 kg`); `RefreshIndicator.onRefresh` en `MetabolicSummaryPage` sincronizado con `authBloc.stream.firstWhere(...)` hasta finalizar `isRefreshing`.
3. **Validación UTF-8 y test anti-IDOR en Backend**: conteo por runas (`utf8.RuneCountInString(trimmed) > 500`) en `entity.WeightLog.Validate()` y subtests HTTP en `biometrics_test.go` verificando notas UTF-8 multibyte y aislamiento multi-tenant (Usuario B no puede leer ni mutar biometría/pesos del Usuario A).

**E. Cierre final Sprint 2 (`feat/sprint-2-anthropometry-auth-ui` — 2026-12-14) — ✅ Listo para merge**:
1. **Seguridad Android (`mobile/android`)**: `android:usesCleartextTraffic="true"` eliminado de `app/src/main/AndroidManifest.xml` y aislado únicamente en `app/src/debug/AndroidManifest.xml` para mantener HTTP plano (`10.0.2.2:8080`) solo en builds debug.
2. **Humanización de `MetabolicSummaryPage` y registro de peso**:
   - Tarjeta hero de progreso calórico diario (`0 / <target> kcal`, barra lineal de progreso y subtítulo `Te quedan <target> kcal para tu meta`) usando únicamente tokens semánticos de `core/theme/app_tokens.dart`.
   - Etiquetas humanizadas (`Índice corporal`, `Quema en reposo` / `Sin actividad física`, `Gasto diario estimado` / `Incluye tu actividad`) y barras de progreso para macronutrientes (`0 / <g> g`).
   - Fila de acciones rápidas: `Registrar peso` (modal bottom sheet con `WeightLogBloc` → `LogWeightUseCase` → `POST /api/v1/biometrics/weights`, validando `30–300 kg`, % grasa opcional `1–75 %` y notas `<= 500` caracteres, con refresco en vivo del resumen) y acciones `Registrar comida`, `Registrar agua`, `Registrar actividad` con snackbar `Disponible en Sprint 3`.
3. **Verificación completa**: `go vet ./...` y `go test -count=1 ./...` (con timestamp dinámico en `biometrics_test.go`) en verde; `flutter analyze` (`No issues found`) y `flutter test` (16/16 tests unitarios y de widgets incluyendo `WeightLogBloc`, acciones rápidas y flujo completo de registro de peso) en verde.

## Sprint 3 — Nutrición diaria, Estimación IA e Hidratación (2026-12-14) — ✅ Completado en `feat/sprint-3-nutrition-ai-hydration`
**A. Migraciones SQL (`backend/migrations`)**:
- `000005_create_meal_logs_table.{up,down}.sql`: PK UUIDv7 sin `DEFAULT`, `user_id REFERENCES users(id) ON DELETE CASCADE`, `meal_type` (`breakfast`/`lunch`/`dinner`/`snack`), `name` (`VARCHAR(160)`), `source` (`manual`/`ai_photo`), `calories`, `protein_g`, `carbs_g`, `fats_g`, `notes`, `logged_at`, `created_at` e índice compuesto `idx_meal_logs_user_logged_at (user_id, logged_at DESC)`.
- `000006_create_hydration_logs_table.{up,down}.sql`: PK UUIDv7, `user_id REFERENCES users(id) ON DELETE CASCADE`, `amount_ml` (`1..5000`), `logged_at`, `created_at` e índice compuesto `idx_hydration_logs_user_logged_at (user_id, logged_at DESC)`.
- Aplicadas y verificadas en `fitcore-db` (`schema_migrations` versión 6, `dirty=false`).

**B. Backend — Dominio, Adaptador Gemini Vision, Persistencia GORM y Endpoints REST**:
- Dominio puro en `internal/domain/` (`entity.MealLog`, `entity.HydrationLog`, `entity.MealEstimate`, `entity.DailyIntakeSummary`, `entity.ComputeHydrationTargetMl` con `weight_kg * 35 ml` acotado a `1500–5000 ml`, `repository.MealLogRepository`, `repository.HydrationLogRepository` y puerto `service.FoodVisionEstimator`).
- Adaptador `ai.GeminiFoodEstimator` sobre `google.golang.org/genai` con timeout explícito (`15s`), esquema JSON estricto, clamping/validación de calorías y macros y respuesta limpia `503` cuando `GEMINI_API_KEY` no está definida.
- Modelos GORM (`MealLogModel`, `HydrationLogModel`) con `BeforeCreate` UUIDv7 y mappers `ToDomain`/`FromDomain`.
- Endpoints protegidos con `middleware.Auth`: `POST /api/v1/nutrition/meals`, `GET /api/v1/nutrition/daily`, `DELETE /api/v1/nutrition/meals/{id}`, `POST /api/v1/nutrition/estimate-photo` (validación de magic bytes `image/jpeg`, `image/png`, `image/webp` y límite `5 MB`, sin autoguardado) y `POST /api/v1/hydration/logs`.

**C. Mobile — Nutrición, Foto IA e Hidratación (`/mobile`)**:
- Capas completas Clean Architecture en `lib/features/nutrition` y `lib/features/hydration` registradas en `injection_container.dart`, con `MealPhotoPicker` (`image_picker` 1280px, calidad 80).
- `MetabolicSummaryPage` conectada a `DailyIntakeBloc` y `MealEntryBloc`: progreso calórico diario en vivo (`<consumed> / <target> kcal`), barras animadas de macros, tarjeta de hidratación con chips rápidos `+250 ml` / `+500 ml`, hoja modal `Registrar comida` con pestañas **Manual** y **Foto IA** (pre-llenado editable antes de confirmar), hoja modal `Registrar agua` y lista `Comidas de hoy` con eliminación por botón/deslizamiento.

**D. Verificación**:
- `go vet ./...` y `go test -count=1 ./...` en verde; `flutter analyze` y `flutter test` en verde.

## Sprint 4 — Gráficas de evolución, Entrenamientos y Zona Horaria Local (2026-12-14) — ✅ Implementado en `feat/sprint-4-charts-workouts-timezone`
**A. Migración SQL (`backend/migrations`)**:
- `000007_create_activity_logs_table.{up,down}.sql`: PK UUIDv7 sin `DEFAULT`, `user_id REFERENCES users(id) ON DELETE CASCADE`, `activity_type` (`strength`/`cardio`/`hiit`/`walking`/`mobility`/`sport`), `title` (`VARCHAR(160)`), `duration_minutes` (`1..720`), `calories_burned` (`0..5000`), `notes`, `performed_at`, `created_at` e índice compuesto `idx_activity_logs_user_performed_at (user_id, performed_at DESC)`.
- Aplicada y verificada en `fitcore-db` (`\dt`, `\d activity_logs`, `schema_migrations` versión 7).

**B. Backend — Dominio, Persistencia GORM, Zona Horaria Local y Endpoints REST**:
- Dominio puro en `internal/domain/` (`entity.ActivityLog`, `entity.DailyActivitySummary`, `entity.WeightTrendPoint`, `entity.DailyCalorieAdherencePoint`, `entity.ProgressAnalytics`, `repository.ActivityLogRepository`, `WeightLogRepository.ListByUserAndDateRange`, `domain.ErrActivityLogNotFound`).
- Modelo GORM `ActivityLogModel` con `BeforeCreate` UUIDv7, mappers `ToDomain`/`FromDomain` y `PostgresActivityLogRepository` con tests de integración contra PostgreSQL 17.
- Soporte de zona horaria IANA (`tz`, validado con `time.LoadLocation` y `time/tzdata` embebido; `UTC` por defecto, `400` si es inválido) en `GET /api/v1/nutrition/daily` (incluye `calories_burned` y `activities`), `GET /api/v1/activities/daily` y `GET /api/v1/analytics/progress?days={7,14,30,90}`.
- Endpoints protegidos con `middleware.Auth`: `POST /api/v1/activities`, `GET /api/v1/activities/daily`, `DELETE /api/v1/activities/{id}` (404 si no existe o pertenece a otro usuario) y `GET /api/v1/analytics/progress`.

**C. Mobile — Shell del Dashboard, Actividades y Gráficas `fl_chart` (`/mobile`)**:
- Refactor de frontera entre features: extracción de `DashboardShellPage` en `core/router/dashboard_shell_page.dart` con `NavigationBar` entre **Hoy** y **Progreso**; `MetabolicSummaryPage` desacoplada de imports directos hacia `nutrition`, `activities` y `analytics`.
- Capas Clean Architecture para `features/activities` y `features/analytics` registradas en `injection_container.dart`, junto con `TimezoneProvider` (`MethodChannel` nativo en `MainActivity.kt` con respaldo `UTC` en tests).
- Acción `Registrar actividad` conectada a `ActivityLogBottomSheet`, sección `Actividades de hoy` con `confirmDismiss` y rollback en error, y vista **Progreso** con selector `7D`/`14D`/`30D`/`90D`, gráfica de tendencia de peso (`LineChart`) y adherencia calórica (`BarChart`) con tokens de `app_tokens.dart` y soporte `reduce motion`.

## Sprint 5 — Catálogo de alimentos por gramos, Favoritos y Recordatorios de Hidratación (2026-12-15) — ✅ Implementado en `feat/sprint-5-food-catalog-favorites-reminders`
**A. Migraciones SQL (`backend/migrations`)**:
- `000008_create_foods_and_favorites_tables.{up,down}.sql`: tabla `foods` (PK UUIDv7, `user_id` nullable para catálogo global, macros por 100g, `source` `catalog`/`custom`, índice `(user_id, name)` y seed de 20 alimentos cotidianos/venezolanos) y tabla `favorite_meals` (PK UUIDv7, `user_id NOT NULL`, `meal_type`, calorías/macros e índice `(user_id, created_at DESC)`).
- `000009_create_water_reminders_table.{up,down}.sql`: tabla `water_reminders` (PK UUIDv7, `user_id UNIQUE`, ventana `start_minute`/`end_minute`, `interval_minutes` en `{30,45,60,90,120,180}`, `is_enabled`, `updated_at`).
- Aplicadas y verificadas en `fitcore-db` (`\dt`, `schema_migrations` versión 9, `dirty=false`, 20 registros en `foods`).

**B. Backend — Dominio, Persistencia GORM y Endpoints REST**:
- Dominio puro en `internal/domain/` (`entity.Food` con `CalculateForGrams`, `entity.FavoriteMeal`, `entity.WaterReminder`, `repository.FoodRepository`, `repository.FavoriteMealRepository`, `repository.WaterReminderRepository`, `domain.ErrFavoriteMealNotFound`, `domain.ErrWaterReminderNotFound`).
- Modelos GORM (`FoodModel`, `FavoriteMealModel`, `WaterReminderModel`) con `BeforeCreate` UUIDv7 y repositorios PostgreSQL con búsqueda `ILIKE` parametrizada, aislamiento multi-tenant y `Upsert` por `user_id`.
- Endpoints protegidos con `middleware.Auth`: `GET /api/v1/foods`, `POST /api/v1/foods`, `GET /api/v1/nutrition/favorites`, `POST /api/v1/nutrition/favorites`, `DELETE /api/v1/nutrition/favorites/{id}`, `GET /api/v1/hydration/reminders`, `PUT /api/v1/hydration/reminders`.
- `go vet ./...` y `go test -count=1 ./...` (incluyendo `TestPostgresRepositories` contra PostgreSQL 17): **PASS**.

**C. Mobile — Catálogo, Favoritos y Recordatorios Locales (`/mobile`)**:
- Capas Clean Architecture en `features/nutrition` (`FoodItem`, `FavoriteMeal`, `FoodCatalogRepository`, `FoodCatalogBloc`) y `features/hydration` (`WaterReminder`, `WaterReminderRepository`, `WaterReminderScheduler`, `LocalWaterReminderScheduler` sobre `flutter_local_notifications`, `WaterReminderBloc`).
- `MealLogBottomSheet` extendido con pestañas **Catálogo** (búsqueda con debounce 300 ms, porción en gramos con vista previa proporcional en vivo, creación de alimento personalizado), **Favoritos** (registro en un toque y eliminación), **Manual** y **Foto IA** (con opción de guardar como favorito).
- `HydrationCard` conectado a `WaterReminderBottomSheet` (ventana horaria, chips `30/45/60/90/120/180 min`, switch de activación y pausa automática al alcanzar `consumedMl >= targetMl`).
- `flutter analyze` (`No issues found`) y `flutter test` (32/32 tests): **PASS**.

## Sprint 6 — Ejercicios, Rutina Semanal, Sesión en Vivo y Spinning (2026-12-15) — ✅ Implementado en `feat/sprint-6-gym-routines-spinning`
**A. Migraciones SQL (`backend/migrations`)**:
- `000010_create_exercises_and_routines_tables.{up,down}.sql`: tablas `exercises` (PK UUIDv7, `user_id` nullable para catálogo global, 9 grupos musculares, índice `(muscle_group, user_id)` y seed de 18 ejercicios), `weekly_routines` (PK UUIDv7, `UNIQUE (user_id, weekday)`, `include_daily_spinning`) y `routine_exercises` (PK UUIDv7, orden, series/reps objetivo, descanso).
- `000011_create_workout_and_spinning_tables.{up,down}.sql`: tablas `workout_sessions` (PK UUIDv7, `routine_id` nullable `ON DELETE SET NULL`), `workout_sets` (PK UUIDv7, `kg`/`lb`, `rpe`, `rest_seconds`) y `spinning_sessions` (PK UUIDv7, duración, resistencia `1–10`, FC promedio opcional, `calories_burned`).
- Aplicadas y verificadas en `fitcore-db` (`\dt`, `schema_migrations` versión 11, `dirty=false`, 18 ejercicios en 9 grupos musculares).

**B. Backend — Dominio, Persistencia GORM y Endpoints REST**:
- Dominio puro en `internal/domain/` (`entity.Exercise`, `entity.WeeklyRoutine`, `entity.RoutineExercise`, `entity.WorkoutSession`, `entity.WorkoutSet`, `entity.SpinningSession`, `entity.ConvertWeight`, `entity.EstimateSpinningCalories`, `repository.*`, `domain.ErrExerciseNotFound`, `domain.ErrRoutineNotFound`, `domain.ErrWorkoutSessionNotFound`, `domain.ErrWorkoutSessionFinished`).
- Modelos GORM y repositorios PostgreSQL con búsqueda `ILIKE` parametrizada, reemplazo atómico de rutina diaria en transacción, validación de acceso por `user_id` y reflejo de calorías de spinning en `GetDailyIntakeUseCase` sin doble conteo.
- Endpoints protegidos con `middleware.Auth`: `GET /api/v1/exercises`, `POST /api/v1/exercises`, `GET /api/v1/routines`, `PUT /api/v1/routines/{weekday}`, `POST /api/v1/workouts/sessions`, `POST /api/v1/workouts/sessions/{id}/sets`, `POST /api/v1/workouts/sessions/{id}/finish`, `GET /api/v1/exercises/{id}/history`, `POST /api/v1/cardio/spinning`, `GET /api/v1/cardio/spinning/daily`.
- `go vet ./...` y `go test -count=1 ./...` (incluyendo `TestPostgresRepositories` contra PostgreSQL 17): **PASS**.

**C. Mobile — Pestaña Entrenar, Rutina, Sesión en Vivo y Spinning (`/mobile`)**:
- Capas Clean Architecture en `features/training` (`TrainingBloc`, `TrainingPage`, `ExerciseCatalogSheet`, `RestCountdownBanner`) registradas en `injection_container.dart` y conectadas a la pestaña **Entrenar** en `DashboardShellPage` con sincronización de calorías quemadas hacia **Hoy**.
- Selector semanal `Lun`–`Dom`, catálogo de 9 grupos musculares con creación personalizada, sesión en vivo con historial previo, conversión `kg`/`lb`, temporizador de descanso con disposición limpia de `Timer` y tracker de spinning con vista previa de calorías.

## Sprint 7 — Health Connect y Adherencia Semanal (2026-12-15) — ✅ Implementado en `feat/sprint-7-health-connect-adherence`
**A. Migración SQL (`backend/migrations`)**:
- `000012_create_health_daily_metrics_table.{up,down}.sql`: tabla `health_daily_metrics` (PK UUIDv7 sin `DEFAULT`, `user_id REFERENCES users(id) ON DELETE CASCADE`, `metric_date DATE`, `steps`, `active_calories`, `avg_heart_rate`, `sleep_minutes`, `source_app`, `synced_at`, `UNIQUE (user_id, metric_date)` e índice `(user_id, metric_date DESC)`).
- Aplicada y verificada en `fitcore-db` (`\dt`, `schema_migrations` versión 12, `dirty=false`).

**B. Backend — Dominio, Persistencia GORM y Endpoints REST**:
- Dominio puro en `internal/domain/` (`entity.HealthDailyMetric`, `entity.WeeklyAdherenceReport`, `entity.PlateauAlert`, `entity.WearableWeeklySummary`, `service.AdherenceEvaluator`, `repository.HealthMetricsRepository`, `domain.ErrHealthMetricNotFound`).
- Regla pura de estancamiento (`plateau`): se activa solo con ≥ 14 días de historial de peso, delta entre promedio de 7 días recientes y 7 días previos en `[-0.2, +0.2] kg` y adherencia calórica `>= 75%`.
- Endpoints protegidos con `middleware.Auth`: `PUT /api/v1/health/daily` (upsert idempotente batch/individual con rechazo `400` de fechas futuras más allá de mañana en `tz`), `GET /api/v1/health/daily?date=YYYY-MM-DD` y `GET /api/v1/analytics/weekly-adherence?tz=IANA_TZ` (rechaza zonas inválidas y `"Local"` con `400`).
- `go vet ./...` y `go test -count=1 ./...` (incluyendo `TestPostgresRepositories` con aislamiento Usuario A vs Usuario B): **PASS**.

**C. Mobile — Health Connect y Resumen Semanal (`/mobile`)**:
- Clean Architecture en `features/health` (`HealthConnectGateway` abstracto en `domain` e implementación sobre `package:health` en `data` con manejo resiliente de `PlatformException` / dispositivo sin Health Connect / permisos denegados, `HealthSyncBloc`, `HealthConnectSyncCard` en **Hoy**).
- `AndroidManifest.xml` verificado con permisos de solo lectura Health Connect (`READ_STEPS`, `READ_HEART_RATE`, `READ_ACTIVE_CALORIES_BURNED`, `READ_SLEEP`) y rationale `ACTION_SHOW_PERMISSIONS_RATIONALE` / `VIEW_PERMISSION_USAGE` (sin permisos de escritura ni `usesCleartextTraffic` en `main`).
- `WeeklyAdherenceSection` en **Progreso** con porcentajes de adherencia calórica, hidratación, entrenamiento, promedios de wearable y banner de alerta de estancamiento usando tokens de `app_tokens.dart` y `AppMotion.resolve`.

**D. Checklist de despliegue / Release**:
1. Ejecutar migración `000012` en producción antes de desplegar la nueva imagen de la API (o habilitar `MIGRATE_ON_START=true`).
2. Verificar variables de entorno en Render/producción: `DATABASE_URL`, `JWT_SECRET`, `GOOGLE_CLIENT_ID`, `GEMINI_API_KEY`.
3. Para release Android: firmar con keystore de release (`debug` cleartext aislado en `src/debug/AndroidManifest.xml`), pasar `--dart-define=API_BASE_URL=https://...` y `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`, y declarar permisos de solo lectura de Health Connect en Google Play Console.
