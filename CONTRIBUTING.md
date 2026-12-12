# Contributing to Yard

Thank you for helping improve Yard, an Omarchy local development workspace
manager.

Yard targets Omarchy 4.5+ and runs inside the long-running Omarchy shell.

Yard is unsandboxed. Review changes that execute project commands, manage
services, open terminals, request administrator authorization, or stop
processes.

## Before you start

Create a fork and a focused branch:

```bash
git clone https://github.com/<your-account>/oma-yard.git
cd oma-yard
git switch -c describe-your-change
```

Use an installed Omarchy 4.5+ environment with the Omarchy shell runtime
available through `$OMARCHY_PATH`. You do not need an Omarchy source checkout.

## Issues and security reports

- Open a bug issue for a reproducible problem with the current plugin.
- Open a feature request for a proposed user-facing capability.
- Do not report security vulnerabilities in public issues or pull requests.
  Follow [SECURITY.md](SECURITY.md).

Use the smallest safe reproduction. Do not include credentials, `.env` files,
private project paths, production data, or sensitive logs.

## Safe development

Test changes with temporary local projects and development-only services. Do
not use real credentials or production data.

Changes involving project commands, downloads, package lifecycle scripts,
administrator authorization, system services, network listeners, process
groups, PID files, or cleanup require extra review. Preserve Yard's ownership
checks and loopback binding behavior. Do not add unsafe shell download
pipelines, unpinned remote installs, broad privileged rules, or unowned
process termination.

## Development checks

Run these commands from the repository root:

```bash
bash tests/run
omarchy plugin validate .
qmllint -I "$OMARCHY_PATH/shell" ./*.qml
bash -n bin/yard bin/yard-ensure bin/lib/*.sh tests/run
jq -e . manifest.json >/dev/null
jq -e . i18n/en.json >/dev/null
git diff --check
```

`bash tests/run` uses a temporary HOME, configuration directory, state
directory, projects, and release fixtures. It does not need network access,
administrator access, Docker, or system services. Never point it at real Yard
state.

The automated suite covers the stable CLI, settings, project discovery and
catalog, Yard and Laravel CLI release checks, output sanitization, visible
project creation through a fake terminal, dry-run front-door setup, refusal to
overwrite an unrelated user service, and preservation of user data. It does
not replace the Omarchy-shell smoke review or real lifecycle testing for every
project template, owned servers, containers, and privileged front-door system
integration. If a change affects one of those workflows, use a temporary
project and describe the additional manual validation in the pull request.

## Pull requests

Push the branch to your fork and open a pull request against `master`.

Please include:

- The user-visible behavior and reason for the change.
- The Omarchy version used for validation.
- The validation commands you ran.
- Documentation updates for new commands, dependencies, services, privileges,
  downloaded files, or cleanup behavior.
- Notes about process ownership, network listeners, and administrator actions
  for lifecycle or service changes.
- Any manual validation performed with temporary projects or services.

Keep pull requests focused, avoid unrelated formatting changes, and update
the README when behavior, dependencies, services, privileges, downloads, or
cleanup behavior changes.

## Public repository layout

Marketplace-ready changes keep these files at the repository root:

- `manifest.json`
- `README.md`
- `LICENSE`

Manifest entry points must be safe relative paths and must point to files that
exist. Do not add symlinks, generated runtime state, private agent
instructions, credentials, or local test fixtures to the public plugin tree.
