---
name: dot
description: How to use `dot`, the command that sets up and maintains this Mac from a dotfiles repo, from any project. Use whenever a task clones or forks a GitHub repo, stores or attaches a project secret (API keys, tokens, .env.schema), needs a login for gh, vercel or another account CLI, installs an app or command-line tool, changes a macOS preference, or the user mentions `dot`. Read it before reaching for git clone, brew install, defaults write or a token in a file.
---

# dot

This Mac is set up as code by a dotfiles repo, and `dot` is its single entry
point: it clones projects, keeps project secrets in 1Password,
and keeps the Mac matching the repo's `config/`. Prefer it over doing the
same thing by hand, so the Mac stays reproducible and no secret lands on disk.

## Finding it

The zsh function `dot` only exists in interactive shells, and an agent's shell
may have the function without `$DOT_ROOT`. Call the binary by its path. An
interactive zsh loads dot's setup, so it knows the repo:

```sh
DOT_ROOT=${DOT_ROOT:-$(zsh -ic 'printf %s "$DOT_ROOT"' 2>/dev/null)}
"$DOT_ROOT/bin/dot" --help
```

If `DOT_ROOT` is still empty, dot isn't set up on this Mac: say so and stop
instead of doing its work by hand.

`dot <command> --help` documents every command; trust it over this page when
they differ. The human docs are in `$DOT_ROOT/docs/`.

## What you may run, and what waits for the human

Run freely (they change nothing and never ask for Touch ID):

- `dot check [<file>]`: compares the Mac with `config/`.
- `dot explain [<topic>]`, `dot doctor`, `dot --help`, `dot <cmd> --help`.
- `dot clone --resolve <repo>`: prints `owner/repo` without cloning.

Ask first:

- `dot apply`, `dot update`, `dot upgrade`, and anything with `sudo`.
- `dot clone` writes to `~/code`.
- `gh repo fork` can create a repository on GitHub.
- `dot conf restore`: it replaces `dot.toml`.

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

## Window shortcuts

`dot check windows` leaves Hammerspoon alone. An approved `dot apply windows`
restarts it once after link or shortcut changes. With matching files, apply
only opens a stopped app. The linked `init.lua` enables Launch on Login.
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

- Check that `gh` resolves to the managed GitHub shim. If it does not,
  stop before relying on its credential selection. Never run `gh auth login`.
- Vercel uses the official plugin in a human terminal. Never start a native
  login or invoke the personal plugin to obtain agent access. Check scripts
  and Varlock schemas for explicit plugin calls before running them.
- A token in the environment that 1Password didn't set (a project's
  `GITHUB_TOKEN`, a stray `export`) is ignored, and the shim says so on
  stderr; `gh` then uses the human's token from 1Password. The message is
  information, not an error. If a `gh` command needs the project's token on
  purpose, ask the human to authorize it. Never set `DOT_OP_SHIM` yourself.
- Your `gh` may run with an agent token limited to some repos, one per
  GitHub owner, chosen by the repo the command targets: `-R`, `GH_REPO`, the
  repo or URL the command names, or the current folder's remote. Outside the
  repo you mean, pass `-R owner/repo`. If the shim says it can't tell which
  remote you mean, pass `-R`. For some owners the human may have chosen their
  own token: then each `gh` call waits for their 1Password approval, so
  batch those calls, and if the approval is denied or doesn't come, the
  command fails; don't retry it in a loop or aim it elsewhere. A 403 or 404 on a repo outside the token's
  repos is that limit working: tell the human and let them run it from their
  terminal. Never reach for their token (`op plugin run`,
  `op read`) to get past it.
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
