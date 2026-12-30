import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/util/whats_new.dart';

void main() {
  test('shown until this version was seen', () {
    expect(shouldShowWhatsNew(lastSeenVersion: null), isTrue);
    expect(shouldShowWhatsNew(lastSeenVersion: '2.5.0'), isTrue);
    expect(shouldShowWhatsNew(lastSeenVersion: kWhatsNewVersion), isFalse);
  });

  test('a later release is shown again', () {
    expect(
      shouldShowWhatsNew(
        lastSeenVersion: kWhatsNewVersion,
        currentVersion: '9.0.0',
      ),
      isTrue,
    );
  });

  test('the text follows Plus, then sync', () {
    WhatsNewVariant of({
      bool plus = false,
      bool syncing = false,
      bool ended = false,
    }) => whatsNewVariant(hasPlus: plus, syncing: syncing, syncEnded: ended);

    expect(of(), WhatsNewVariant.offer);
    expect(of(syncing: true), WhatsNewVariant.offerSyncing);
    expect(of(syncing: true, ended: true), WhatsNewVariant.offer);
    expect(of(plus: true), WhatsNewVariant.thanks);
    expect(of(plus: true, syncing: true), WhatsNewVariant.thanks);
  });
}
