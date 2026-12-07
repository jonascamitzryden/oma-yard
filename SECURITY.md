# Security policy

Yard is an unsandboxed Omarchy shell plugin. It runs with the user's
permissions and can execute project commands, manage local services, open
terminals, and request administrator authorization for documented front-door
setup.

## Reporting a vulnerability

Do not report security vulnerabilities through public GitHub issues or pull
requests.

Use GitHub's private reporting flow from the repository's **Security** tab:

1. Open **Security**.
2. Select **Report a vulnerability** or **New draft security advisory**.
3. Submit the report privately to the maintainers.

You can also try the direct GitHub form:

<https://github.com/jonascamitzryden/oma-yard/security/advisories/new>

If GitHub does not show a private reporting option, contact the maintainer
privately through the GitHub profile before sharing vulnerability details.
Do not post the details in a public issue or pull request.

Include:

- The affected version or commit.
- Affected files, commands, or features.
- Reproduction steps that do not contain secrets or personal data.
- The potential impact and attack conditions.
- Any suggested mitigation.

Redact passwords, API keys, `.env` files, private paths, production data, and
other personal information. Please allow time for private investigation and
coordinated disclosure. Maintainers—not reporters—publish security advisories.

## Security-sensitive areas

Please take extra care with changes involving:

- Shell commands, downloaded dependencies, and package lifecycle scripts.
- Administrator authorization, system services, nginx, dnsmasq, or networking.
- Process groups, PID files, ownership checks, and cleanup.
- Network listeners, wildcard binds, and service credentials.
- Project files such as `.env`, runtime state, and generated configuration.

Never commit credentials, private project paths, or user data.
