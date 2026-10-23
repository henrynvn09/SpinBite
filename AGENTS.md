## Agent skills

### Operating Mode

Always activate and follow `poteto-mode` (`/Users/henry/.agents/skills/poteto-mode/SKILL.md`).

### Issue tracker


GitHub Issues via `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Canonical roles mapped 1:1. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout (`CONTEXT.md` + `docs/adr/`). See `docs/agents/domain.md`.

### UI/UX Design Intelligence

Whenever designing, reviewing, scaffolding, or styling Flutter mobile interfaces, widgets, animations, typography, or color themes, activate and consult the `ui-ux-pro-max` skill.
- Design System: `docs/DESIGN_SYSTEM.md`
- Skill Path: `/Users/henry/.agents/skills/ui-ux-pro-max/SKILL.md`
- CLI Query Tool: `python3 /Users/henry/.agents/skills/ui-ux-pro-max/.claude/skills/ui-ux-pro-max/scripts/search.py "<query>" --stack flutter`
- Pre-delivery UI checklist and accessibility rules must be followed before delivering Flutter widgets.

### APK Export Destination

Only build and export the release Android APK (`spinbite-release.apk`). Always copy it to `/Users/ying/syncthing/sync-all/spinbite-release.apk` (as well as `~/syncthing/spinbite-release.apk`) so it automatically syncs to the test device. Do not build or sync debug APKs.
