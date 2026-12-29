---
name: dot
description: How to use `dot`, the command that sets up and maintains this Mac from a dotfiles repo, from any project. Use whenever a task clones or forks a GitHub repo, stores or attaches a project secret (API keys, tokens, .env.schema), needs a login for gh, vercel or another account CLI, installs an app or command-line tool, changes a macOS preference, or the user mentions `dot`. Read it before reaching for git clone, brew install, defaults write or a token in a file.
---

# dot

Use `dot` to check and restore the Mac from the repo's `config/`. It also
keeps clones in a predictable folder and connects project secrets in
1Password to Varlock. Use native GitHub and Vercel commands with the
access granted to the caller.

## Finding it

The zsh function `dot` only exists in interactive shells, and an agent's shell
may have the function without `$DOT_ROOT`. Call the binary by its path. An
interactive zsh loads dot's setup, so it knows the repo:

```sh
DOT_ROOT=${DOT_ROOT:-$(zsh -ic 'printf %s "$DOT_ROOT"' 2>/dev/null)}
[ -n "$DOT_ROOT" ] && "$DOT_ROOT/bin/dot" --help
```

If `DOT_ROOT` is still empty, dot isn't set up on this Mac: say so and stop
instead of doing its work by hand.

`dot <command> --help` documents every command; trust it over this page when
they differ. The human docs are in `$DOT_ROOT/docs/`.

## What you may run, and what waits for the human

Run freely (they change nothing and never ask for Touch ID):

- `dot check [<file>]`: compares the Mac with `config/`.
- `dot explain [<topic>]`, `dot doctor`, `dot --help`, `dot <cmd> --help`.
- `"$DOT_ROOT/bin/dot" clone --resolve <repo>` parses a name locally.
  Use the binary because the interactive function tries to change folders.

Ask first:

- `dot apply`, `dot update` and anything with `sudo`.
- `dot upgrade` refreshes Homebrew before confirmation. Review eligible
  packages even outside `config/` and global mise tools. Project versions
  stay with the project.
- `dot clone` writes to `~/code`. A failed clone can leave an empty owner folder.
- `gh repo fork` can create a repository on GitHub.
- Login checks and `dot secret list` can request account access.
- `dot secret attach` checks the vault and writes a reference to `.env.schema`.
  Varlock resolves the value at runtime.
- `dot conf edit`, `backup` and `restore` can change personal data. Confirm
  the overwrite separately before using `--force`.

The human's step, never yours:

- Typing or changing a secret's value (`dot secret add`, `dot secret update`).
  Give them the exact command to run.
- `dot defaults diff`: it waits for them to change something in System
  Settings.

## Task → command

| Task | Do this | Not this |
|------|---------|----------|
| Get a GitHub repo onto this Mac | `dot clone <repo>`: it prints the path, `~/code/<owner>/<repo>`; then `cd` there | `git clone` into an arbitrary folder |
| Fork a GitHub repo | In `~/code/<your-login>` run `gh repo fork OWNER/REPO --clone`, enter the clone and check `git remote -v` | assuming the remotes are correct |
| Give a project an API key or token | the human runs `dot secret add <project>-<use>`; then `dot secret attach <name> <VARIABLE>` in the project adds it to `.env.schema` | a value in `.env`, a file, an argument or the output |
| See which secrets exist | `dot secret list` (references only, never values) | `op item get` |
| Check that a login works (1Password, GitHub, SSH, Vercel, AWS) | Use the relevant check in `$DOT_ROOT/docs/04-your-projects/03-accounts/index.mdx` with approval. Keep the output private. | `gh auth login`, `vercel login` |
| Install an app, font or command-line tool | a `brew cask <name>` or `brew formula <name>` line in the right `config/*.conf`, then `dot apply <file>` (ask) | `brew install` by hand |
| Change a macOS preference | a line in `config/<topic>.conf` (see `dot explain <topic>`), then `dot apply <topic>` (ask) | `defaults write` by hand |
| Pull the latest dotfiles | `dot update` (pulls, moves the live copy at `~/.local/share/dotfiles/live` to main, then runs `check`; never applies; ask first) | `git pull` in the repo and stopping there, or editing files in the live copy |

A preference with no setting yet means adding one to the repo: follow its
`AGENTS.md`.

## If dot update stops

