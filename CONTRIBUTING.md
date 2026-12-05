# Contributing to Mengaji

Thank you for your interest in contributing to **Mengaji**! Whether you are fixing a bug, improving accessibility, adding tests, or building a new feature, your contributions are warmly welcome.

Please read our [Code of Conduct](CODE_OF_CONDUCT.md) before participating in this repository.

## Development Environment

- **Flutter SDK:** 3.27+ (tested on Flutter `3.50.x`, Dart SDK `^3.13.0`)
- **IDE:** VS Code or Android Studio with Flutter & Dart extensions
- **Android Build:** JDK 17+ and Android SDK (compileSdk 37)

## Getting Started

1. **Fork & clone** the repository:
   ```bash
   git clone https://github.com/<your-username>/mengaji.git
   cd mengaji
   ```
2. **Install dependencies:**
   ```bash
   flutter pub get
   ```
3. **Run static analysis and tests** to verify your local setup:
   ```bash
   flutter analyze
   flutter test
   ```
4. **Run the app:**
   ```bash
   flutter run
   ```

> **Note on Android Release Signing & Google Sign-In:**
> Debug builds work out of the box without `android/key.properties` or `google-services.json`. If you are testing release signing locally, copy `android/key.properties.example` to `android/key.properties` and point it to your own keystore. Never commit signing credentials or Firebase config files.

## Architecture & Coding Guidelines

Mengaji follows **Clean Architecture** paired with **MVVM** and **Riverpod**:

- `lib/core/` — Shared infrastructure (theme, GoRouter, responsive layout tokens, audio, notifications, location).
- `lib/domain/` — Pure Dart entities, repository contracts, and use cases (zero Flutter UI dependencies).
- `lib/data/` — Concrete repository implementations, SQLite DAOs, remote data sources, and services.
- `lib/presentation/` — Views, Riverpod ViewModels, and reusable widgets.

### Standards

- **Strict static typing:** `analysis_options.yaml` enforces `strict-casts`, `strict-inference`, `strict-raw-types`, and `riverpod_lint`. All PRs must pass `flutter analyze` with **0 issues**.
- **Test-Driven Development (TDD):** Add or update unit and widget tests for every bug fix or new feature. See [`docs/adr/0001-use-cases-layer-and-testing-strategy.md`](docs/adr/0001-use-cases-layer-and-testing-strategy.md).
- **Domain terminology:** Keep Qur'anic and Islamic domain terms consistent (see [`GLOSSARY.md`](GLOSSARY.md)).
- **Responsive design:** Ensure UI changes work cleanly on phones and 7–11 inch tablets using `WindowSizeClass` and `ResponsiveContainer`.
- **Single quotes & ordered imports:** Follow `prefer_single_quotes`, `directives_ordering`, and `avoid_relative_lib_imports`.

## Branch & Commit Conventions

Create a focused feature or fix branch from `main`:

```bash
git checkout -b feat/short-description
# or
git checkout -b fix/short-description
```

We follow [Conventional Commits](https://www.conventionalcommits.org/):

- `feat:` — New user-facing feature
- `fix:` — Bug fix
- `refactor:` — Code restructuring without behavior change
- `test:` — Adding or improving tests
- `docs:` — Documentation updates
- `chore:` — Build, CI, or maintenance tasks

## Pull Request Checklist

Before opening a pull request, make sure that:

- [ ] `flutter analyze` passes with zero warnings or errors.
- [ ] `flutter test` passes completely.
- [ ] New behavior is covered by unit or widget tests.
- [ ] UI changes are verified in both Light and Dark themes.
- [ ] No secrets, keystores, API keys, or local paths are included in the diff.
- [ ] The PR description clearly explains *what* changed and *why*.

## Reporting Bugs & Requesting Features

Please use the structured [GitHub Issue Templates](.github/ISSUE_TEMPLATE) when filing bug reports or feature requests. For security vulnerabilities, follow [`SECURITY.md`](SECURITY.md) instead of opening a public issue.
