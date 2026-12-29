# AGENTS.md

dot configures, verifies and restores a personal macOS setup.
`config/*.conf` declares settings, `dot check` compares them with the Mac
and `dot apply` fixes differences. README.md points to the human docs in
`docs/`, published by `site/` (Blume). Run `bin/dot --help` from the repo
root. In scripts, call `dot` by its path since the shell function only
exists in interactive zsh.

## Before adding a responsibility

Use [Architecture](docs/05-extend/05-architecture.mdx) for scope, command
ownership and worked examples. Answer these questions in the proposal.

1. What part of the environment does this configure, verify or recover?
2. Which requirement does the native tool leave unmet?
3. How can we inspect the result without changing anything?
4. How can we apply it repeatedly without unintended effects?
5. Can the underlying tool still work day to day without invoking dot?

If an answer is missing, explain the gap before expanding scope. Existing
commands remain in use. A target design alone never authorizes
changing access, migrating credentials or removing an integration.

## Rules

- Never modify a resource whose current state could not be determined.
  Confirm absence before creating anything. Check prerequisites before
  dependent writes. Report an inconclusive required read with `unverified`,
  keep independent settings running and keep raw errors and values private.

- Run `dot check` freely: it never changes anything. It never needs Touch ID
  or a password either; keep it that way when adding settings.
- Ask before `dot apply`, before anything that uses sudo, and before any other
  command that changes the machine (including `dot clone`, `dot update` and `dot upgrade`).
- Never commit `dot.toml`, secrets, or machine-specific values.
- Never rewrite shared files such as `~/.zshrc`: only the marked
  `# >>> dotfiles` block belongs to the repo. Tools may append to the rest.
- What runs on the Mac comes from the live copy, `~/.local/share/dotfiles/live`
  (`src/lib/live.sh`): a worktree of the repo at origin's main, which
  `~/.zshrc`, every link into `~` (`config/home/`, hooks) and the
  shell's `dot` point to. Only `dot update` moves it, forward along main. A
  branch or unmerged change in a working copy runs nowhere: test it with that
  copy's `bin/dot`, never by editing the live copy. Without the live copy,
  nothing falls back to the working copy: settings that need it fail.
  It's only as safe as main: main takes changes through pull requests only
  (a ruleset with the required checks, no force push or deletion), and
  merging is the human's. Never push to main or merge a pull request
  yourself.
