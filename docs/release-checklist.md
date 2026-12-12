# Yard release checklist

This is the checklist for v0.1.0-beta.16. The version in `manifest.json` matches that tag.

Regenerate the automated report from the repository root:

```bash
bash tests/release-report
```

Release validation leaves `YARD_TEST_GROUPS` unset. The report runs the isolated suite itself.

## 2026-12-12 Beta 16 report

- Minimum Omarchy version: 4.5.
- Installed Omarchy version: 4.6.0-1 (`omarchy version`).
- Supported-release comparison: passed.
- Isolated suite: 56 passed, 0 failed, 0 skipped. Every group ran. Slow groups are lifecycle, services, and downloads. The last case checks that the Settings and Applications screens have an English string for every phrase they display, and that share and removal stay behind a second click.
- `omarchy plugin validate .` passed.
- `qmllint -I /usr/share/omarchy/shell ./*.qml` passed.
- `git diff --check` passed.
- Offscreen Settings previews showed Sharing at 1040 and 560 pixels, and Remove Yard at 1040 pixels. The confirmation text, expiration, project name, and inventory were visible. Quickshell reported no QML errors for those loads.

Group totals from that run:

| Group | Result |
| --- | --- |
| shell | 13 passed |
| cli | 4 passed |
| discovery | 2 passed |
| lifecycle (slow) | 13 passed |
| services (slow) | 7 passed |
| downloads (slow) | 4 passed |
| updates | 6 passed |
| security | 4 passed |
| ai | 3 passed |

The isolated suite covers project creation through fake installers, runtime install and update checks, Start and Stop recipes, services, Xdebug, sharing, and removal. The upgrade case keeps projects, service data, and settings from a prior beta. Sharing stays off until `--yes`, and the stored share does not contain the fixture secret. Removal keeps the project and service data unless `--delete-data` is passed.

The current working-tree validation also covers preservation of AI and sharing
preferences when project roots change, AI preview path redaction, paths with
spaces, the Omarchy default terminal, and paginated Yard release metadata.

## Discovery benchmark

`bash tests/benchmark-sites` produced the following disposable-fixture results
on the current machine:

| Projects | Discovery time (latest sample) |
| ---: | ---: |
| 1 | 0.822 s |
| 10 | 1.698 s |
| 40 | 4.657 s |
| 100 | 4.516 s |

The benchmark is opt-in and never uses real Yard state or projects. The current
40-project result is above the 3-second target, so the discovery-cache phase is
not complete and this is not yet a release gate pass.

## Window smoke

`bash tests/ui-smoke` passed for English, Arabic, and Danish on 2026-12-12.

- The window opened and closed.
- Right and Left moved through a favorite project, a normal project, and a hidden project. Arabic runs right to left, so Right moves the other way.
- Down left Applications for Services, and Up returned.
- A failed start showed the doctor and a recovery sentence.
- The project list stacked at a narrow width and sat beside the detail at a wide width.
- The shell search string followed the language. Yard's own Sharing title stayed English, because Yard ships English.
- The accent color followed an isolated theme file: `#ff00aa`, `#00aa44`, and `#3366ff`.

The smoke uses its own home directory. It does not restart the desktop session you are using. After this release is installed, open Yard from the bar to see it there.

A clean copy of the tree passed `omarchy plugin validate .`. The upgrade case in the suite keeps projects, service data, and settings from a prior beta.

## Explicitly out of this beta

- No sharing tunnel and no custom sharing service. A share is a name and an expiration on this computer.
- No extra project templates or service types.
- Database and search container images are not part of automatic update checks.
