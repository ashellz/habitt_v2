# Tasks

## 1. Decision

- [x] 1.1 Owner approves the redesigned screens in `mockup.png`, which also settles D5

## 2. When and who

- [x] 2.1 Set version 2.8.0, turn the flag on, replace the cutoff with marking it seen at the end of onboarding; verify with unit tests for update, new user, reinstall and already seen
- [x] 2.2 Pick the variant in a pure function (Plus, syncing, sync ended, date known or not); verify with a unit test for each
- [x] 2.3 Wait for the Plus status, open sheets and pending sync notices (D7); verify with tests that an unknown status shows nothing and stays due
- [x] 2.4 Add `AskKind.whatsNew`; verify that it and the review never share a day, that the review still wins a streak moment, and that Plus claims nothing

## 3. Screens

- [x] 3.1 Build the optional days picture (D3); verify with a widget test, including reduced motion
- [x] 3.2 Build the Plus picture and `PlusBadge` (D3); verify with widget tests: reduced motion, German and large text cover nothing they shouldn't, contrast of the badge text
- [x] 3.3 Rebuild the dialog with two screens and its buttons (D4); delete the 2.5.0 pictures (not the health one, the premade health dialog uses it) and the arrows; verify each variant and that See Insights opens Insights
- [x] 3.4 Remove the thank-you popup and its calls; verify that no reference is left
- [x] 3.5 Add the English strings at the bottom of the ARB file, remove the unused ones
- [ ] 3.6 Translate them into the other 7 languages with the `arb-translate` skill (not available when this was built; they show English until then); verify that no text or button is cut off in German at 320 wide and with large text, in light and dark

## 4. Finish

- [x] 4.1 Update `docs/habitt_plus.md`, `docs/support_asks.md` and `docs/advanced_stats.md`
- [x] 4.2 Run `flutter analyze` and `flutter test`
- [ ] 4.3 Ask the owner to test on a phone: without Plus, with Plus, syncing without Plus, new install
