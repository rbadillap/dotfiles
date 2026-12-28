# Test dot

Use a Mac with mise and the system shells and utilities. From a fresh checkout,
install the development tools once, then run the offline suite from the root.

```sh
mise install bats@1.14.0 shellcheck@0.11.0 lua@5.4.7
./tests/run
./tests/run 'Dock|block'
./tests/lint
```

No global activation, personal `dot.toml`, live checkout or login is needed.
The optional argument is a regular expression over test names. A missing tool,
empty selection or failed test returns a nonzero status. To reproduce a PR
failure, check out its commit, run the failing test by name, then run the full
suite twice. Check `git status --short` before and after.

The Hammerspoon cases use Lua 5.4.7 to load the actual linked modules with
a [fake Hammerspoon API](fixtures/hammerspoon.lua). Only the staged
dispatcher sees the fake application bundle. The fixtures simulate process
state and file events. They cannot verify macOS registration or delivery of
real events. Follow [Windows](../docs/03-your-mac/03-windows.mdx) for the
separate login and restart checks after deployment.

## Add a regression

Start with a failing case. Record the diagnostic and effects before the fix and
the passing result afterward in the PR. Review the affected docs and examples.

- Put parsing and validation cases in [unit](unit/config.bats). Load
  `../helpers/setup` and use `run isolated /bin/sh -eu -c '…' sh "$REPO"`.
  Bats runs the assertions. The production functions execute under sh.
- Prefer [CLI tests](integration/cli.bats). Call `dot_result` with the expected
  exit code, a diagnostic fragment, the exact effects (empty for none) and
  the command arguments. Check drift, apply, check again and repeat apply.
  Compare files and check for rewrites as in [the block tests](integration/files.bats).
- Keep inputs synthetic. Add only the files needed to [setup](helpers/setup.bash),
  including the symlink checks. The dispatcher resolves its own root, so
  changing HOME alone would still read the developer's configuration.
  The staged copy uses a temporary Homebrew directory in place of
  `/opt/homebrew/bin`. Production code stays unchanged.

Each case gets a private Bats directory, working directory, HOME and TMPDIR.
`isolated` clears the environment and stdin. PATH contains selected utilities,
explicit mocks, guards and the fake Homebrew directory. Bats and the runner
remove temporary state on success and failure. To check cleanup, set TMPDIR
to an empty directory for each run and inspect it afterward.

Review every new path for absolute executables, redirects and access to host
resources. The staging scan catches common absolute paths. It cannot sandbox
arbitrary shell code. Never run a real privileged, network, account, GUI or
service command in a test.

Add the tool to the guard list and support only the necessary arguments in
[the substitute](mocks/system). Enable it with `mock tool` in that case. Record
calls in `$HOME/calls` and mutations in `$HOME/effects` for each invocation.
Make writes visible to subsequent reads. Unknown calls go to
`$HOME/unexpected` and fail teardown even if dot ignores the status.
[Isolation tests](integration/isolation.bats) deliberately catch those failures.
To test the runner in a disposable copy, change a line of `fixtures/updated`
or add `open sentinel || :` inside the fixture setting. Run
`./tests/run 'owned block'` and expect a diff or an unexpected operation.

### Failed reads

The passing baseline uses a failed `mise ls` and requires no install.
For [#42](https://github.com/rbadillap/dotfiles/issues/42), reproduce the
preference bug in a disposable copy by making the autohide read in
`mocks/system` exit 1 with a simulated permission error. Run the Dock case
with `dot_result 1 "autohide" "" apply dock` and inspect the effects.
The old code attempts a write. For removal, fail only the delay read and
try `dot_result 1 "autohide-delay" "" apply dock visibility autohide` with
autohide already on. The old code reports success. Add permanent cases with
the fix. Inconclusive reads must skip dependent changes.

## Reproduce CI

[PR checks](../.github/workflows/tests.yml) run the same lint and test
commands on macOS. The docs job uses Node 24 and pnpm 12.9.1.

```sh
mise install node@24 pnpm@12.9.1
mise exec node@24 pnpm@12.9.1 -- pnpm --dir site install --frozen-lockfile
mise exec node@24 pnpm@12.9.1 -- pnpm --dir site exec blume validate
```

[Lint](lint) parses sh, zsh and Bash separately. ShellCheck checks sh, Bash
and Bats. The [baseline](shellcheck-baseline) counts existing sh findings by
file and rule. A count change prints the diff and diagnostics. Remove entries
as findings are fixed. Review changed lines even when counts match.

- SC1007, SC2034, SC1090 and SC2163 cover grouped empty assignments, state
  shared across sourced files, dynamic sourcing and exporting a variable by name.
- SC2015, SC2016, SC2024 and SC2088 cover conditional chains, literal examples,
  terminal input to sudo and tildes in messages or configuration.
- SC1087 is a regex character class after a variable in `dot-secret-attach`.
  SC2012, SC2035, SC2046, SC2086 and SC2295 flag filename handling, splitting
  and patterns. Keep those existing sites visible for separate review,
  especially the path list in `dot-update`.

## Opt-in checks on a real Mac

Use a test account with permission to make the specific change. Record the
starting state, save work first and get approval before applying settings,
granting access or restarting. Run only the relevant checks.

| Area | Verify | Clean up |
| --- | --- | --- |
| Login and restart | With the app installed, check its login registration. Log out and back in or restart when relevant. Confirm it starts once without opening it manually. | Restore the original login item and running state. |
| Accessibility and shortcuts | With a movable window, have the user approve Accessibility for Hammerspoon if needed. Press a configured shortcut and verify the window lands at the declared position and size, including after login. | Restore the window and any temporary permission. |
| Sign-in | Use an authorized test account. Let the user sign in, then verify the expected identity with the tool's status command. | Sign out of the temporary session and restore the original selection. |
| Signing | With signing configured and approved, sign a disposable local commit through 1Password. Verify the signature against the expected signer. | Remove the disposable repository. Never publish the test commit. |

Report actual observations and anything left unverified. Simulated restarts
cannot establish login behavior, permissions, window movement or account access.
