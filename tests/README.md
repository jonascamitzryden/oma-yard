# Yard regression tests

Run the isolated shell suite from the repository root:

```bash
bash tests/run
```

The runner creates a temporary HOME, XDG config/state directories, project
fixtures, fake commands, and release metadata. It requires the normal Yard
runtime tools (`bash`, `jq`, `git`, and standard GNU utilities), but does not
need a network connection, administrator access, Docker, or system services.
It cleans up its temporary directory on exit.

The current suite covers public CLI contracts, settings, project discovery for
the supported PHP/Go/Rust/Vite layouts, visible project installation through a
fake terminal, prior-beta settings and user-data preservation, optional-settings
preservation during root changes, per-version Xdebug status and safe
enable/disable/recovery, Yard and Laravel CLI release checks, all 13 project-template
installers through fake tools, mise-managed PHP/Node.js/Go/Rust update
comparisons, link and
worktree safety, process ownership, dry-run front-door setup and service
removal, Docker start/stop/restart planning, refusal to overwrite an unrelated
user service, data preservation,
early project lookup pipe handling, log ownership, output sanitization, and
selected path and size limits, paths containing spaces, project-creation
cancellation that keeps partial files, sharing that stays off until confirmed
and never stores a project secret, AI previews without absolute project paths,
and removal that keeps projects and service
data unless deletion is requested. The Settings and Applications screens must
have an English string for every phrase they display, and the share and removal
buttons must keep the confirmed command behind a second click. Each case resets
its isolated config, state, and release fixtures.

The suite prints a group report. Lifecycle, services, and downloads are the
slow groups. `YARD_TEST_GROUPS=shell,cli` runs a subset and marks the others
skipped; release validation runs `bash tests/run` with that variable unset.
`bash tests/release-report` adds the Omarchy version comparison.
`bash tests/ui-smoke` opens the window offscreen and checks keyboard movement,
theme accents, English, Arabic, and Danish. It uses its own home directory.

`bash tests/benchmark-sites` creates disposable 1, 10, 40, and 100-project
fixtures and reports discovery timings. It never uses the developer's real
settings, state, or projects.

The suite checks all project templates with fake installers, Laravel CLI and
Mailpit downloads with local checksum and archive fixtures, Mailpit and Docker
service lifecycle through shims, and an upgrade from a prior beta. Real
Omarchy-shell rendering and privileged front-door integration remain
release-checklist items and must be tested with disposable environments before
the big beta.
