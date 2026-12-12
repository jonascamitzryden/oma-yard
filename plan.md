# Omarchy Yard — Big Beta Release Plan

## Goal

Turn Yard into the clearest and most dependable local development workspace for Omarchy users. A new developer should be able to create a project, understand what it needs, start it, and know what Yard will change before taking an action. Experienced developers should be able to manage multiple projects and runtimes without fighting the interface.

Deliver the work through Betas 15–18, then combine the completed features into one polished big beta release.

## Execution status

- **Phase 0 — in progress:** a dependency-free isolated Bash test runner and CI workflow are in place. The suite prints a passed, failed, and skipped count for each group. Slow groups are lifecycle, services, and downloads; `YARD_TEST_GROUPS` can run a subset, and release validation leaves it unset. `tests/release-report` records the installed Omarchy version when Omarchy is present and compares it with 4.5. `tests/ui-smoke` opens the window offscreen for keyboard, theme, language, and size checks without touching the running desktop session. Settings checks Yard, all four mise-managed runtimes, Laravel CLI, and Mailpit releases. Coverage includes dry-run front-door setup, refusal to overwrite an unrelated user service, all 13 project-template installers through isolated fake tools, checksum and archive validation for Laravel CLI and Mailpit, rejection of a Mailpit archive that is a shell script, Docker and Mailpit start/stop/restart/removal with data kept unless deletion is requested, busy-port refusal, unrelated network configuration left untouched, visible project-creation terminal behavior, Yard-owned development-log discovery, early-lookup pipe handling, and an upgrade from a prior beta that keeps projects, service data, and settings. Runtime installation still sends only a validated version to mise and rejects shell-shaped versions before mise is called. On 2026-12-12 the full suite passed 54 cases and skipped none. `omarchy plugin validate .` and `git diff --check` passed. The release report read Omarchy 4.6.0-1 with `omarchy version` and passed the 4.5 comparison. Live-shell and theme/language passes remain desktop checks.
- **Phase 1 — in progress:** Settings exposes the selected terminal, whether new project installs appear in it, update checks, project folders, the front door, and where configuration and state live. The creation path streams output to Yard’s log, uses the selected/default terminal, and closes on completion. The Applications quick-start card guides folder choice, project creation/linking, runtimes, starting, and browser use, and it says which steps can download dependencies or ask for administrator authorization. The Project Doctor and the Start, Browser, and Terminal actions sit above worktrees, addresses, and other details. The Doctor includes missing-runtime routing, a missing folder, a failed start, and a direct log link. Supported development projects open their own Yard-owned development log, while setup issues open the setup log. Left and Right move through the visible Applications list, including favorites, ungrouped projects, and hidden projects, and they swap in right-to-left languages. The window footer shows that hint only on Applications. Up and Down still change pages. Isolated narrow, medium, and wide previews are reviewed.
- **Beta 15 — implemented:** PHP Xdebug status is listed per installed mise PHP version. Yard can enable or disable Xdebug through a Yard-owned per-version configuration file; enabling requires explicit UI confirmation, and disable refuses to alter configuration owned elsewhere. The status view distinguishes externally enabled and broken Yard configurations and offers a recovery action. Xdebug installation remains manual. An isolated full-window review covers a Node project with no PHP tool and a PHP project pinned to a different version. The mismatch line appears only when the versions differ, and that preview no longer warns about a missing PHP tool. Opening PHP settings while a Node project is selected, and the Applications page with a missing installed-version list, no longer log QML binding warnings. Keyboard and theme passes are still part of the release gate.
- **Beta 16 — implemented:** an optional project summary is off until Settings chooses On this computer or xAI. The Applications card shows the exact preview before anything is sent. The preview lists project files but omits `.env`, keys, and credentials, and it does not include their contents. The local provider writes the summary on this computer. xAI sends only that preview to `https://api.x.ai/v1/chat/completions` with model `grok-4.7`. The answer shows its source, and Clear saved summary deletes the saved conversation. The summary cannot run a shell command or edit the project.
- **Betas 17–18 — implemented.** Sharing stays off until Settings turns it on. A share stores the project name and an expiration of 15 minutes, 1 hour, or 4 hours, and only after a second confirmation. Yard does not start a tunnel, the share is not reachable from another computer, and project files and secrets are not stored. Revoke removes that name immediately, and expired shares leave the active list. Remove Yard lists the preferences file, the state folder, and Yard-owned names in it. Removal needs a second confirmation. Projects stay. Service data stays unless that deletion is chosen separately. A Mailpit or front-door unit is removed only when Yard wrote it. The plugin directory stays. Offscreen wide and narrow Settings previews show the confirmation text, the expiration, and the inventory. `bash tests/ui-smoke` opens and closes the window, moves Left and Right through favorite, normal, and hidden projects, moves Up and Down between pages, shows the failed-start recovery line, and checks the narrow and wide layouts. English, Arabic, and Danish each load, Arabic reverses Left and Right, and Yard's own sentences stay English. Three theme accents were read from isolated theme files. The running desktop session is left alone.
- **Phase 7 — big beta is v0.1.0-beta.15.** The README has the first-launch walkthrough, sharing, migration from an earlier beta, and removal. The changelog entry is the release notes. The checklist is `docs/release-checklist.md`. The isolated suite, plugin validation, a clean copy of the tree, and the window smoke are the release gate.

