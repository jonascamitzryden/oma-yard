# Changelog

## v0.1.0-beta.16

- Applications has persistent numbered Quick Start steps that can be hidden and restored.
- Project creation can be cancelled safely; Yard keeps partial files and stops only its own process group.
- Settings detects Omarchy's configured default terminal and can use installed Foot, Ghostty, Kitty, or Alacritty terminals.
- AI previews no longer include absolute project paths, file contents, `.env` values, keys, or credentials.
- Project paths may contain spaces without weakening traversal or symlink protections.
- Update results include source metadata and Yard release checks request up to 100 releases.
- Local share records are clearly identified as local-only records, not public tunnels.
- Large lockfiles are bounded during discovery so one project cannot keep Applications loading indefinitely.

## v0.1.0-beta.15

- Applications puts the Doctor and the Start, Browser, and Terminal actions above project details. Left and Right move through the visible project list.
- PHP Xdebug can be enabled per installed mise version after a confirmation, and disabled without changing configuration Yard does not own.
- An optional project summary stays off until Settings chooses On this computer or xAI. The preview leaves out `.env` files, keys, and credentials. Clear saved summary deletes the saved conversation on this computer.
- Sharing stays off until Settings turns it on. A share stores a project name and an expiration. Yard does not start a tunnel, and the share is not reachable from another computer.
- Settings lists Yard's own files and removes them only after a second confirmation. Projects stay. Service data stays unless that deletion is chosen separately.

## v0.1.0-beta.14

- PHP servers Yard starts capture dump() on this computer, tied to the request that made it.
- The Dumps page shows them for that project. Another project does not see them.
- Yard keeps the latest 40. Delete asks first and removes the dump from this computer. Nothing is uploaded.

## v0.1.0-beta.13

- A Git project lists its worktrees under that project. The local name is the project, two dashes, then the branch.
- Create, open, start, stop, and remove. Remove asks first and deletes that worktree only. The main project stays.
- The database choice is shared, fresh, or copy, and only for database/database.sqlite. Yard does not read or change .env.
- Git hooks do not run. A setup command stays stored until you confirm it, and then it is one program from /usr/bin or /bin.

## v0.1.0-beta.12

- The commands yard status, sites, start, stop, browser, services, runtimes, and logs are the stable command line.
- A terminal prints short sentences. --json prints one JSON object. --text forces the sentences.
- Exit 0 on success, 1 when the command fails, and 2 on a usage error.
- Yard does not run an arbitrary shell command.

## v0.1.0-beta.11

- A PHP site that holds its .test name can turn HTTPS on. Yard asks before it trusts a certificate or changes nginx.
- The certificate is only for that one name. DNS and dnsmasq are not changed.
- The HTTP address stays. If setup stops early, the HTTP site is left as it was.
- Vite stays on its own address. Yard does not rewrite it for HTTPS. That note is shown only on a Vite app.

## v0.1.0-beta.10

- One Logs page for the PHP application log, the dev-server log Yard owns, service logs, the front-door log, and the setup-command log.
- Each row shows where the log is and the last lines.
- Clear empties a file only when Yard owns it (dev-server log or setup log).
- A missing file stays on the page and says the file is not there.
- Dumps and Xdebug are not on this page.

## v0.1.0-beta.9

- Service detail shows health, data location, logs, and Restart.
- Database removal keeps files unless Delete the database files is checked.
- Mailpit removal keeps caught mail unless Delete caught mail is checked.
- Creating a database is only PostgreSQL, MySQL, and MariaDB on 127.0.0.1 with the credentials shown.
- A taken port names the process and Yard does not stop a process it did not start.

## v0.1.0-beta.8

- Runtime line names project pin, global pin, or system.
- Yard reads .nvmrc, .node-version, and .tool-versions when they name a version made of numbers.
- If that version is not installed, Applications says so and Start stays off.
- Pin, Same as every terminal, Install, Remove, and Update still write the mise pin.
- Yard does not write .node-version or .tool-versions.

## v0.1.0-beta.7

- Each application says parked, linked, missing, hidden, or favorite, with filters beside language filters.
- Detail shows path, domain, runtime, server, port, and whether Yard owns the process.
- When two projects want the same .test name, both stay listed; the first keeps the name; the other says which folder holds it and Yard does not publish that name for the second.
- A PHP site can answer on another .test name. Adding one does not change dnsmasq and does not change the nginx name of any other site.
- A dotted name is one .test host. Yard does not serve a subdomain unless that full host is added as an alias.

## v0.1.0-beta.6

- Quick start card when no project folder is chosen or no project is listed (choose a folder, create or link, installed runtimes, Start, Browser).
- Cancelling the folder chooser writes nothing.
- One status line: Ready, Setup required, Running, Running without a browser URL, Failed, or Missing.
- Say what to do when the list is empty, a folder is missing, or a start finishes without a local address.
- Yard starts and stops servers and services it created. It does not delete project folders.

## v0.1.0-beta.5

- Redesign after OmaControl: header, grouped sidebar, search, key footer.
- Medium tile keeps the sidebar and stacks list pages.
- Narrow tile uses one page row.
- Show every installed language version, who uses it, and Remove and Update.
- Install Vue CLI and React CLI from Languages.
- Create Vite React and Vue apps from Start, and drop the Vanilla names.
- Keep the Rust starter listening on 127.0.0.1, and show a short starting or stopping message for every app.

## v0.1.0-beta.4

- Create a Vanilla Go app in its own folder, with a page that listens on 127.0.0.1.
- Wait through go run compiling before reporting that no local port opened.
- When a native program exits without listening, say that it finished instead of treating the start as a failure.
- Keep Folder visible next to Start on a narrow Applications pane.

## v0.1.0-beta.3

- Keep the Applications list current after an install finishes.
- Run a refresh that arrives during a scan as soon as that scan finishes.
- Stop the Applications timer from restarting itself.
- Keep Refresh visible under Add an application.

## v0.1.0-beta.2

- Refresh Applications setup state while the page is open.
- Manual Refresh for external-terminal changes.
- Clear stale npm install guidance after node_modules appears.
- Document that workflow.

## v0.1.0-beta.1

- Initial public release of Oma Yard.
- Omarchy-native local development for PHP, Node.js, Go, and Rust.
- Project discovery, runtime management, local services, .test front door, Yard-owned Start/Stop/Browser.
- Public contributor and security guidance.
- Clean history on oma-yard.
