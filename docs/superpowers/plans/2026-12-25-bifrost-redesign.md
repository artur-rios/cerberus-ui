# cerberus-ui on Bifrost Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild cerberus-ui's look, logo and icons on Bifrost 0.2.0 without changing a flow, a text or a Key, and end with a pull request that shows before and after.

**Architecture:** cerberus-ui takes `bifrost_ui` as a git dependency. `lightTheme` and `darkTheme` become Bifrost's themes with Cerberus' violet accent. The app has seven pages and no navigation, so it gets no shell: every page keeps its own `Scaffold` and `AppBar` and puts its content in one shared frame, the brand above a centred panel on Bifrost's ground (edge to edge on a phone). The repeated private notice cards share one look drawn from tokens, each with an icon. The three dialogs open through Bifrost. Icons are copied from Bifrost's rendered set. A screenshot harness outside `test/` captures every page before and after.

**Tech Stack:** Flutter 3.50.1 (web, Android, Linux, Windows), `material_ui`, Riverpod, go_router, `bifrost_ui` 0.2.0.

**Spec:** `docs/superpowers/specs/2026-12-24-bifrost-design.md` in the bifrost repository (`/home/dev/repositories/bifrost`): "Breakpoints and how layouts adapt", "Components", "Theme switch", "Logo family", "Icon pipeline", "Rollout after the pilot" (Cerberus' row), "The owner's answers". How an app adopts Bifrost: `docs/adopting.md`, `docs/components.md`, `docs/layout.md`, `docs/tokens.md` there, read at commit `806424a` (`git -C /home/dev/repositories/bifrost show 806424a:docs/adopting.md`): the checkout may be on another branch. The worked examples: `/home/dev/repositories/fortuna-ui` on `feature/bifrost-redesign` (`tool/screenshots/`, `lib/shared/widgets/entry_page.dart`, `lib/shared/widgets/brand.dart`, `test/platform/shells_test.dart`, `test/support/icon_fingerprints.dart`) and `/home/dev/repositories/moneta-ui` on `develop` (an app with no shell).

Work happens in `/home/dev/repositories/cerberus-ui` on branch `feature/bifrost-redesign` from `develop`.

## Global Constraints

- Look only: no API, data, route or flow change. No new screen, setting or navigation; Cerberus has no shell and gets none (`BifrostScaffold` is not used: `test/app/cerberus_app_test.dart` needs exactly one `Scaffold`). Use cases keep their main and alternative flows; every test named after a `UC-` or `AF-` still passes with its assertions as strict as before.
- The 69 strings of `lib/l10n/app_en.arb` stay byte-identical and no ARB key is added. The brand's word is the existing `appTitle`. The only new strings allowed are the ones Bifrost's own widgets carry, listed in the pull request.
- Every widget Key stays, on the same kind of widget where a test reads the widget. Kept by type because tests read them: the theme choice is a `SegmentedButton<ThemeMode>` with its segment keys and order; the intervals are `DropdownButton<PreferenceInterval>`; page actions sit inside an `AppBar`; the settings page shows a `BackButton`; the sign-in page has one `FilledButton`, and a `TextButton` only where it has one today. An existing test changes only where it asserted the old look; each change is listed with its reason, and no assertion is weakened.
- Security behaviour is not touched: `lib/main.dart`'s start-up order, `lib/app/screen_security.dart`, `MainActivity.kt` and its channel, the challenge page's `PopScope`, its `BackButton` and its controllers' lifecycle, and every field's `obscureText`, `autocorrect`, `enableSuggestions`, `autofillHints` and `AutofillGroup`. A frame wraps these states; it does not re-parent or rebuild them.
- The one rule (`docs/adopting.md`): no `Color(0x`, `Colors.`, `styleFrom`, `ButtonStyle(`, `Theme(data:` or `ThemeData` override in `lib/`. Colours from `Theme.of(context)` / `BifrostColors.of(context)`; sizes from `BifrostSpace`, `BifrostRadius`, `BifrostSizes`. A look problem every app would have is reported for Bifrost, not patched here.
- Roboto stays declared in `pubspec.yaml` and bundled (`tool/check_web_bundle.sh` requires it and is not edited); Geist, from the package, is the interface font.
- `tool/check_boundaries.dart` keeps passing unchanged: no feature imports another; what two features share lives in `lib/shared/widgets`; the theme stays in `lib/app`. Nothing stores anything on the web (the theme choice stays in memory there).
- Not touched: `yggdrasil.yml`, `ci/`, `Dockerfile`, `docker/`, `.github/`, `tool/*` outside `tool/screenshots/`, `packages/`, `api/`, `drift_schemas/`, `lib/core/`, `lib/l10n/`, `packaging/`, and `pubspec.yaml`'s `environment`. `pubspec.lock` is committed with the new dependency (every CI script uses `--enforce-lockfile`). Nothing untracked is left outside `build/` (`ci/generated-drift.sh` fails on any).
- App ids, the package name `com.arturrios.cerberus_ui` and the binary name `cerberus_ui` do not change (`InternalName` and `OriginalFilename` in `Runner.rc` stay). The visible desktop window title becomes `Cerberus` (the owner's answer 1 in the spec).
- The dependency is Bifrost's GitHub mirror, `https://github.com/artur-rios/bifrost.git`, path `packages/bifrost_ui`, `ref: 806424a5e513984ffa63dba2e6988f419b1d5f53 # 0.2.0 once it is tagged`. The last commit before the pull request leaves WIP re-pins it to the tag.
- Tests first, named `'Given … When … Then …'` as the neighbouring tests are. The gate is `FLUTTER_SDK_DIR=~/sdk/flutter YGG_CPUS=4 bash ci/analyze-and-test.sh` (workflow lint, format, analyze, boundaries, the bundled tests, the protocol gate); never two heavy runs at once (6 CPUs, 8 GB for everything). Commits: lowercase Conventional Commits, subject at most 50 characters, body wrapped at 72 saying why, authored as the owner, no trailer.
- No release, no merge, no push by a task: the pull request is opened by the controller and merged by the owner.

## Review Focus

1. Signing in on a 360 px phone with the keyboard open (360 × 640, 300 px of bottom inset) and text at twice its size: both fields and the button are reachable by scrolling, nothing overflows; the same on the challenge page. Test in Task 3.
2. A window that crosses 600 px while a password is half typed (a phone turned on its side, a desktop window dragged narrow): the text, the focus and the scroll position are kept. Test in Task 3.
3. A dialog left without choosing, by the barrier, the back button or a drag on a phone's sheet, at 360 px and at 1440 px: sign-out's storage question still means *cancel*, the loss question and the never-warning still mean *no*. Test in Task 5.
4. A failure or a notice read without colour, and by a screen reader: each carries an icon beside its words, and the live region that announced it is still there. Test in Task 4.
5. Dark chosen in the app on a light system, and the reverse, on every page: the bar, the ground, the panel and the dialogs all follow the app's choice, with no strip of the other theme. Test in Task 3 (frame and bar) and Task 5 (dialogs).

---

### Task 1: Screenshot harness and the "before" set

**Files:**
- Create: `tool/screenshots/capture_test.dart`, `tool/screenshots/screens.dart`, `tool/screenshots/screenshot_support.dart`
- Read as the model: fortuna-ui's three files of the same names; `test/support/pump_app.dart` and the fakes beside it here

**Interfaces:**
- Produces: `flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=<name>` writes `build/screenshots/<name>/<screen>_<theme>_<width>.png`, plus `overflows.txt` and `exceptions.txt` there only when a capture reported one. Later tasks run it with `SHOTS=after` and add no screen without saying so.

- [ ] **Step 1: The screen list.** One entry per state below, each pumped through the real `CerberusApp` with the repository's own fakes and provider overrides, in English, at 360 × 760, 768 × 1024 and 1440 × 900, light and dark (through the stored theme-mode preference, not the platform brightness alone): `setup` (the pending-feature page), `starting` (verifying), `starting-failed`, `sign-in`, `sign-in-notices` (the three session notices at once, if the state allows it; else one), `sign-in-failed` (connection lost, with Retry), `sign-in-refused` (the API's reason), `sign-in-not-kept` (the session-not-kept notice), `challenge` (methods and the code field), `challenge-failed`, `unavailable` (one reason, with its two actions), `not-found`, `settings` (native: no notice), `settings-web` (`isWeb`: with its notice), and three dialogs over their pages: `sign-out-storage`, `sign-out-loss`, `never-warning`.
- [ ] **Step 2: The support.** Real fonts (Roboto from `assets/fonts`, the Material icon font) so no text is drawn as boxes; a fixed device pixel ratio of 1; overflow and exception reports collected per capture and written to the two text files with the capture's name; a stale PNG is deleted before its capture is retried; `debugAllowBannerOverride` and every binding override restored after each capture. The harness changes nothing under `lib/` and is not picked up by `tool/write_test_bundles.dart` (it reads `test/` only: check).
- [ ] **Step 3: Run it on the untouched app:** `flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=before`. Expected: 17 screens × 2 themes × 3 widths = 102 PNGs. An overflow the old app already has is recorded in the report, not fixed. Copy the set to `/home/dev/repositories/.superpowers/pilot/cerberus/before/`.
- [ ] **Step 4: Gate** (`ci/analyze-and-test.sh` as in Global Constraints: `tool/` is formatted and analysed). Expected: exit 0.
- [ ] **Step 5: Commit** `test: add a screenshot harness`.

### Task 2: Depend on Bifrost and swap the theme

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`, `lib/app/theme.dart`, `tool/screenshots/screenshot_support.dart` (load Bifrost's fonts through `package:bifrost_ui/testing.dart`)
- Test: `test/app/theme_test.dart` (create), `test/app/cerberus_app_test.dart` (only if it reads `seedColor`)

**Interfaces:**
- Produces: `lightTheme` and `darkTheme` keep their names and type (`ThemeData`), built by Bifrost with `BifrostAccents.cerberus` as `docs/adopting.md` §2 shows. `seedColor` is removed.

- [ ] **Step 1: Failing tests** in `test/app/theme_test.dart`: `'Given the light theme When its scheme is read Then the primary is Cerberus violet'` (`lightTheme.colorScheme.primary == BifrostAccents.cerberus.light`); the dark twin (`.dark`, `Brightness.dark`); `'Given either theme When its text is read Then the family is Geist'`; `'Given the pubspec When its fonts are read Then Roboto is still declared'` (the file's `flutter: fonts:` lists the family `Roboto`).
- [ ] **Step 2: Run them:** `flutter test test/app/theme_test.dart`. Expected: FAIL (no `bifrost_ui`).
- [ ] **Step 3: The dependency** as Global Constraints pin it, then `flutter pub get`; the lock is committed. **The theme:** the two themes from Bifrost; nothing else in `lib/` changes in this task.
- [ ] **Step 4: Run the tests, then the gate.** Expected: PASS, exit 0. Run the capture with `SHOTS=after`: no `overflows.txt` or `exceptions.txt` beyond what "before" had; say what differs.
- [ ] **Step 5: Commits** `build: depend on bifrost`, `feat: take bifrost's theme`.

### Task 3: The page frame, the brand and the bars

**Files:**
- Create: `lib/shared/widgets/page_frame.dart`, `lib/shared/widgets/brand.dart`
- Modify: `lib/shared/widgets/message_screen.dart`, `lib/features/session/ui/sign_in_screen.dart`, `challenge_screen.dart`, `starting_screen.dart`, `lib/features/preferences/ui/settings_screen.dart`
- Test: `test/shared/widgets/page_frame_test.dart` (create), `test/features/session/ui/sign_in_screen_test.dart`, `challenge_screen_test.dart`, `test/app/cerberus_app_test.dart` (new cases only)

**Interfaces:**
- Produces: `PageFrame({required Widget child, Key? key})`: the body of a page's own `Scaffold`. `CerberusBrand()` above one `BifrostPanel` that holds `child`, at most `BifrostSizes.formMax` wide, centred, scrolling as one page inside a `SafeArea`. From the medium window class up the panel floats on `BifrostColors.ground` inside `context.bifrostPageInset`; in a compact window it runs edge to edge on `background`. The same widgets in every class.
- Produces: `AppBar pageFrameBar(BuildContext context, {required Widget title, Widget? leading, List<Widget>? actions, bool automaticallyImplyLeading = true})`: the theme's bar in a compact window; from medium up painted the ground and flat when the page scrolls under it. Every page's `appBar:` is one.
- Produces: `CerberusBrand`: `AppLocalizations.of(context).appTitle` in the title style, centred; Task 6 puts the mark before it.

- [ ] **Step 1: Failing tests.** In `page_frame_test.dart`: `'Given a 360 px window When a page is framed Then its panel runs edge to edge'` (panel width 360); `'Given a 1440 px window When a page is framed Then its panel is a form wide and centred'` (width `BifrostSizes.formMax`, equal margins); `'Given a 1440 px window When the bar is drawn Then it is the ground's colour'`; `'Given the dark theme on a light platform When a page is framed Then the ground, the bar and the panel are dark'` and its reverse (Review Focus 5); `'Given any page When it is framed Then there is one Scaffold'`. In the sign-in and challenge tests: Review Focus 1 (360 × 640, `viewInsets.bottom` 300, `TextScaler.linear(2)`: no exception, `ensureVisible` on each field and the submit button succeeds) and Review Focus 2 (type in the password field at 360 × 760, resize to 1440 × 900 and back: the text and the focus are kept). Also there: `'Given a phone When the page is drawn Then every control is at least 48 px high'` (the fields, the submit button, the bar's back and actions, each notice's button), for sign-in, challenge and settings.
- [ ] **Step 2: Run them.** Expected: FAIL (no frame).
- [ ] **Step 3: The frame, the bar and the brand**, then each of the six `Scaffold` sites: `appBar: pageFrameBar(…)` with the title, leading and actions it has today, and its content as the frame's `child`. The widths typed today (420, 480, 560) all become the frame's. A page keeps the scrolling widget its tests drive; a second scrollable inside the frame's own is not left to fight it. The challenge page's bare loading `Scaffold` keeps its indicator, on the ground. Typed paddings and gaps in these files become `BifrostSpace` tokens.
- [ ] **Step 4: Run the tests, the gate and the capture.** Expected: PASS, exit 0, no overflow at any width.
- [ ] **Step 5: Commits** `feat: frame every page on bifrost's ground` (and one per group of screens if the diff is large).

### Task 4: Notices, states and the message pages

**Files:**
- Create: `lib/shared/widgets/notice_card.dart`
- Modify: `lib/features/session/ui/sign_in_screen.dart` (`_FailureNotice`, `_SessionNoticeCard`), `challenge_screen.dart` and `starting_screen.dart` (their `_FailureNotice`), `session_not_kept_notice.dart`, `lib/features/preferences/ui/settings_screen.dart` (`_Notice`), `lib/shared/widgets/message_screen.dart`
- Test: `test/shared/widgets/notice_card_test.dart` (create), the six screens' tests (new cases only)

**Interfaces:**
- Produces: `NoticeCard({required BifrostTone tone, required Widget child, Key? key})`: a container in the tone's pair from the theme, the tone's icon at the start (no label of its own: the words beside it say it), `child` in the on-container colour. The private widgets stay where they are and keep their `Semantics(liveRegion: true)`, Keys, texts and buttons; they build their look with it.

- [ ] **Step 1: Failing tests:** `'Given an error notice When it is drawn Then it shows an icon beside its words'` and the neutral twin; for each private notice on its screen, `'Given … When the notice shows Then it has an icon and is still a live region'` (Review Focus 4); `'Given a 360 px window and text at twice its size When the session is not kept Then the notice's buttons wrap and nothing overflows'`.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: The card and the five notices.** The four `TextStyle(color:)` sites go: the card sets the colour for what it holds. Inline actions keep their widget type where a test reads it (Global Constraints); where none does, an action on the text's keyline is a `BifrostLinkButton`. **The message pages:** the icon, the body and the starting page's progress use Bifrost's state views where a view's required fields are what the page has (none gains a title or a string); otherwise they are drawn from tokens inside the frame, and the gap is reported for Bifrost.
- [ ] **Step 4: Run the tests, the gate and the capture.** Expected: PASS, exit 0, no overflow.
- [ ] **Step 5: Commits** `feat: give notices one look and an icon`, `feat: restyle the message pages`.

### Task 5: Settings and the dialogs

**Files:**
- Modify: `lib/features/preferences/ui/settings_screen.dart`, `lib/features/session/ui/sign_out_button.dart`
- Test: `test/features/preferences/ui/settings_screen_test.dart`, `test/features/session/ui/sign_out_button_test.dart` (new cases; an existing finder changes only if the keyed widget is drawn in a sheet)

- [ ] **Step 1: Failing tests** (Review Focus 3 and 5), each at 360 × 760 and 1440 × 900: `'Given the storage question When it is left by the barrier Then signing out is cancelled'`, the same by the back button; `'Given the loss question When it is left without choosing Then nothing is removed'`; `'Given the never warning When it is left without choosing Then the interval is not changed'`; `'Given a 360 px window When the storage question opens Then it is a sheet and its three choices are reachable at twice the text size'`; `'Given a 1440 px window When it opens Then it is a centred dialog'`; `'Given the dark theme on a light platform When a question opens Then its surface is dark'`. And `'Given a phone When settings is drawn Then each segment and each interval control is at least 48 px high'`.
- [ ] **Step 2: Run them.** Expected: the sheet and reachability cases FAIL.
- [ ] **Step 3: The three dialogs through `showBifrostDialog`** (`docs/components.md`: a confirmation; the keyed dialog and buttons keep their Keys and the values they return, a dismissal still returns what it returned). **Settings:** the sections, the theme choice and the two intervals on Bifrost's spacing and type, the controls' types and Keys as they are; on a phone the theme choice fills the row.
- [ ] **Step 4: Run the tests, the gate and the capture.** Expected: PASS, exit 0, no overflow.
- [ ] **Step 5: Commits** `feat: open questions as sheets on a phone`, `feat: restyle settings`.

### Task 6: Logo, icons, names and the platform shells

**Files:**
- In `/home/dev/repositories/bifrost`, on a new branch `feature/cerberus` from `origin/develop` (commit as the owner; do not push): `logos/logos.json` (`cerberus.render: true`), `logos/cerberus/dist/**` (generated), `tools/test/logos.test.mjs` (the rendered-apps pin), `CHANGELOG.md` (`[Unreleased]`, as Fortuna's line)
- Modify here: `web/index.html`, `web/manifest.json`, `web/favicon.png` and the favicons beside it, `web/icons/*`, `android/app/src/main/res/**`, `windows/runner/resources/app_icon.ico`, `windows/runner/main.cpp`, `windows/runner/Runner.rc`, `linux/runner/my_application.cc`, `pubspec.yaml` (assets), `lib/shared/widgets/brand.dart`
- Create here: `assets/brand/mark.png`, `assets/brand/2.0x/mark.png`, `assets/brand/3.0x/mark.png`, `test/platform/shells_test.dart`, `test/support/icon_fingerprints.dart`
- Read as the model: fortuna-ui's Task 9 commits (`d5b2009`, `65c7802`, `d671568`) and its two test files; bifrost `docs/adopting.md` §6

- [ ] **Step 1: Render in Bifrost** with the repository's own script (its README and `tools/package.json` name it); `bash ci/tools.sh` passes. Look at `logos/cerberus/dist/contact-sheet.png`: Cerberus has no small-size artwork, so say whether the lock and its three dots read at 16 and 24 px; if they do not, report it and draw nothing.
- [ ] **Step 2: Failing tests here** in `shells_test.dart`: every icon file this app carries equals Bifrost's by SHA-256 (the fingerprints file, generated by `dart run test/support/icon_fingerprints.dart --write`, names the Bifrost commit); `index.html` links the SVG favicon, the PNG fallbacks and the Apple touch icon and keeps its title and description; `manifest.json` names the four icons, its two colours are Bifrost's background tokens, and its other fields are unchanged (`orientation` included); Android has the adaptive icon with foreground, background and monochrome and the manifest's `android:icon` and label are unchanged; `my_application.cc` and `main.cpp` title the window `Cerberus`; `Runner.rc` says `Cerberus` in `FileDescription` and `ProductName` and `cerberus_ui` in `InternalName` and `OriginalFilename`; the brand shows the mark, excluded from semantics, before the name.
- [ ] **Step 3: Run them.** Expected: FAIL.
- [ ] **Step 4: Copy the set and make the edits**, per platform as `docs/adopting.md` §6 lists them. No runner code is added for a Linux window icon: the Linux icon keeps shipping through the package, which installs `web/icons/Icon-512.png`.
- [ ] **Step 5: Run the tests and the gate; then `bash ci/generated-drift.sh`** with the same environment (alone: it regenerates code and fails on any difference or untracked file). Expected: PASS, exit 0, exit 0.
- [ ] **Step 6: Commits** in bifrost `feat: render cerberus's icon set`; here `feat: replace the placeholder icons`, `feat: name the windows cerberus`, `feat: show cerberus's mark in the brand`.

### Task 7: Changelog and the "after" set

**Files:**
- Modify: `CHANGELOG.md`

- [ ] **Step 1: The entry** under `## [Unreleased]`, in the file's own style and width: what a user sees change (the look and both themes, the frame, notices with icons, questions as sheets on a phone, the logo and icons per platform, the window titles), and what was fixed on the way, each sentence checked against the diff.
- [ ] **Step 2: The final capture:** `SHOTS=after`, 102 PNGs or more, no `overflows.txt`, no `exceptions.txt`; copy to `/home/dev/repositories/.superpowers/pilot/cerberus/after/`. A screen added since Task 1 is named in the report as having no "before".
- [ ] **Step 3: The full gate, then `bash ci/generated-drift.sh`.** Expected: exit 0 both.
- [ ] **Step 4: Commit** `docs: record the redesign in the changelog`.

After Task 7 the controller runs `ci-check web-bundle` and the Linux and Android debug builds in the CI image, composes the evidence sheets into bifrost's `docs/pilot/cerberus/`, and opens the pull requests.
