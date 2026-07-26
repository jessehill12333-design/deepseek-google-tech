# AGENTS.md — deepseek-google-tech

## Purpose

Hand off an unresolved issue from DeepSeek to Google Gemini.
Reads issue context from `_saved/deepseek-google-tech/README.md`
and opens a new Konsole tab with `gemini -i` so the user can
continue investigating interactively.

## Editing rules

- Keep `run.sh` as the stable entry point; do not rename or replace it.
- Do not add comments unless explicitly requested.
- Do not commit secrets or API keys to the repository.
- The API key is stored in `_saved/deepseek-google-tech/gemini-api-key.env` (chmod 600), sourced by `run.sh`.
- The issue context to hand off lives in `_saved/deepseek-google-tech/README.md`.
- Never create an interactive gemini session without the `-i` flag so context is pre-seeded.
