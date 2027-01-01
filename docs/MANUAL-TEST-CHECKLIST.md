# Manual Test Checklist

Tick these by hand on a real desktop session. Each one belongs in
`docs/VERIFICATION.md` afterwards with the date, macOS version, hardware, and
what you actually observed.

Use disposable folders only. Never point AutoSort at your real Downloads folder
while testing, and never use real work files.

## First run

- [ ] Fresh container: onboarding window appears on first launch.
- [ ] Onboarding explains automatic moving, local storage, why folder access is
      required, rule creation/import, and that unmatched and existing files stay
      untouched.
- [ ] **Start Monitoring** is disabled until a folder is chosen.
- [ ] No file is moved before Start Monitoring is pressed.
- [ ] **Not Now** closes the window and leaves the menu bar item.

## Permissions

- [ ] Choosing the watched folder uses the system panel.
- [ ] Granting access enables Start Monitoring.
- [ ] Quitting and relaunching keeps the folder authorized without re-picking.
- [ ] Moving or deleting the watched folder shows a repair state, not a crash.
- [ ] Repair Access re-grants access.
- [ ] A paused state survives relaunch.

## Rules

- [ ] Create a rule with a source, a file type, and a filename pattern.
- [ ] Save is disabled until a destination is chosen.
- [ ] Invalid filename patterns are rejected with a clear message.
- [ ] Edit an existing rule and confirm the change persists after relaunch.
- [ ] Disable a rule and confirm it stops matching.
- [ ] Reorder rules; confirm a generic rule still cannot outrank a
      source-specific one.
- [ ] Delete a rule.
- [ ] The priority explanation is visible.

## Import and export

- [ ] Export writes a rules file; it contains no bookmark data and no absolute
      paths.
- [ ] Import shows a preview before anything changes.
- [ ] A malformed or future-versioned file is rejected with the rules unchanged.
- [ ] Imported rules stay disabled until their destination is authorized.
- [ ] After authorization, the imported enabled/disabled intent is preserved.
- [ ] Cancelling the import leaves existing rules untouched.

## Routing

- [ ] A new file is moved to the matching rule's destination.
- [ ] An unmatched file stays in the watched folder and is recorded as left in
      place.
- [ ] A pre-existing file is untouched, including after it is modified.
- [ ] A subfolder, package, alias, and hidden file are ignored.
- [ ] A filename that already exists in the destination produces a timestamped
      name and never overwrites.
- [ ] Moving to a destination inside the watched folder is refused.
- [ ] Moving to a destination on another volume is refused.
- [ ] Pause stops moves; files arriving while paused are not sorted later.

## Activity

- [ ] Activity lists timestamp, source, filename, rule, destination, outcome.
- [ ] A failure explains what to do about it.
- [ ] Reveal in Finder works while permission is valid.
- [ ] Clear history asks for confirmation and empties the list.

## Interface and accessibility

- [ ] Keyboard-only: reach the menu bar item, open Settings, move between tabs,
      create and edit a rule, and dismiss dialogs.
- [ ] Visible focus ring on every focused control.
- [ ] VoiceOver reads status, rule summaries, and activity rows sensibly.
- [ ] Status is conveyed by text and symbol, not colour alone.
- [ ] Reduced Motion is respected.
- [ ] Check rendering under both system appearance settings.
- [ ] Narrow settings window, long filenames, and long error text still read.

## Source identification (M0, blocking)

- [ ] 18 real samples across Safari, Chrome, Firefox, Mail, Messages, AirDrop
      collected and recorded.
- [ ] Each sample correctly identified inside the sandboxed app.
- [ ] `docs/M0-SPIKE-PROCEDURE.md` results table filled in.

## Release checks

- [ ] `AutoSort.app` shows the AutoSort icon in Finder and in Get Info, not the
      generic application icon.
- [ ] The mounted disk image’s volume, and the `.dmg` file itself, show the
      AutoSort icon in Finder.
- [ ] Run on macOS 15 and on a current supported macOS.
- [ ] Run natively on Apple Silicon.
- [ ] Run on Intel before claiming Intel runtime verification.
- [ ] Download the packaged ZIP through a browser, unzip it, and confirm macOS
      prompts normally.
- [ ] Confirm the ad-hoc signing disclosure is accurate in the release notes.
- [ ] Confirm the bundle is under 10,000,000 bytes and universal.

## Performance gates

- [ ] Average process CPU below 5% over a five-minute idle measurement with at
      least 100 files present (record hardware and sample size).
- [ ] No continuous whole-folder polling is observed.
- [ ] A single completed download normally routes within five seconds of
      satisfying the readiness checks.
- [ ] A 100-file disposable burst produces no duplicate moves and no data loss.
- [ ] Universal Release `.app` is below 10,000,000 bytes.