## Product principles

- Explain actions in plain language, including requirements and consequences.
- Make project files and data safe by default.
- Ask before actions that change a project, trust a certificate, expose a service, or delete data.
- Keep optional features off until the user enables them.
- Use Omarchy’s configured defaults, including its default terminal.
- Show failures with a useful next step and logs the user can inspect.
- Keep Yard’s UI responsive and useful on small windows as well as large ones.

## Phase 0 — Reliability, full test suite, and release foundations

Establish confidence in the current beta before adding major features. The initial isolated Bash suite is now in place and passing locally; grow its coverage and close the remaining lifecycle, upgrade, runtime-download, and UI compatibility gaps before the release gate.

### Test suite design

Maintain a repeatable, isolated test suite under `tests/`, runnable locally and in CI without administrator access, network access, real project data, or real services. Use the dependency-free Bash TAP runner and small checked-in fixtures; use temporary directories and command shims for external tools. Tests must never touch the developer’s actual Yard settings, state, projects, or services.

Organize coverage into these groups:

1. **Shell unit tests**
   - Version, identifier, project name, and path validation.
   - Settings defaults, migration, invalid JSON, bounds, and atomic writes.
   - Project metadata parsing, project type detection, runtime pins, and setup status.
   - Update release parsing, channel selection, version ordering, bounded response handling, and unavailable/offline results.
   - Output sanitization for logs, notifications, errors, and markup-shaped input.

2. **CLI contract tests**
   - Every documented public command in JSON and text modes.
   - Success, failure, and usage exit codes (0, 1, and 2).
   - Stable JSON fields, valid output, no incidental stdout noise, and useful error messages.
   - Unknown commands, flags, missing arguments, and malformed project names.

3. **Project lifecycle integration tests**
   - Discovery across configured roots, linked projects, missing projects, duplicate names, hidden projects, and favorites.
   - Create, setup, start, browser URL detection, stop, and failed-start handling for each supported project type.
   - Runtime selection and missing-version blockers, including project pins and system runtimes.
   - Worktree create, setup confirmation, and remove behavior.
   - Ensure Yard only stops processes it owns and never deletes the parent project when removing a worktree or link.

4. **Services and front-door tests**
   - Use Docker, systemd, network, authorization, and terminal shims; never contact real services or request real administrator access.
   - Install/start/stop/restart/remove state transitions, port conflicts, ownership checks, and data-preservation defaults.
   - Front-door dry-run, partial-install detection, safe repair/uninstall boundaries, and refusal to overwrite unrelated configuration.
   - Verify project files, unrelated services, and unrelated NetworkManager configuration remain untouched.

5. **Security and privacy regression tests**
   - Reject traversal paths, unsafe symlinks, malformed settings, oversized or malformed network responses, and unexpected archive contents.
   - Confirm downloads are bounded, checked, and never executed as shell scripts.
   - Ensure `.env` values, credentials, private paths, and secrets do not reach logs, notifications, update requests, AI input, or sharing payloads.
   - Exercise markup-shaped text through every QML text, tooltip, and notification sink.
   - Check delete and removal flows preserve projects and data unless the user explicitly opts in.

