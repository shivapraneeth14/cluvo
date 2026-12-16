# Environment Configuration — Cluvo Flutter (mobile + web)

## Permanent rule

> Never introduce environment-specific defaults or hardcoded configuration
> into source code. All environment-specific values must be supplied through
> build-time environment variables or deployment secrets. Any future
> integration (payments, maps, analytics, storage, notifications, AI
> providers, etc.) must follow this architecture.

`lib/config.dart` has **no environment default by design** — every build must
explicitly pass `--dart-define` values, or the app will refuse to start
(`AppConfig.ensureConfigured()` throws a clear `StateError`). This is
intentional and must never be changed back to a default value. It is enforced
permanently by `scripts/check-env-hygiene.sh` (CI job `env-hygiene`) and the
fail-fast test in `test/widget_test.dart`.

The selected environment is **never** derived from source code, branch, or
merge history — only from build-time configuration.

## Environment variables

| Variable | Required | Notes |
|---|---|---|
| `SUPABASE_URL` | Yes | `https://<ref>.supabase.co` |
| `SUPABASE_ANON_KEY` | Yes | anon / publishable client key |
| `RAZORPAY_KEY_ID` | Optional | payments; app degrades gracefully when absent (web payments intentionally disabled) |
| `SHARE_BASE_URL` | Optional | **Prod only**: public website origin for share links / App Links (`https://chigzo.com`). Leave unset in TEST builds so share links use the app-only `chigzo://` scheme instead of pointing test IDs at the live website. |

Cloudinary uploads are signed by the Supabase Edge Function
`create-upload-signature`. No Cloudinary variables (public or secret) are
injected into the app — the function returns the cloud name, preset, folder,
timestamp and signature. The API secret lives only in Supabase.

## Build commands (single source of truth)

### Local dev (TEST)
```
./scripts/run.sh              # TEST environment (default)
./scripts/run.sh prod         # PROD environment
./scripts/run.sh test emulator-5554   # TEST on a specific device (emulator, chrome, macos, …)
./scripts/switch-supabase.sh test|prod   # prints the exact command
```

### VS Code (Run button)
1. Install the **Dart** extension (`dart-code.dart-code`) — required for the
   Flutter Run button in VS Code.
2. `.vscode/launch.json` (committed) ships the **Cluvo (TEST)** configuration,
   whose `toolArgs` pass the four TEST defines — Run (F5) launches with the
   TEST environment and no terminal needed. Pick the device via the VS Code
   device selector (bottom bar), or set `"deviceId"` in the config.
3. Terminal alternative: `./scripts/run.sh test <device-id>`.

### Android Studio (Run button)
The Android Studio run config (`main_dart.xml`, gitignored) is preconfigured
with TEST defines; a fresh clone must use `scripts/run.sh` or the VS Code
config (or add the defines to the run config) — an unconfigured run shows the
fail-fast error by design.

**Required plugin:** Android Studio 2026.1.1 does **not** bundle the Flutter
plugin — without it the Run button cannot launch the app at all. Install it
once: Settings → Plugins → search "Flutter" → Install → restart AS.

**Staleness:** AS loads `.idea/runConfigurations/main_dart.xml` once at
project open and caches it in memory — edits to the XML while the IDE is
running are ignored. If Run ever launches without defines (fail-fast screen),
fix it in the IDE: Run → Edit Configurations → "main.dart" → set "Additional
run args" to the TEST defines → Apply (UI edits persist to both memory and
disk). Never add defaults to source as a workaround.

Equivalent raw command (TEST):
```
flutter run \
  --dart-define=SUPABASE_URL=https://ofvfasdgdwkehdcjugnf.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<TEST anon key>
```

### Production release build (Play Store / App Store) — REQUIRED COMMAND
Never run `flutter build ...` without defines. This is the only sanctioned
production release command:

```
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://vdxspyumkvwawmqwfkzr.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_phag39UwA63y44U1703IkA_Ky6ebjwV \
  --dart-define=SHARE_BASE_URL=https://chigzo.com
```
(For iOS: `flutter build ipa --release` with the same defines, including
`SHARE_BASE_URL`. Add
`--dart-define=RAZORPAY_KEY_ID=<PROD key>` only when mobile payments are
enabled for a release.)

### Production web (Vercel)
Deployed automatically from `main`. Vercel project env vars (`SUPABASE_URL`,
`SUPABASE_ANON_KEY` — PROD values for Production scope, TEST values for
Preview scope) are read by the build entrypoint `scripts/vercel-build.sh`
(referenced by the Vercel Build Command) and mapped to `--dart-define`.
No Cloudinary variables belong in Vercel; the signing secrets are set only
in Supabase. No values live in source.

## CI/CD

- `build-web` job passes per-branch defines: `main` → `SUPABASE_URL_PROD` /
  `SUPABASE_ANON_KEY_PROD` secrets, `dev` → `_TEST` secrets.
- Set `SHARE_BASE_URL=https://chigzo.com` in the Vercel project env so web
  share links point at the public site.
- `test` job runs without defines — the fail-fast test proves the app refuses
  to start when configuration is missing.
- `env-hygiene` job fails the build if any hardcoded env value or
  `defaultValue` is introduced.

## Adding a future integration (Maps, Firebase, Analytics, AI, …)

1. Add `static const x = String.fromEnvironment('X');` to `lib/config.dart`
   (no default value).
2. Add `X` to `missingRequired()` if the app must refuse to start without it
   (or handle absence gracefully in the feature code if optional).
3. Extend `scripts/run.sh` and this file with the value.
4. Add the provider's key pattern to `scripts/check-env-hygiene.sh`.
5. Add the secret/define at every injection point (CI secrets, Vercel env).