- Files under `config/home/` are linked into `~` from the live copy, and apps
  edit them in place (e.g. Zed's settings, `mise use -g`): the change lands
  in the live copy and `dot check` names the file. Treat it as the user's
  change: never revert it without asking; it reaches the repo through a pull
  request. In `dot update`, only prepare tracked edits that already match
  the incoming commit. Keep paths literal and change only the index for
  those edits. Stop on uncertain reads, staged work or untracked files.
  Never clear a Git lock or unstage unrelated work to recover.
- 1Password items this repo creates or uses (not logins) are tagged
  `dotfiles`. For the repo's own items (the SSH key, the `dot.toml` backup)
  don't pass `--vault`: `op` defaults to the built-in personal vault,
  whatever its name (Personal, Private or Employee). Project secrets are the
  exception: `dot secret` uses the vault named under `[secrets]` in
  `dot.toml`.
- Never read or print private keys, tokens or secret values. That includes
  legacy service credentials in Keychain. Public keys come from 1Password's
  agent (`ssh_pubkey`). Interactive setup may invoke the official plugin to
  register public keys and install extensions. Never route agent credentials.
  A project secret's value only travels through pipes (`dot secret`), never
  an argument, a file or the output. Creating or changing a secret's value
  is the human's step.
- Output never shows the content of a file the user owns (`~/.zshrc`, say):
  any line of it may hold a secret. Point to it by line number instead.
  `dot defaults diff` follows this too: its report is counts only (see
  Commands).
- `skills/dot/SKILL.md` teaches agents outside this repo how to use `dot`.
  It's a standard Agent Skill (skills.sh), so keep it agent-neutral, and
  update it in the same change as a command or rule it describes.
- A Claude Code hook that works around an upstream issue links that issue
  in docs/06-agents/index.mdx: check it for updates when you touch agent
  configuration, and remove the hook once it's fixed.
- Each shell you start is a new 1Password session, and every command that
  goes through `op` (shell plugins like `gh` and `vercel`, `dot secret`,
  `dot conf`) can ask for Touch ID again in a new one.
  Batch those commands into one shell call instead of one call each.
- Commits are signed through 1Password (Touch ID). Never bypass signing
  (`--no-gpg-sign`, `-c commit.gpgsign=false`); if signing fails, stop and ask.
- The repo is public. Ask before `git push`, and never rewrite pushed
  history, with one exception: the branches of a stack of pull requests
  (gh-stack) are rebased onto the layer below and force-pushed with
  `--force-with-lease` by `gh stack sync`. That's how stacks work; it never
  applies to `main` or to a branch someone else works on.
- Open every pull request as a draft with `gh pr create --draft`. Keep it
  in draft while pushing changes. Mark it ready with `gh pr ready` only
  when the work is complete and all applicable checks have passed on the
  latest commit. Group follow-up fixes before pushing because each push
  after that can trigger another paid Vercel review.
- Everything in this repo is written in English.
- Prefer the tool's native configuration and the smallest change that
  solves the problem. Demonstrate a failing case before introducing
  additional machinery.
- Keep it minimal: add files and folders only when needed. Update README.md
  and this file in the same change as the structure they describe.
- README.md stays short: what this is and where to go. Details belong in
  docs/, written for someone who uses dot, not for this repo's owner.
- docs/ follows the reader's path: get started, your Mac, your projects,
  extend, agents, reference. A section is a folder with a numeric prefix
  (the order; it's dropped from the URL) and a `meta.ts` with its title.
  Each page is `.mdx` with `title` and `description` in its frontmatter and
  starts at `##`; code blocks are fenced with a language. Link pages by
  relative path (`../03-your-mac/05-editor.mdx`); `pnpm --dir site exec
  blume validate` must find no broken links.
- Hammerspoon can control any app and runs arbitrary Lua. Review the
  linked files in `config/home/.hammerspoon/` like code. `init.lua` enables
  Launch on Login through `hs.autoLaunch` and loads `windows.lua` for tiling.
  Share the read-only process probe between check and apply. Count declared
  shortcuts separately from active bindings. Only apply may open a stopped app. Keep IPC and
  AppleScript access off. Report binding failures in the Hammerspoon
  console and check Accessibility without prompting. Test with the Lua
  fixture before loading on a Mac. Pass shortcut values through a setting
  that writes a data file (like `~/.hammerspoon/tiles`), never Lua.
- Document current behavior in usage guides. Keep target behavior and open
  decisions clearly labeled in Architecture. Put the history of a decision
  and discarded alternatives in commit messages.
- Record every step a clean machine needs in docs/02-get-started/, with
  details in the topic's page.

## Layout

| Path                     | Holds                                                   |
|--------------------------|---------------------------------------------------------|
| `bin/dot`                | the dispatcher: finds and runs `src/commands/dot-<cmd>` |
| `install.sh`             | clean-Mac installer (self-contained)                    |
| `dot.toml`               | personal values, ignored by git; `dot.toml.example` is the template |
| `src/commands/`          | one file per command                                    |
| `src/settings/<topic>.sh`| one function per setting                                |
| `src/lib/`               | shared code; the only code that changes the system      |
| `config/*.conf`          | the owner's declarations (data, never executed)         |
| `config/home/`           | files linked into `~`, mirroring their path             |
| `config/shell/`          | top-level Zsh files load with `dot init zsh`. Source `isolated/op.zsh` only in a separate interactive terminal         |
| `docs/`                  | the docs, one `.mdx` page per purpose                   |
| `site/`                  | the docs site (Blume): config, landing page, `package.json` |
| `tests/`                 | isolated Bats suite, fixtures and mocks. See [tests/README.md](tests/README.md) |
| `skills/`                | Agent Skills for agents outside this repo (skills.sh layout) |
| `plugin.json`            | the repo as an Agent Plugin (spec 1.0.0): the `dot` skill; bump `version` when the skill changes |
| `.github/workflows/`     | `tests.yml` checks shell code and docs on PRs. `agent-plugins.yml` validates `plugin.json`. `verify-mac-setup.yml` runs only on manual dispatch |

`src/` is the engine. `config/` is what the owner wants on the Mac and holds
nothing personal; `dot.toml` holds who they are (names, identities,
organizations). A fork edits `config/` only to make different choices, and
always writes its own `dot.toml`.

## Where things go

| Task                               | Location                                              |
|------------------------------------|-------------------------------------------------------|
| Change a preference                | a line in `config/<file>.conf`                        |
| Install an app                     | `brew cask <name>` in `config/apps.conf`               |
| Install a command-line tool        | `brew formula <name>` or `brew cask <name>` in `config/packages.conf` |
| Install a font                     | `brew cask <name>` in `config/fonts.conf`              |
| Add a third-party package source  | `brew tap <owner/repo>` in `config/packages.conf`, before its packages |
| Find where macOS stores a preference | `dot defaults diff <domain>`, run by the human: it waits for a change in System Settings |
| Add a setting                      | function in `src/settings/<topic>.sh`, line in `config/`, row in docs/07-reference/02-settings.mdx and in its page under docs/03-your-mac/ |
| Add a command                      | `src/commands/dot-<name>` (or `dot-<group>-<sub>`), row in docs/07-reference/01-commands.mdx |
| Put an app's config file in `~`    | `config/home/<path>`, plus a setting that calls `link` |
| Tile windows (shortcut, size)      | `hammerspoon tile` in `config/windows.conf`; docs/03-your-mac/03-windows.mdx |
| Automate something in Hammerspoon | `config/home/.hammerspoon/<name>.lua`, required from `init.lua` and linked in `hammerspoon config` |
| Add a Claude Code hook             | script in `config/home/.claude/hooks/`, `claude hook` line in `config/claude.conf`; docs/06-agents/index.mdx |
| Teach agents elsewhere how to use dot | `skills/dot/SKILL.md`; docs/06-agents/index.mdx |
| Change a language or tool version | `config/home/.config/mise/config.toml` (global); docs/03-your-mac/06-languages.mdx |
| Add something to the shell         | `config/shell/<topic>.zsh`                            |
| Check 1Password Shell Plugin setup | `op plugin gh` and `op plugin vercel` in `config/shell.conf` check the CLI and local setup files. Keep initialization interactive and never load plugins during check or apply. |
| Add a personal value (names, …)    | `dot.toml` (real) and `dot.toml.example` (placeholder) |
| Add a personal collection (identities, organizations…) | one table each in `dot.toml`, commented out in `dot.toml.example`, and a setting that takes `$<path>.*` |
| Show what a line refers to in `dot explain` | `explain_<topic>_<setting>` in `src/lib/<tool>.sh` |
| Support a new system tool          | `src/lib/<tool>.sh`                                   |
| Document a clean-machine step      | a page in docs/02-get-started/, details in the topic's page |
| Document a topic (shell, editor…)  | a page in the docs/ section it belongs to             |
| Document a login (GitHub, Vercel…) | `docs/04-your-projects/03-accounts/<platform>.mdx`, plus its row in that folder's `index.mdx` |
| Document a project secret (GitHub token…) | `docs/04-your-projects/02-secrets/<provider>.mdx` |
| Change the docs site or its landing page | `site/` (`blume.config.ts`, `pages/index.astro`); its look is the rbadillap brand (rbadillap/rbadillap DESIGN.md), in `site/theme.css`: copy token values verbatim, never invent one |
| Change what happens before the repo exists | `install.sh`                                  |

New files in `config/`, `src/settings/`, `src/lib/` and `src/commands/` are
picked up automatically.

## Commands

Each command is an executable `src/commands/dot-<name>` in POSIX sh. Its
header is its documentation; `dot --help`, `dot <cmd> --help` and completion
come from it:

    #!/bin/sh
    # Summary: One line, starting with a verb
    # Usage: dot <name> <args>          (one line per form)
    # Group: core | projects | additional | hidden | <group> (for dot-<group>-<sub>)
    #
    # Description paragraph(s).
    #
    # FLAGS / ARGUMENTS / EXAMPLES / EXIT CODES   (optional sections)
    set -eu

- The dispatcher handles `-h`/`--help`, `help <cmd>`, `--version`, unknown
  commands and suggestions; commands never implement help.
- `DOT_ROOT` is set. Messages go to stderr, prefixed `dot <name>:`; stdout
  carries only the result (for example a path), so scripts and agents can use
  it. Exit codes: 0 success, 1 failure or differences, 2 bad usage.
- Validate input, never overwrite, and leave nothing half-done on failure.
- Commands whose result is a folder (`clone`, `cd`) print only that
  path; the zsh `dot` function from `dot init zsh` cds into it. Add a new one
  to the `case` in `src/commands/dot-init`.
- `dot defaults diff` reads only the domains the human names, and its
  report (stdout) holds counts and change numbers, never a domain, key or
  value. A key's name and type are revealed only when the human asks, on
  the terminal; values never. It writes no code, and any failed read stops
  the comparison. Keep it that narrow.
- Completion candidates come from `src/commands/dot-__complete`; extend it
  when a command takes arguments that can be listed.

## Settings

**config/*.conf** holds data and is never executed. Files are read on fd 3, so
commands run by a setting keep the real stdin.
- One `<topic> <setting> <value>` per line, with no verbs. Lines starting with
  `#` are comments. A file may mix topics.
- Values are split on spaces, except that a whole word `$<path>` is replaced
  by that value from `dot.toml` (`$hostname`, `$git.name` for `name` under
  `[git]`) as a single value, even if it contains spaces.
- `$<path>.*` passes the table path itself, for a setting that reads every
  table under it (`git identities $git.identity.*`). Such a setting lists
  them with `conf_tables`, reads keys with `conf_get`, and adds a note when
  there are none.
- Personal values always go through `dot.toml`, never literally in config/ or
  src/.

**dot.toml** is a strict subset of TOML, read by `src/lib/conf.sh`: `[table]`
headers, quoted strings and comments. Anything else (numbers, booleans,
arrays, inline tables, dotted keys) is an error naming the file and line, so
the file is always valid TOML; keep values as strings. In
`dot.toml.example`, every uncommented key is one the installer's wizard asks
for and `dot doctor` requires; optional collections are commented-out
tables.

**src/settings/<topic>.sh** holds one function per setting, named
`<topic>_<setting>()` (hyphens become underscores).
- Only these functions are settings: `dot` refuses anything else, so lib
  functions can't be called from the command line. Every function in a
  settings file is a setting; helpers belong in `src/lib/`.
- The comment block above each function is its documentation, shown by
  `dot explain`. The first line is the syntax, then three spaces and a short
  description: `# dock visibility <always|autohide|hidden>   what it does`.
  Values written as `<a|b|c>` become completion candidates.
- Validate input and call `fail "<message>"; return` on bad values.
- Call lib functions; never touch the system directly.
- After the lib calls, declare effects:
  - `restart <app>` is done automatically at the end of apply; an app that
    doesn't come back on its own (not the Dock) is reopened.
  - `note "<text>"` adds information under the setting. It never counts as a
    difference.
  - `effect "<step>"` is reported to the user (e.g. log out).
  - `restart` and `effect` are no-ops unless the setting actually changed
    something; notes always show.

**src/lib/<tool>.sh** is the only code that reads or changes the system.
- Each function reads the current value and returns 0 if it matches.
- Otherwise, in apply mode it changes it and sets `DOT_CHANGED=1`. In both
  modes it calls `changed "<what>" "<from>" "<to>" [note]`.
- Mark sudo with the note `sudo` and in the function's comment.
- A pipe returns the last command's status, so a failed query piped into
  `jq`, `awk` or `head` reads as an empty answer. When the failure matters,
  capture the output first (`out=$(cmd) || …`), then pipe it.
- A value embedded in generated shell code (a path in `~/.zshrc`, say) goes
  through `shquote`, never inside double quotes.
- Never print directly; use `src/lib/output.sh`. `src/lib/run.sh` runs
  config files for `dot check` and `dot apply`.
- Current functions:
  - `default` and `default_unset` in defaults.sh
  - `scutil_name` in scutil.sh (sudo)
  - `gitconfig [-f <file>]` in gitconfig.sh (global ~/.gitconfig, or another
    file such as an identity under ~/.config/git/identities/)
  - `brewpkg` and `brewtap` in brew.sh (install only; never uninstall; adopt
    apps installed by hand; tap names are owner/repo, tapped formulae
    owner/tap/name), and `brew_name` to validate a package name
  - `file_block` in file.sh (appends a block if missing) and
    `file_managed_block` (keeps a `# >>> name` … `# <<< name` block, replacing
    it when it changes. Match names literally, allow a description after a
    colon and refuse incomplete or repeated markers. Modes apply on creation);
    neither touches the rest of the file
  - `gh_ssh_key` in gh.sh (check reads GitHub's public key lists with curl,
    no token; apply adds keys via `gh` through 1Password)
    and `gh_ext` (check reads gh's extensions folder, since `gh extension
    list` needs a login; apply installs via `gh`; never upgrades)
  - `op_document` and `op_backup_state` in op.sh (back a file up to
    1Password, tagged `dotfiles`, for `dot conf backup`; the state compares
    it with a local record of the last upload, so a full `dot check` reports
    it without Touch ID; a Mac without that record never overwrites an
    existing backup unless `DOT_FORCE=1`)
  - `varlock_telemetry_state` in varlock.sh (Varlock's analytics, read from
    ~/.config/varlock/config.json)
  - `claude_hook_entry` in claude.sh (adds a hook to ~/.claude/settings.json
    when missing; never rewrites or removes the rest, which Claude Code edits)
  - `hs_reconcile` in hammerspoon.sh compares resolved declarations with
    complete managed blocks through `src/lib/tiles.awk`. Only a full or
    windows run can remove shortcuts. Protect declarations in other files
    during a windows run. Prepare one replacement before restarting the app.
  - `hs_process` and `hs_check` in hammerspoon.sh (current user only,
    distinguish a stopped app from an inconclusive lookup)
  - `hs_start` in hammerspoon.sh (open a stopped Hammerspoon when files
    match and coordinate one restart after link or shortcut changes.
    Gate the restart on the Hammerspoon inputs, independently of errors
    in other settings)
  - `link` in link.sh (symlinks a `config/home/` file into `~`, pointing
    into the live copy; backs up an existing file instead of overwriting it)
  - `live_copy` in live.sh (the live copy exists and sits at origin's main;
    it never moves it, `dot update` does), with `DOT_LIVE`, `live_repo`,
    `live_target`, `live_exists` and `live_changed`
  - Helpers that aren't checks: `ssh_pubkey` in ssh.sh (a public key from
    1Password's agent by item title, no Touch ID), `key_combo` in keys.sh
    (`cmd+opt+left` to a key code and modifier flags), `shquote` in
    shquote.sh (a value as a single-quoted literal for generated shell code),
    and `conf_parse`,
    `conf_get` and `conf_tables` in conf.sh (dot.toml; `run.sh` keeps the
    parsed values in `DOT_CONF`)
  - For `dot secret`: `op_secret_ref`, `op_secret_exists`, `op_secret_add`,
    `op_secret_update` and `op_secret_list` in op.sh (API Credential items
    tagged `dotfiles`; add and update take the value on stdin), and in
    secret.sh the commands' shared steps (`secret_args`, `secret_vault`,
    `secret_read_value`, `secret_attach`)
- `explain_<topic>_<setting> <value>...` is optional: `dot explain` prints
  what it returns under a whole line, such as a package's description and
  version (`explain_brew_formula`, `explain_brew_cask`). It only reads,
  never needs Touch ID, and prints nothing when it has nothing to say.

**config/home/** mirrors `~`. Keep app settings in the format the app writes
back (Zed: plain JSON, no comments).

## install.sh

- It runs before the repo exists, via `curl`, so it must stay self-contained:
  it never sources src/.
- It never runs `git`, `python3`, `make` or `cc` before confirming the
  Command Line Tools exist at `/Library/Developer/CommandLineTools`.
- It shows its plan before changing anything. Every step is skipped when
  already done.
- All code lives in functions, and `main "$@"` stays the last line, so a
  truncated download never runs.
- Agents run `sh install.sh --yes --no-apply` without a terminal. Missing
  personal values stop setup after cloning. With values, stop after check.
  Only a completed check can offer apply. The installer sets
  `DOT_INSTALL_CHECK=1` for update so a report with findings returns 3.
  Ordinary check and update exit codes stay unchanged.
  With no flags and no terminal it stops before changing anything. Installing
  Homebrew needs sudo; if sudo needs a password, it stops and asks the human
  to run it.
- After cloning, delegate restoration to `bin/dot conf restore`. Keep the
  checksum and record writer shared with backup. Stop on a failed restore
  and keep the wizard an explicit choice.
- The wizard copies `dot.toml.example`, asking for each uncommented
  `key = "value"`; it can't use `src/lib/conf.sh`, so keep the example
  simple (one quoted value per line).
- Use `sh install.sh --dry-run` and `./tests/run '^installer|^restore'`.
  A temporary HOME alone still exposes host tools. Reserve real installs
  for a disposable Mac or VM as described in tests/README.md.
- Run [Verify Mac setup](tests/README.md#verify-mac-setup) manually on
  GitHub-hosted macOS from main. Keep the public clone, synthetic restore
  and `--no-apply` boundary. Never run the runner script on a personal Mac.

## Definition of Done

Review this checklist for every PR. Apply all relevant items and explain
any exceptions in the PR.

- [ ] Meet all acceptance criteria and stay within the agreed responsibility
  boundary.
- [ ] Automate coverage of new or changed behavior where practical. For a
  reproducible bug, show the regression test failing before the fix and
  passing afterward.
- [ ] Where applicable, verify that a second apply makes no persistent
  writes, triggers no restarts and requests no unnecessary authorization.
  Verify that unmanaged content survives both runs.
- [ ] Review documentation in every PR. Update affected guidance in the
  same PR and identify the files changed or explain why the existing
  guidance is still accurate.
  - Keep `README.md` current for product, setup and structure changes.
  - Update the relevant `docs/**/*.mdx` pages for behavior, examples and
    troubleshooting.
  - Update `AGENTS.md` for contributor rules and `skills/dot/SKILL.md` for
    changes to commands or instructions for agents using dot.
  - Update command help and setting comments when their behavior changes.
- [ ] Run the applicable checks below and confirm CI passes. Report what
  was automated, what you verified on a real Mac and what remains
  unverified. A simulation cannot establish what happened at login.

## Verify

- `sh -n` for every changed script (POSIX sh: `dot`, `install.sh`,
  `src/**`), `zsh -n` for `config/shell/`, and `/usr/bin/jq .` for JSON under
  `config/home/`.
- `bin/dot check [<file>]` exits 0 when the Mac matches, 1 on differences or
  errors, and 2 on bad usage or a missing or invalid `dot.toml`.
- Run `./tests/lint` and `./tests/run` from the repo root. Follow
  [tests/README.md](tests/README.md) for setup and manual checks. Reproduce bugs
  in the isolated suite before fixing them, then rerun the full suite. Exercise
  units under `/bin/sh` and CLI behavior through the staged dispatcher. Review
  absolute paths and mock system calls before testing a new path.
- `bin/dot doctor` must pass. Keep it and `dot check` passive. Only run
  [login checks](docs/04-your-projects/03-accounts/index.mdx#check-a-login)
  when needed. They can prompt for approval.
- `bin/dot --help` and `bin/dot <cmd> --help` must render; `bin/dot __complete …`
  must list what completion should offer; `bin/dot explain <topic>` must show
  a new setting's documentation.
- To test an apply path without touching real settings, source the libs in a
  subshell with `DOT_MODE=apply` against a throwaway defaults domain, then
  `defaults delete` it.
- Test `dot clone` against a throwaway `CODE_DIR=$(mktemp -d)`,
  never ~/code.
- Test the live copy and `dot update` with a throwaway `HOME`, a bare repo as
  origin and a clone of it as the working copy: no network, no 1Password.
- After an approved apply, `bin/dot check <file>` must be all ✓.