6. **QML and Omarchy compatibility checks**
   - Run `omarchy plugin validate .`, strict `qmllint`, Bash syntax checks, JSON validation, and `git diff --check`.
   - Use `omarchy agent look plugin .` for bar-widget rendering and capture QML errors.
   - Add an Omarchy-shell smoke checklist for opening/closing the full window, navigation, keyboard focus, language/theme changes, and narrow/medium/wide sizes. The bar preview alone does not validate the full window.

### CI and release gates

- Run the isolated automated suite and static checks on every change.
- Run the full suite against the minimum supported Omarchy version and the current supported release before publishing the big beta.
- Produce a readable test report with passed, failed, and skipped groups; skipped integration groups must state why.
- Do not require network access for the normal test suite. Release metadata and downloads use local fixtures; a separate opt-in smoke check may verify live endpoints.
- Keep tests deterministic and fast enough for normal local iteration. Mark slower lifecycle groups so they can be run separately without omitting them from release validation.

### Other foundations

- Fix and regression-test the Yard release check. The checkout remote and install instructions use `oma-yard`; the old in-app check queried `omarchy-yard`.
- Verify update checks for Yard, supported runtimes, Mailpit, and Laravel CLI. Make coverage visible in Settings; don’t imply a tool is checked when it isn’t.
- Add an upgrade test from the current beta, including an installation with existing projects, services, and settings.
- Profile Applications refresh and startup against realistic project folders. Reduce repeated scans if they cause noticeable delays. The `sites --json` path reuses discovered rows for its port map and front-door configuration, batches package metadata and stack manifests into one parse each, and builds each site object in the shell when every field stays inside the existing safe charsets. A disposable 40-project Vite fixture (each with a Vite constraint and `.nvmrc`) measured about 8.2 seconds before that cut and about 2.4 seconds after it, under the 3 second target.
- Review security-sensitive behavior in downloads, service lifecycle, terminal launching, and cleanup.

### Completion criteria

- All automated and static checks pass in CI and locally.
- Upgrade and clean-install flows work on a supported Omarchy system.
- Update status is correct, and failures clearly say when the network or release source is unavailable.
- Yard does not remove projects or user data during normal upgrade or removal.

## Phase 1 — Beginner experience and UI foundations

Make the existing workflows easier to understand before expanding Yard’s feature set.

### Main window

- Put the most likely next action first for each project: Start, Browser, Terminal, or the next setup step.
- Keep one clear health summary per project, with a specific action when setup is incomplete.
- Make advanced details available without crowding the default view.
- Review and refine the window at narrow, medium, and wide sizes.
- Check keyboard navigation, focus, readable text, empty states, and long project names and paths.

### First run

Add a short first-run checklist that guides users through:

1. Choosing a project folder.
2. Creating a project or linking an existing one.
3. Checking required runtimes and tools.
4. Starting the project and opening it in a browser.

Explain which Yard features are optional, which actions may download dependencies, and which actions may ask for administrator authorization.

### Project Doctor

Add a project diagnostics view that says:

- What Yard detected.
- What is missing or blocking Start.
- What Yard can fix directly.
- What requires a user action in a terminal.
- Where to find the relevant logs.

Make fixes explicit. Do not silently install runtimes, change a project’s database, or edit project configuration.

### Settings

Organize Settings into short, clearly described sections:

- Project folders and the default project folder.
- Terminal choice, defaulting to Omarchy’s configured terminal.
- Update checks, showing what is checked and how often.
- Optional features, with an explanation beside each toggle.
- Front-door status and repair or removal actions.
- Yard configuration and state locations.

Add a setting only when there is a specific behavior users need to control. Avoid a large collection of unexplained toggles.

### Completion criteria

- A new user can finish the first-run checklist without needing the README for routine steps.
- A project that cannot start tells the user why and what to do next.
- Settings clearly show each enabled feature and its effect.
- The window remains usable at the supported minimum size.

## Phase 2 — Visible install workflow

Make project creation and installs understandable without forcing every user into the same workflow.

### Work

