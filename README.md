# Yard

Yard is an [Omarchy](https://omarchy.org) shell plugin for local development on Linux. It creates and finds projects, shows their health, manages language runtimes, runs local services, and starts or stops the development servers it owns.

Yard runs unsandboxed inside `omarchy-shell`. Review the source before enabling it.

Yard is currently in the beta channel. See the [GitHub Releases](https://github.com/jonascamitzryden/oma-yard/releases) page for the current version.

## What Yard does

- Creates Laravel, Livewire, React, Vue, Filament, Statamic, Go, Rust, and TypeScript projects.
- Finds projects in configured folders and folders you add manually.
- Shows each project's stack, runtimes, dependencies, database, and setup state.
- Starts and stops only the development servers and services Yard created.
- Does not delete project folders. Removing a project from Yard only removes the link.
- Opens a running project in the browser without starting it.
- Manages runtime versions through mise, with per-project pins.
- Installs and controls local development services.
- Optionally serves PHP projects through local `.test` domains.
- Shows new project installs in the selected terminal by default; the terminal closes when creation finishes, and the output remains in Yard's log.
- Checks Yard, mise-managed runtime, Laravel CLI, and Mailpit releases without installing anything automatically.
- Can store a local share record containing a project name and expiration. It is off by default and does not open a tunnel.
- Settings can list Yard's own files and remove them after a second confirmation. Project folders stay. Service data stays unless that deletion is chosen separately.

Yard is a general local development workspace manager. Laravel is one supported ecosystem, not a requirement for using the plugin.

Contributors can read [Contributing](CONTRIBUTING.md). Please report security vulnerabilities privately as described in [Security](SECURITY.md), not through public issues.

## Supported projects

| Project type | Create | Applications | Start / Stop | Browser |
| --- | --- | --- | --- | --- |
| Laravel PHP | Yes | Yes | Yes | `http://name.test` |
| Laravel with Livewire | Yes | Yes | Yes | `http://name.test` |
| Laravel with React | Yes | Yes | Yes | `http://name.test` |
| Laravel with Vue | Yes | Yes | Yes | `http://name.test` |
| Filament | Yes | Yes | Yes | `http://name.test` (admin panel at `/admin`) |
| Statamic | Yes | Yes | Yes | `http://name.test` (control panel at `/cp`) |
| Laravel for Go | Yes | Yes | Yes | `http://127.0.0.1:8000` |
| Laravel for Rust | Yes | Yes | Yes | `http://127.0.0.1:8000` |
| Go | Yes | Yes | Yes | Loopback URL when the program listens |
| Rust | Yes | Yes | Yes | Loopback URL when the program listens |
| TypeScript | Yes | Yes | Yes | Vite URL (`http://127.0.0.1:<port>`) |
| React | Yes | Yes | Yes | Vite URL (`http://127.0.0.1:<port>`) |
| Vue | Yes | Yes | Yes | Vite URL (`http://127.0.0.1:<port>`) |

Applications scans folders containing `artisan`, `composer.json`, `Cargo.toml`, `go.mod`, or a `package.json` with a `dev` script. You can also add a recognized project from another location.

Go and Rust projects use specific layouts: Go needs a root `go.mod` and `main.go`; Rust needs `Cargo.toml` and `src/main.rs`. Start runs `go run .` or `cargo run` in a process group Yard owns. If Yard detects a loopback listener in the project folder, Browser opens it. Otherwise the project shows **Running · No browser URL** and Browser stays disabled. If the program listens on all interfaces, Yard warns you to bind it to `127.0.0.1`.

TypeScript, React, and Vue projects are Vite applications. TypeScript uses the `vanilla-ts` template, React uses `react-ts`, and Vue uses `vue-ts`. A standalone Node project needs a `package.json` `dev` script, a Vite dependency, and installed `node_modules` before Start appears. Start runs `npm run dev -- --host 127.0.0.1` and Browser opens the Vite URL once the listener appears. Vite stays on its own address. Yard does not rewrite it for HTTPS.

### Known limitations

- Start and Stop cover PHP projects with `public/index.php`, Laravel for Go and Rust, Vite TypeScript, React, and Vue, and Go and Rust programs. Projects without a known safe run recipe stay Terminal-only.
- A native program that never listens on a local port can run, but it has no Browser URL.
- Projects with recognizable files but without one of Yard's supported layouts or run recipes can appear in Applications while remaining Terminal-only.
- Local share records do not make a project, a preview, or a development service reachable. Yard does not start a tunnel or a sharing service.
- Runtime update checks cover mise-managed PHP, Node.js, Go, and Rust. Database and search container images are not checked automatically.

## Requirements

Yard uses tools only for the feature that needs them.

| Feature | Requirements |
| --- | --- |
| Yard plugin | Omarchy 4.5+ with the Omarchy shell plugin runtime |
| Project discovery | No extra dependency |
| Runtime management | mise |
| Laravel and Filament templates | PHP 8.3+, Composer, Node.js, npm |
| Laravel with Livewire, React, and Vue | PHP 8.3+, Composer, Node.js, npm, Git, Laravel CLI |
| Statamic templates | PHP 8.3+, Composer |
| Laravel for Go | Go 1.27+, Node.js, npm, Git, Laravel CLI |
| Laravel for Rust | Rust 1.99+, Node.js, npm, Git, Laravel CLI |
| Go | Go 1.27+ |
| Rust | Rust 1.99+ and Cargo |
| TypeScript, React, and Vue | Node.js and npm |
| Local container services | Docker and administrator authorization |
| Mailpit | systemd user services |
| PHP `.test` domains | nginx, dnsmasq, NetworkManager, administrator authorization |

Yard checks prerequisites before creating a project. It does not silently install missing runtimes or system packages. Composer and npm may download dependencies and run package lifecycle scripts as your user.

## Installation

Add Yard without enabling it, review the installed files, then put it on the bar:

```bash
omarchy plugin add https://github.com/jonascamitzryden/oma-yard.git

# Review the installed plugin before enabling it.
ls ~/.config/omarchy/plugins/camitzryden.yard
omarchy plugin validate ~/.config/omarchy/plugins/camitzryden.yard

omarchy bar put camitzryden.yard --section right
```

Open Yard by clicking the bar icon. You can also open the standalone window from the app launcher by searching for **Omarchy Yard**. Opening it again focuses the existing window.

If the plugin does not appear after installation, see [Troubleshooting](#troubleshooting).

The plugin is separate from the optional `.test` front door. Yard does not require nginx, dnsmasq, Docker, or administrator access for normal project discovery, runtime management, or starting PHP applications on loopback.

## Using Yard

The window has these sections:

- **Yard** — overview and project shortcuts.
- **Start** — create a project.
- **Applications** — browse, inspect, and control projects.
- **Services** — install and manage local services.
- **PHP** — configure PHP settings per installed version.
- **Lang** — install and select runtimes through mise.
- **Settings** — project folders, the terminal, `.test` domains, update checks, the optional project summary, local share records, and removal.

### First launch

1. Open Yard from the bar icon or from the app launcher as **Omarchy Yard**.
2. Open **Settings** and check the project folders. New installs scan `~/Projects` and `~/Work`. The default folder is where new projects are created. Removing a folder from this list does not delete it.
3. Leave the terminal on **Omarchy default** unless you want new project installs to open in a specific installed terminal. New installs are shown in a terminal, and that terminal closes when creation finishes.
4. Open **Start**, choose a template, read its requirements, and name the project. Create it. Composer, npm, Cargo, or Go may download packages as your user.
5. Open **Applications**. The Doctor sits above the project details. Follow it when a runtime or a folder is missing. Use **Start**, then **Browser** when the project is running. **Terminal** opens in the project folder.
6. Local share records stay off. Removal stays behind a preview and a second confirmation. Neither one runs during this walkthrough.

### Start

Start guides you through:

1. Choose a project category: Laravel/PHP, content management, Go/Rust, or JavaScript/TypeScript.
2. Choose a template.
3. Review its description and requirements.
4. Review database guidance where applicable.
5. Name the project.
6. Create it under the configured default project folder.
7. Finish any setup tasks shown in Applications.

Templates:

- Laravel
- Laravel with Livewire
- Laravel with React
- Laravel with Vue
- Filament
- Statamic
- Laravel for Go
- Laravel for Rust
- Go
- Rust
- TypeScript
- React
- Vue

Project names start with a letter and may contain letters, numbers, and dashes.

During creation, Yard downloads the framework scaffold. Composer, npm, Cargo, and Go commands may run package installers and build steps as your user. The Laravel CLI can be installed from Start when a template needs it.

The visible install terminal closes when creation finishes successfully. You can
cancel a running creation from Start; Yard stops only the process group it
started and keeps any partial project files so they can be inspected or
removed manually.

Yard does not run database migrations automatically. Go and Rust Laravel projects default to PostgreSQL in their upstream scaffolds; Yard does not change a project's database driver.

### Quick start

When Yard has no project folder, or no project is listed, Applications shows a Quick start card:

1. Choose a project folder.
2. Create a project, or link one you already have.
3. Check the runtime it needs. The card lists the PHP, Node.js, Go, and Rust versions already installed.
4. Start the project.
5. Open Browser.

Cancelling the folder chooser writes nothing. Yard starts and stops the servers and services it created. It does not delete project folders.

### Applications

Applications scans the configured project folders. It supports favorites, filters, hiding, and removing a project from Yard without deleting its files. Each application has one status line, and a kind label.

The kind says what the application is:

- **Parked** — a project folder inside a project root.
- **Linked** — a project added by its path.
- **Missing** — a linked project whose folder is gone. Put the folder back, or remove the project from Yard.
- **Hidden** — listed in the Hidden group.
- **Favorite** — kept in the Favorites group.

Filters for Parked, Linked, Favorites, Hidden, and Missing sit with the language filters.

The inspector shows:

- Path, domain, runtime, server type, port, and whether Yard owns the process. The runtime line names where that version comes from: a project pin, the global pin, or the system.
- Detected project type and runtimes.
- Framework and frontend packages.
- Database driver and local database availability.
- Current URL and development port.
- Setup and health status.
- Browser, Editor, Terminal, and Folder actions.

A PHP project with `public/index.php` can have aliases. An alias is another `.test` name for that same site. If another project already holds the name, Yard names the folder that holds it and does not give the name to this project. Adding an alias does not change dnsmasq and does not change the nginx name of any other site.

Health states:

- **Ready** — no setup blocker was detected and the project can be started.
- **Setup required** — a known setup action is required. The setup summary stays on the application.
- **Running** — a Yard-owned development server is active.
- **Running without a browser URL** — the server is active but has no detected local port, so Browser stays disabled.
- **Failed** — the last start ran and finished without keeping a local address open.
- **Missing** — a project added manually no longer exists on disk. Put the folder back, or remove the project from Yard.
- **Ready to configure** — the project is recognized but needs configuration or a supported run recipe.

#### Start, Stop, and Browser

These are separate actions:

- **Start** starts a supported project. It is shown only when the project is not already running and has a supported run recipe.
- **Stop** stops only a server Yard started. It is shown only while that server is running. Yard refuses to stop servers started from a terminal or another tool.
- **Browser** opens an already-running project. It does not start anything. It is disabled until Start has run.

For PHP projects, Start runs a PHP development server on a loopback port in the `81xx` range. Browser opens the project's `.test` address, so the optional front door must be installed for the name to resolve.

For Laravel Go and Rust projects, Start runs `npm run dev` or `laravel dev` and Browser opens `http://127.0.0.1:8000`.

For TypeScript, React, and Vue, Start runs `npm run dev -- --host 127.0.0.1` and Browser opens the Vite listener. For Go and Rust, Start runs `go run .` or `cargo run`; Browser opens the loopback listener Yard finds in the project folder. If there is no listener, Start still reports the project as running and Browser remains disabled.

**Terminal** opens a shell in the project folder. **Editor** opens the project in your editor. **Folder** opens the file manager. **Remove from Yard** removes a manually added project from the list; it never deletes project files.

#### Setup actions

Setup actions may include:

- Run `composer install`.
- Run `npm install`.
- Build the frontend with `npm run build`.
- Install or start the matching local database service.
- Check migration status.
- Open a project terminal to run `laravel migrate`.

Install, build, and migration commands open in a visible terminal so you can see what runs. These actions are explicit. Yard does not run dependency installs, migrations, or database changes during background scanning.

For Laravel Go and Rust, **Check migration status** runs the read-only `laravel migrate:status` command. If migrations are pending, **Run migrations in Terminal** opens a visible terminal with `laravel migrate` without `--force`, so framework confirmation remains visible.

Installing a database service does not change a project's database driver. Switching a project from PostgreSQL to SQLite, MySQL, or MariaDB requires framework-specific dependency and configuration changes.

### Services

Yard installs services on loopback and exposes them only to this computer.

Services and `.test` domains are development tools, not production
infrastructure.

| Service | Port | Notes |
| --- | --- | --- |
| Mailpit | `8025` web UI, `1025` SMTP | systemd user service; a new install listens on 127.0.0.1 |
| MySQL 8.4 | `3306` | Docker; root user with no password |
| MariaDB 11.8 | `3306` | Docker; root user with no password |
| PostgreSQL 18 | `5432` | Docker; `postgres` user, local connections trusted |
| MongoDB | `27017` | Docker; `admin` / `admin123` |
| Redis 7 | `6379` | Docker; no authentication |
| Valkey 8 | `6379` | Docker; no authentication |
| Meilisearch 1.12 | `7700` | Docker; development mode with a key generated by Yard |
| Typesense 27.1 | `8108` | Docker; development search service |
| MinIO | `9000` API, `9001` console | Docker; `minioadmin` / `minioadmin` |

MySQL and MariaDB both use port `3306`, so only one can run at a time. Redis and Valkey both use port `6379`, so only one can run at a time.

Mailpit is downloaded from its GitHub releases, verified, and run with a systemd user unit. A new install listens on `127.0.0.1` and stores caught mail in Yard's private state directory. Docker services use `--restart unless-stopped`, so they return when Docker starts. MySQL, MariaDB, PostgreSQL, and MongoDB store their files in that same private directory. Meilisearch's key is stored there too, not written into a project.

The service detail shows whether the port answers, where the data is, the latest log lines, and Restart. Install, Start, Stop, and Remove stay.

Removing a database keeps its files unless you check Delete the database files. Removing Mailpit keeps caught mail unless you check Delete caught mail. Those choices are separate. Other services remove the container. The Services pane asks before it removes anything.

Creating a database is limited to PostgreSQL, MySQL, and MariaDB. Yard connects to `127.0.0.1` with the development credentials shown on the service. It does not create databases on any other host.

If a port is already taken, Yard names the process that has it and stops. It does not stop a process it did not start.

The credentials above are development defaults. Do not expose these services to a network or use them for production data.

### Logs

Logs is one page for the output Yard already keeps.

| Log | Where it is | Clear |
| --- | --- | --- |
| PHP application | `storage/logs/laravel.log` in the project | No. The project owns that file. |
| Development server | Yard's private `serve` directory | Yes. Yard writes this file. |
| Service | Mailpit's user journal, or `docker logs` for an installed container | No. There is no file Yard owns. |
| Front door | `/var/log/yard-nginx/error.log` | No. |
| Setup | Yard's private `create/log` | Yes, when that file exists. |

Each row shows where the log is and the last lines. A missing file stays on the page and says the file is not there. Clear empties only a server log or the setup log. It does not delete a project, a database, or Mailpit mail. Dumps and Xdebug are not on this page.

### Lang

Lang manages runtime versions through mise:

- **Install** adds a runtime version.
- **Use** selects a global or project-specific version.
- **Remove** refuses versions still used by a project or global pin.
- PHP settings are stored per mise PHP version.
- Xdebug status is shown for each installed mise PHP version. Enable asks for confirmation and only changes that version. Yard-owned Xdebug settings can be disabled again; running PHP servers need a restart for changes to take effect. If Xdebug is not installed for a version, install it for that version first.

Supported runtime catalog: PHP, Node.js, Go, Rust, Python, Ruby, Java, Elixir, Bun, Deno, Zig, .NET, Clojure, Scala, Vue CLI, and React CLI. Vue CLI and React CLI are installed with mise like the other languages. System-installed versions are shown when mise does not manage them.

Using a Node.js version for a project also writes `.nvmrc`. Open a new terminal after switching versions so the change takes effect.

Yard uses a project pin from `mise.toml` when the project has one, then the global mise pin, then the system version. It also reads `.nvmrc`, `.node-version`, and `.tool-versions` when they name a version made of numbers, such as `18.20.0` or `v18.20.0`. For Node.js, `.nvmrc` is read before `.node-version`, and `.tool-versions` is used when neither names a version. If the version the project asks for is not installed, Applications says so and Start stays off. Pin, Same as every terminal, Install, Remove, and Update keep writing the mise pin. Choosing a Node.js version for a project still writes `.nvmrc`. Yard does not write `.node-version` or `.tool-versions`.

### PHP

The PHP page edits the loaded ini settings for each installed mise PHP version:

- Memory limit.
- Maximum upload size.
- Maximum post size.

It can also open the loaded ini file. Invalid sizes are rejected.

Xdebug status is checked separately for each mise PHP version. Yard only writes an Xdebug setting after you confirm the version, and it can remove only a setting Yard owns. If PHP cannot load Yard's Xdebug setting, disable it from Lang or run `yard xdebug disable <version>` in a terminal to remove Yard's setting. Xdebug installation itself is manual; Yard does not install extensions.

### Settings

Settings manages:

- Project folders Yard scans.
- The default folder for new projects.
- The terminal used for long-running tasks, following Omarchy's configured default or an explicit installed terminal selection.
- Whether new project installs appear in a terminal or run quietly in the background.
- Optional local `.test` domains.
- Update-check preferences.

Removing a project folder from Settings only removes it from Yard's scan; it never deletes project files. Preferences are stored in:

```text
~/.config/omarchy/yard.json
```

Yard's runtime state, server PIDs, service markers, and generated front-door configuration are stored in:

```text
~/.local/state/yard
```

When `XDG_STATE_HOME` or `XDG_CONFIG_HOME` are set, Yard uses those locations instead.

## Update checks

Settings can check:

- Yard releases.
- mise-managed PHP, Node.js, Go, and Rust releases.
- Laravel CLI releases.
- Mailpit releases.

Checks are manual by default. Optional automatic checks run at most once per day when Yard opens. Checks use bounded HTTPS requests and cached results. They never install or update anything automatically.

To update Yard, review the change through Omarchy's plugin updater:

```bash
omarchy plugin update camitzryden.yard
```

Database and search container image updates remain manual because changing them may affect compatibility or data.

## Local `.test` domains

The front door is optional and applies to PHP projects with `public/index.php`.

A folder named `shop` answers at `shop.test`. Yard does not answer on a subdomain such as `api.shop.test` unless that host is added as an alias. An alias is one extra `.test` name, such as `shop-admin.test`. A name that contains a dot, such as `api.shop`, is the single host `api.shop.test`. It is not a child of `shop.test`. When two projects want the same name, the first one Yard lists keeps it. The other says which folder holds it.

Install it from Settings or the terminal:

```bash
~/.config/omarchy/plugins/camitzryden.yard/bin/yard front install
```

It may ask for administrator authorization to:

- Install and configure nginx and dnsmasq.
- Create Yard system services.
- Add the `yard0` NetworkManager connection.

Yard serves `.test` names through loopback. It does not replace Wi-Fi DNS or forward ordinary DNS queries. Yard refuses to replace an unexpected existing `yard0` connection or an active or enabled system nginx service.

A PHP site that holds its `.test` name can turn on HTTPS. Yard asks before it trusts a certificate or changes nginx. It does not change dnsmasq or Wi-Fi DNS for this. The certificate is only for that one name, not a wildcard and not an alias. The HTTP address stays. If certificate setup or the nginx change stops early, the HTTP site is left as it was. Vite dev servers are not part of this switch.

Check status:

```bash
~/.config/omarchy/plugins/camitzryden.yard/bin/yard front status
```

Disable only the route:

```bash
~/.config/omarchy/plugins/camitzryden.yard/bin/yard front down
```

Remove Yard-owned front-door configuration before removing the plugin:

```bash
~/.config/omarchy/plugins/camitzryden.yard/bin/yard front uninstall
```

Uninstall keeps nginx and dnsmasq packages, logs, project files, containers, and Yard state files. It removes only Yard-owned configuration and services.

## Worktrees

A Git project in Yard lists its worktrees under that project. The main folder stays the project you already have. Each other worktree gets a stable local name: the project name, two dashes, and the branch, with slashes turned into dashes. A worktree of `shop` on `feature/login` is `shop--feature-login`. When that folder has `public/index.php`, it answers at `http://shop--feature-login.test`.

Create asks for a branch and a database choice: shared, fresh, or copy. Those choices apply only to `database/database.sqlite` when that file is a real file in the main project. Shared points the worktree at the parent's file. Fresh creates an empty file. Copy copies that one file. Yard does not read or rewrite `.env`, and it does not dump MySQL, MariaDB, or PostgreSQL.

Yard creates and removes a worktree with Git hooks turned off. A setup command is stored and shown. It does not run until you confirm it. The confirmed command is one program from `/usr/bin` or `/bin`, not a shell. Remove asks first and deletes only that worktree folder. The main project folder stays.

## Dumps

PHP servers Yard starts capture `dump()`. Each value is stored with the request that produced it, in Yard's state directory on this computer. Nothing is uploaded. Yard keeps the latest 40 dumps for each project. Delete asks first and removes that dump from this computer. One project does not show another project's dumps. A server that is already running picks this up the next time Yard starts it. `dump()` from a program Yard did not start is not captured. Reading dumps is not a stable command.

## Local share records

Local share records are off until Settings turns them on. A record stores the project name and an expiration of 15 minutes, 1 hour, or 4 hours. Yard shows that name and time before it stores them, and the create action asks for a second confirmation. It is not a tunnel and is not reachable from another computer.

Yard does not start a tunnel. The share is not reachable from another computer. Project files, `.env` values, keys, and credentials are not part of the share. Revoke removes the name from Yard's list immediately. An expired share disappears from the list and can still be revoked.

## Migration from an earlier beta

Opening this beta does not rewrite project folders, service data, or runtime pins. A preferences file from an earlier beta loads with the project summary off and local share records off. A later save keeps both off until you choose them in Settings.

`.test` domains, Mailpit, and database services stay as they were. Front-door repair remains **Settings → Local .test domains** and does not remove Yard.

## Security and privacy

- Plugins run with your permissions inside the long-running Omarchy shell.
- Project commands run as your user unless an explicitly documented system action is requested.
- Composer, npm, and package setup scripts can execute code from downloaded packages.
- Yard never displays or logs `.env` credentials.
- Update checks never execute downloaded content.
- Database and service ports are bound to loopback.
- Administrator actions run in a visible terminal or through the system authorization prompt.
- Container credentials are for local development only.
- Removing a service can delete its data. The confirmation calls this out.
- Local share records store a project name and an expiration on this computer. They do not send project files.
- The optional project summary is off until a provider is chosen. Its preview leaves out `.env` files, keys, credentials, file contents, and absolute project paths.
- Removing Yard asks for a preview and a second confirmation. Projects stay. Service data stays unless that box is checked.

Security reports should not be filed as public issues. See [SECURITY.md](SECURITY.md) for the private reporting process.

## Troubleshooting

### The plugin is not visible

Validate the installed copy, then refresh the shell:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/camitzryden.yard
omarchy-shell shell rescanPlugins
omarchy restart shell
```

Yard runs from the installed plugin copy, not from a development checkout. After changing a checkout, sync or reinstall it before testing in the shell.

### Start is missing or disabled

- PHP projects need `public/index.php`.
- Laravel Go and Rust projects need their `package.json` dev script and expected runtime.
- Missing runtimes, Composer, npm, or the Laravel CLI can block creation or startup.
- Finish setup actions in Applications first.
- If you install dependencies in an external terminal while Applications is open,
  the list updates on its own within a few seconds. **Refresh** checks immediately.
- Check the project Terminal for the command's error output.

### Stop does not stop an application

Yard stops only servers it started and still tracks. A server started from a terminal, an editor, or another process manager is treated as external. Stop it from the tool that started it.

If Yard's tracked server has already exited, refresh Applications; the stale state clears on the next scan.

### Browser is disabled

Browser only opens a running project. Click Start first. For PHP projects, install the optional `.test` front door before using the `.test` address.

### A `.test` name does not resolve

```bash
~/.config/omarchy/plugins/camitzryden.yard/bin/yard front status
```

If the status is incomplete, reinstall or repair the front door from Settings. Check that the `yard0` connection exists and that ordinary DNS still works. Yard refuses to make DNS changes when normal DNS is already failing.

### A port is already in use

- PHP projects use loopback ports in the `81xx` range.
- Laravel Go and Rust use `8000`.
- MySQL and MariaDB share `3306`.
- Redis and Valkey share `6379`.

Stop the other process or remove the conflicting service before starting another.

### A database is unavailable

Install and start the matching service in Services, then check the project's `.env` or `DATABASE_URL`. Yard does not rewrite project database configuration.

For Laravel Go and Rust, run migration checks again after the database is reachable. If the check cannot connect, run `laravel migrate` in the project Terminal and read the error there.

### TypeScript or another Node.js project does not start

Start is shown for a `package.json` project when it has a `dev` script and depends on Vite. It also needs `node_modules`. If Start is missing, install dependencies and run the project in Terminal:

```bash
npm install
npm run dev -- --host 127.0.0.1
```

Vite prints its actual local URL. Use `npm run build` for a production build. Projects without a supported run recipe stay Terminal-only.

### A service fails to install

Docker services require Docker and administrator authorization. Mailpit does not use Docker; it needs a working systemd user session.

Check for a port conflict first, then read the error shown in Yard. Removing a service deletes its data, so back up anything you need first.

### Update checks fail

Update checks need network access to GitHub. Offline checks report an unavailable result and do not change anything. Automatic checking is optional and runs at most once per day.

## Commands

These commands are the stable command line. A terminal prints short sentences. `--json` prints one JSON object. `--text` forces the sentences when the output is a pipe. Exit 0 means success, 1 means the command failed, and 2 means a usage error. Yard does not run an arbitrary shell command. The window uses `--json`. Other `yard` commands belong to the window and are not a stable script interface. Local share records and removal are Settings actions, not part of the stable list above.

```bash
yard help
yard status
yard sites
yard start <project>
yard stop <project>
yard browser <project>
yard services
yard runtimes
yard logs
```

`yard sites` refreshes the front-door files in Yard's state directory. It does not change Wi-Fi DNS.

`status` reports how many projects are listed, how many of those Yard is running, how many services are installed, and whether the front door is on. Its JSON fields are `ok`, `action`, `projects`, `running`, `services`, and `front`.

`sites` lists each project. Its JSON fields are `ok`, `roots`, and `sites`. Each site includes `name`, `path`, `missing`, `linked`, `hidden`, `holds`, `lang`, `port`, `devPort`, `hasFront`, and `hasDev`. Other fields may be present. The sentence uses the same words as Applications when those fields are enough: Missing, Name held, Setup required, Running without a browser URL, Running, Ready, or Ready to configure. Setup required follows the composer, npm, and build fields, and a missing local database for Laravel Go or Rust. It does not run the migration check, so that line can differ from the window. Failed is only shown in the window, after a start that exits.

`start` and `stop` start and stop the server Yard owns for that project. `start` JSON includes `ok`, `action` (`start`), and `site`, plus `port` for a PHP site or `dev`, `kind`, and `finished` for a dev server. `stop` JSON includes `ok`, `action` (`stop`), and `site`. It may also include `kind`.

`browser` opens the project URL. Its JSON fields are `ok`, `action` (`browser`), `site`, and `port`.

`services` lists installed services. Each item includes `id`, `health`, `running`, `port`, and `dataPath`.

`runtimes` lists installed languages. Its JSON fields are `ok`, `mise`, and `languages`. Each language includes `id`, `label`, `active`, `source`, and `installed`. `source` is `mise`, `system`, or `none`.

`logs` lists the logs Yard already collects. Each item includes `id`, `title`, `place`, `owned`, and `exists`. A missing file stays in the list.

A failed command prints `ok` false and `error` when `--json` is set. A usage error does the same and exits 2.

## Development

Run the local checks from the repository root:

```bash
omarchy plugin validate .
qmllint -I "$OMARCHY_PATH/shell" ./*.qml
bash -n bin/yard bin/yard-ensure bin/lib/*.sh
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for the contributor workflow and public repository requirements.

## Removal

Settings → **Remove Yard** lists the preferences file, the state folder, and the Yard-owned files in that folder. It says that project folders are kept, and whether service data is present. The plugin directory is not in that list. Front-door repair stays under **Local .test domains** and does not remove Yard.

Removal waits for a second confirmation. That confirmation removes the preferences file, the listed Yard-owned files, and a Mailpit or front-door unit only when Yard wrote that unit. Other units stay. Project folders stay. Service data stays unless you check the separate choice to delete it. Yard cannot undo that deletion.

After Yard's files are gone, remove the program with Omarchy:

```bash
omarchy plugin remove camitzryden.yard
```

`front uninstall` is the separate front-door action. It keeps nginx and dnsmasq packages, logs, project files, and containers. Removing a database or Mailpit from Services keeps its data unless you choose to delete it.

## License

Yard is released under the MIT license. See `LICENSE`.
