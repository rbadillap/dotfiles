# dot

**Your Mac, as code.**

Define how your Mac should be configured, verify its current state, and restore it whenever needed.

dot takes care of your environment so you can work directly with the tools you choose.

Declare your choices in `config/`. Run `dot check` to see what differs, then
`dot apply` when you're ready to make changes. See [Architecture](docs/05-extend/05-architecture.mdx)
for what belongs in dot and [AGENTS.md](AGENTS.md) for how to contribute.

## Install

On a clean Mac (it shows its plan and asks before changing anything):

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/rbadillap/dotfiles/main/install.sh)"
```

To adapt this personal setup, [install from your fork](docs/02-get-started/01-install.mdx).
For a replacement Mac, [restore your personal values](docs/02-get-started/02-your-values.mdx)
before applying settings.

Start with [the docs](docs/index.mdx) to see how it works. The
[shell guide](docs/03-your-mac/04-shell-and-terminal.mdx#check-1password-shell-plugins)
covers the interactive Vercel and GitHub plugins and isolated verification.
See [Accounts](docs/04-your-projects/03-accounts/index.mdx#check-a-login)
to check an individual login.

## Agents

Coding agents in your other projects (Claude Code, Codex, Cursor…) learn to
use `dot` from its [skill](skills/dot/SKILL.md):

```sh
npx skills add rbadillap/dotfiles --skill dot --global
```

More in [Agents](docs/06-agents/index.mdx).

## Tests

[Run the isolated regression suite](tests/README.md) or
[verify setup on GitHub Actions](tests/README.md#verify-mac-setup).

## License

[MIT](LICENSE): fork it and make it yours.