- Add **Show install in terminal**, enabled by default for new-project creation.
- Use the terminal selected in Settings, or Omarchy’s configured default if none was selected.
- Show the project name, destination, and command before starting.
- Show clear progress, success, failure, and cancellation states in Yard.
- Keep logs available in Yard after the terminal closes.
- Offer a quiet/background option for experienced users.
- Make terminal behavior consistent across project creation, dependency setup, Laravel CLI installation, and other long-running installs.

### Completion criteria

- Users can see what is running and where it is running.
- Closing or cancelling an install leaves project state understandable and recoverable.
- Yard never reports success when the install failed.
- Terminal selection works consistently across all install flows.

## Phase 3 — Beta 15: Xdebug

Add PHP debugging controls that are safe and clear for multiple PHP versions.

### Work

- Show Xdebug status for each installed PHP version.
- Explain which PHP version a setting affects.
- Require confirmation before enabling Xdebug.
- Make disabling Xdebug straightforward.
- Show when the current project’s PHP version differs from the version being configured.
- Provide a clear recovery path if the PHP configuration becomes invalid.

### Completion criteria

- Users can tell which PHP version has Xdebug enabled.
- No PHP version is changed without an explicit action.
- A failed configuration change can be diagnosed and reversed.

## Phase 4 — Beta 16: Read-only AI surface

Add an optional project summary that can use AI without giving it access to secrets or shell execution.

### Work

- Show the exact project information that will be shared before sending it.
- Exclude `.env` files, credentials, private keys, and other sensitive content.
- Provide read-only project status; do not allow arbitrary shell commands or project edits.
- Make the provider and network behavior clear.
- Keep the feature off until configured.
- Offer a local provider when it can be supported reliably.
- Show the response source and allow users to clear saved conversation data.

### Completion criteria

- Users can inspect the data before any request leaves the machine.
- The AI surface cannot execute shell commands or modify project files.
- The feature is optional and its data retention behavior is explained.

## Phase 5 — Beta 17: Sharing

Add deliberate, limited sharing only after its scope and maintenance requirements are settled.

### Work

- Let the user choose exactly what to share.
- Show whether the project, a preview, or a development service will be reachable.
- Require an explicit confirmation before creating a share.
- Give every share an expiration and a clear revoke action.
- Keep sharing disabled by default.
- Never include secrets or expose unrelated local services.
- Explain any third-party tunnel or service involved before using it.

### Completion criteria

- Users can see what is reachable and for how long.
- A share can be revoked immediately from Yard.
- Expiration is enforced, and no share starts automatically.

## Phase 6 — Beta 18: Configuration and removal

Make Yard’s footprint understandable and removal predictable.

### Work

- Show Yard’s configuration, state, logs, generated front-door files, and Yard-owned services in one inventory.
- Explain which files are Yard-owned and which belong to projects or other tools.
- Provide a removal preview.
- Remove Yard’s own files and services only after confirmation.
- Preserve project folders and user data by default.
- Make deletion of optional Yard data a separate, clearly described choice.
- Document how to restore or repair the front door independently from removing Yard.

### Completion criteria

- Users can see what removal will affect before confirming.
- Projects and data are preserved unless the user separately chooses to delete them.
- Yard-owned services and generated files are cleaned up without removing unrelated system components.

## Phase 7 — Release candidate and big beta

### Verification

- Run the complete automated test suite and Omarchy plugin validation.
- Test a clean install and an upgrade from the prior beta.
- Test project creation, setup, runtime management, Start/Stop, services, Xdebug, sharing, and removal.
- Test with existing projects and services present.
- Review the full UI at different window sizes and with keyboard navigation.
- Verify logs and recovery instructions for failed operations.
- Review privacy and security behavior for AI, sharing, downloads, and destructive actions.
- Attach the test report to the release checklist; every required suite group must pass or have an explicit, reviewed reason it cannot run in that environment.

### Release materials

- Publish a migration guide and release notes.
- Add a beginner walkthrough from first launch through starting a project.
- Update requirements and feature coverage in the README.
- Clearly label any project types or runtime update checks that Yard does not yet support.

## Defer until after the big beta

- Adding many more project templates or service types.
- Expanding runtime support beyond workflows that Yard can create, diagnose, and test reliably.
- Adding feature toggles without a clear user need.
- Building a custom sharing backend before choosing and documenting a maintainable sharing design.