An app edit already on main can stay in place. Otherwise preserve the file
and inspect `git -C ~/.local/share/dotfiles/live status --short`. Keep Git
locks, staged changes and untracked files intact. For an interrupted update, confirm the
affected paths with the user before unstaging anything. See
`$DOT_ROOT/docs/02-get-started/05-stay-up-to-date.mdx` for recovery.

## Installation and recovery

Preview with `sh install.sh --dry-run`. After approval, use
`sh install.sh --yes --no-apply` to stop for review.
This can install prerequisites and clone the repo. Missing personal values
stop unattended setup after cloning. A failed or cancelled restore stops
setup. Never substitute the wizard without the human choosing it.
If the file was restored but saving its local record failed, check state
directory access and retry the approved restore without `--force`. Verify
the backup line in `dot check`. Keep the previous copy and the live link.

## Inconclusive checks

A `?` on a required setting means dot could not verify it. Check the
reported prerequisite first. Do not use apply, force or credential
replacement to diagnose a failed read. An apply can skip that setting
and still change independent ones. Check again before retrying.

For `dot conf backup`, check local record access and confirm the active
1Password account and a unique tagged document. Stop on a denied or
ambiguous lookup. Only an explicitly approved first overwrite can use
`--force`. Keep document metadata and contents private.

## Window shortcuts

Use `dot check windows` to check settings and the current user's process.
A stopped app or an inconclusive process lookup returns 1. Check Activity
Monitor if the lookup fails. Leave the app alone during check. A running
process and a count of configured shortcuts do not verify Accessibility,
active bindings or window movement. For a failed shortcut, check the
Hammerspoon console for registration, file or permission errors.

Review obsolete shortcuts with the user before applying. A full apply or
`dot apply windows` removes blocks for undeclared shortcuts, including the
last one. A windows run preserves declarations in other files. A single
tile command only adds or updates that binding. For conflicts, point to
the reported lines and ask the user to inspect them privately. Restore
a removed declaration and apply again to bring a shortcut back.

An approved `dot apply windows` restarts Hammerspoon once after link or
shortcut changes. With matching files, apply only opens a stopped app.
The linked `init.lua` enables Launch on Login.
On the first update, choose **Reload Config** once if the app stayed open
without restarting.
Verify Open at Login, Accessibility and all six shortcuts with the human
after a fresh login and again after a restart.

## Output and exit codes

- stdout carries only the result (a path for `clone`, a reference
  for `secret add`); messages go to stderr. Capture stdout:
  `dir=$("$DOT_ROOT/bin/dot" clone owner/repo) && cd "$dir"`.
- Exit codes: 0 success, 1 failure or differences (`check` exits 1 when the
  Mac differs, which isn't an error), 2 bad usage or a missing `dot.toml`.

## 1Password and Touch ID

- Use native `gh` and `vercel` with access explicitly configured for the
  agent. Dot does not select a token by owner. Outside the intended repo,
  pass `-R owner/repo` to GitHub CLI to select the target.
- On missing or denied access, stop and tell the human. Never start a login,
  use a personal plugin or change accounts to get past a denial. Check scripts
  and Varlock schemas for explicit plugin calls before running them.
- Leave GitHub key registration and extension installation to the human
  running `dot apply` from their terminal.
- A token never goes into your shell: no `GH_TOKEN=$(gh auth token)`, no
  `export` of a token, no `op read` into a variable. Your output and
  transcripts are kept on disk.
- A project's secrets go through its `.env.schema` (`dot secret attach`).
  Only when a one-off script needs a secret outside that, hand it a 1Password
  reference and let `op run` inject the value into that process only. `op run`
  also masks the value if the process prints it:

  ```sh
  API_KEY="op://<vault>/<item>/<field>" op run -- bun run scripts/some-script.ts
  ```

- The first command that goes through `op` (`gh`, `vercel`, `op run`,
  `dot secret`, `dot conf`) may ask the human
  to authorize the app you run in. That approval covers the app for a while,
  not one command, so it is no proof the human saw each call. Keep `gh` calls
  together in one shell call and don't fan them out across parallel agents.
- If an approval times out, stop and report. Never retry in a loop.
- Commits are signed through 1Password. Never bypass signing; if it fails,
  stop and ask.
- Never read or print a token, private key or secret value, and never show
  the content of a file the human owns (such as `~/.zshrc`): point to it by
  line number.
