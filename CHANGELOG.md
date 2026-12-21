# Changelog

All notable user-visible changes to Unstuck Coach are tracked here.

## Unreleased

- Added a one-line installer, `install.sh`, that asks one question with a default and loads the coach into Claude Code, Hermes, or a Codex / AI IDE folder itself. The README, landing page, `llms.txt`, `coach/START_HERE.md`, and `coach/PROJECT_INSTRUCTIONS.md` no longer ask anyone to paste the coach into a host; Claude.ai Projects is named as having no install mechanism.
- Added the Hermes plugin (`plugin.json` plus `skills/unstuck-coach/SKILL.md`, Agent Plugins v1) and `tests/test_install_script.py`.
- Added this changelog so release and project-history updates have a stable home.

## 2026-05-23

- Made the live demo visible from the landing page.
- Prepared the Unstuck Coach submission and public discovery surfaces.
- Improved first-contact coaching behavior so the coach can infer state from supplied context.
- Added crawler and AI-discovery surfaces through `robots.txt`, `sitemap.xml`, and `llms.txt`.
- Grounded first-contact behavior in the project research and coaching protocol docs.

## 2026-05-22

- Added coding-agent instructions so Codex-style workspaces can load Unstuck Coach directly.
- Clarified the Week 5 coach name and public-facing positioning.
- Hardened the private-to-public staging flow to avoid generated residue and final-link drift.

## 2026-05-21

- Built out the judge/reviewer path, public landing experience, visual proof, and source-first publication workflow.
