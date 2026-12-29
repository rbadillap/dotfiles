# Test dot

Use a Mac with mise and the system shells and utilities. From a fresh checkout,
install the development tools once, then run the offline suite from the root.

```sh
mise install bats@1.14.0 shellcheck@0.11.0 lua@5.4.8
./tests/run
./tests/run 'Dock|block'
./tests/lint
```

No global activation, personal `dot.toml`, live checkout or login is needed.
The optional argument is a regular expression over test names. A missing tool,
empty selection or failed test returns a nonzero status. To reproduce a PR
failure, check out its commit, run the failing test by name, then run the full
suite twice. Check `git status --short` before and after.

Lua is only a test dependency. Run `./tests/run 'window Lua'` to load the
real window module with substitute Hammerspoon APIs, temporary tiles and
a fake movable window. The fixture checks callbacks and console messages.
It cannot establish real desktop permissions or window movement.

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

[Update tests](integration/update.bats) enable real Git for a disposable
clone and bare origin. Only local file transport is allowed. The final check
records the checkout it ran from instead of probing the machine.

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

Run `./tests/run 'inconclusive|preference|currentHost|computer names|^Git |^backup '`
for the #42 regressions. Preference and computer name tests record attempted
writes, deletes and privileged changes. The Git tests use the system Git
config parser only on files in the isolated home, with system config disabled.
The backup tests use synthetic document lists, the system JSON parser and a
mock checksum command. Neither a real vault nor the Mac's settings are used.

### Repeatable apply

Run `./tests/run 'Homebrew|Varlock|scoped Zed|mixed settings|failed Zed|SSH .*link|SSH block'`.
Use the same home for check, apply, check and apply again. Verify a matching
run through both the effects log and the files. A successful exit alone can
hide a rewrite or an unnecessary restart.

| Settings | Observable behavior in the fixture |
| --- | --- |
| [Homebrew and containers](integration/brew.bats) | Independent formula, cask and tap lists, explicit tap before a dependent install, no repeat installs |
| [Varlock](integration/varlock.bats) | System jq reads synthetic JSON. Only the mock CLI changes telemetry. Failed reads stay private. |
| [Zed, shell, SSH, hostname and Dock](integration/repeat.bats) | Link targets and backups, preservation of manual text and modes, exact privileged calls and restarts, scoped changes after failed reads |

Existing tests also cover Git, GitHub, plugins, backups, preferences and
Hammerspoon. These cases exercise shared helpers. They do not cover every
individual Mac preference or validate vendor behavior on a real machine.

### Installation and recovery

Run `./tests/run '^installer|^restore'`. The [installer tests](integration/install.bats)
substitute terminal input and prerequisite paths, guard the Homebrew bootstrap
and replace the remote with a local bare origin. The clone runs the staged
dispatcher, update, restore and check. Apply is a tripwire except in the
explicit handoff test. [Restore tests](integration/restore.bats) use temporary
files and real checksums with injected read, hash and record failures.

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
  and patterns. Keep those existing sites visible for separate review.

## Verify Mac setup

After merging an installer change, open **Actions → Verify Mac setup →
Run workflow** and select `main`. Or run this from the public repo.

```sh
gh workflow run verify-mac-setup.yml --ref main
```

The [manual job](../.github/workflows/verify-mac-setup.yml) runs only on
GitHub-hosted macOS. It needs the runner's Homebrew and Command Line Tools.
Keep [the script](verify-mac-setup) off personal machines. It starts with
an empty home and uses the installer from the dispatched commit.

1. Clone the public repo over HTTPS. Expect setup to stop for a missing
   `dot.toml` before creating the live copy.
2. Run `dot conf restore` with the [test double](mocks/system) serving
   `dot.toml.example`. Compare the restored file and its checksum record.
3. Resume with `--yes --no-apply` and repeat. Verify the live revision,
   link, personal file, backup record and check report on both runs.

Open the setup step to compare the resume and repeat reports. Each shows
the difference count and names any recognized failed or unverified checks.
Missing apps or SSH keys can produce findings even when recovery succeeds.
The [report](mac-setup-report.awk) prints fixed labels only. Unrecognized
diagnostics count as `unidentified check` so paths, values and raw errors
stay private. If main advances during a run, dispatch again from the new
revision.

The checklist below still covers installing prerequisites from scratch,
real 1Password approval, applying settings and desktop behavior.

## Clean Mac or VM checklist

Record the macOS version, dot commit, result and any blocked steps. Use a
disposable Apple Silicon Mac or macOS VM with no personal folders mounted.
Use a separate test account and a synthetic backup. Keep credentials, file
contents and screenshots with personal data out of the report.

1. Start clean. Save a snapshot if available. Follow
   [Install](../docs/02-get-started/01-install.mdx) in Terminal. Verify
   Command Line Tools, Homebrew and the HTTPS clone. Choose the wizard
   with synthetic values and inspect the report before approving apply.
2. Open a new terminal, check shell startup, run `dot doctor` and inspect
   `dot check`. Confirm the live link and review any remaining differences.
   Verify Accessibility and Hammerspoon startup. Test all six shortcuts
   after signing back in and again after a restart.
3. Return to the clean snapshot or a second disposable system. Follow
   [recovery](../docs/02-get-started/02-your-values.mdx) with the test
   account. Verify the 1Password sign-in, CLI approval and restore. Check
   the file against the fixture privately, the live link and the local backup
   result. Repeat setup with `--no-apply` and verify the file was preserved.
4. Record manual results separately from CI. Sign out and discard the
   disposable environment once approved.

## Opt-in checks on a real Mac

Use a test account with permission to make the specific change. Record the
starting state, save work first and get approval before applying settings,
granting access or restarting. Run only the relevant checks.

| Area | Verify | Clean up |
| --- | --- | --- |
| Packages and telemetry | In a disposable setup, compare installed packages and the telemetry preference with the native tools. Verify a repeat apply skips installs and access requests. | Restore the disposable setup. |
| Login and restart | With the app installed, check its login registration. Log out and back in or restart when relevant. Confirm it starts once without opening it manually. | Restore the original login item and running state. |
| Shortcut changes | In a disposable Mac setup, remove a shortcut, apply windows and check that the foreground app receives it. Try a remaining shortcut. Rename and resize it, applying and testing each edit. | Restore the declarations, apply windows and verify both original bindings. |
| Accessibility and shortcuts | With a movable window, have the user approve Accessibility for Hammerspoon if needed. Press a configured shortcut and verify the window lands at the declared position and size, including after login. | Restore the window and any temporary permission. |
| Sign-in | Use an authorized test account. Let the user sign in, then verify the expected identity with the tool's status command. | Sign out of the temporary session and restore the original selection. |
| Signing | With signing configured and approved, sign a disposable local commit through 1Password. Verify the signature against the expected signer. | Remove the disposable repository. Never publish the test commit. |

Report actual observations and anything left unverified. Simulated restarts
cannot establish login behavior, permissions, window movement or account access.
