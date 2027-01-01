# AGENTS.md

`discobot` is a Discord utility helper bot written in Rust (`edition = "2024"`, `serenity` 0.12 with `rustls_backend`, `tokio`).

## Repository Layout

- `src/main.rs` — Serenity `EventHandler`, gateway intents, and Discord API calls.
- `src/fixer.rs` — Pure URL extraction and rewriting for Twitter/X, TikTok, and Instagram (preserving `||spoiler||` tags) with `#[cfg(test)]` unit tests.
- `Dockerfile` & `docker-compose.yaml` — Multi-stage Rust build (`rust:slim` → `debian:bookworm-slim`). Keep `serenity` on `rustls_backend` (with `default-features = false`) so the runtime image does not need OpenSSL or system CA packages.
- `fly.toml`, `Makefile`, `.github/workflows/deploy.yml` — Fly.io deployment targeting `master`.
- `.agents/hooks.json` & `.agents/hooks/verify.sh` — Antigravity `Stop` hook that automatically runs `cargo test` and `cargo clippy --all-targets -- -D warnings` before finishing a turn whenever Rust or Cargo files have uncommitted changes.

## Commands

Verification (`cargo test` and `cargo clippy --all-targets -- -D warnings`) runs automatically via the `.agents/hooks.json` `Stop` hook when Rust/Cargo files are modified. Useful manual commands:

- `cargo test` — run unit tests
- `cargo clippy --all-targets -- -D warnings` — run Clippy lints
- `cargo fmt` — format Rust code
- `cargo run` — run locally (requires `DISCORD_TOKEN`)
- `make deploy` — manual Fly.io deploy (`fly deploy --ha=false`)

## Environment Variables

- `DISCORD_TOKEN` (required) — Discord bot token.
- `SECRET_FIXERS` (optional) — Comma-separated domain overrides randomly selected for Twitter/X URLs (defaults to `fxtwitter.com`).

Never commit `.env`, `.envrc`, or real tokens.

## Architecture & Conventions

- **Separate logic from Discord I/O:** Keep message parsing, formatting, and utility behavior in pure, deterministic functions inside dedicated modules under `src/` with unit tests, and keep `src/main.rs` focused on event routing and Discord API calls.
- **Test without Discord:** Add `#[cfg(test)]` unit tests alongside new modules covering edge cases (spoilers, malformed input, multiple matches, etc.) so changes are verified locally via `cargo test`.
- **Intents & permissions:** If a feature requires additional `GatewayIntents` or bot permissions, update `src/main.rs` and document the requirement in `README.md`.
- **Dependencies:** Keep `Cargo.toml` lean and commit updated `Cargo.lock` changes with dependency edits.
