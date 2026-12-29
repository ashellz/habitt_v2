import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/billing_service.dart';

void main() {
  // Habitt Sync waits for this before it starts
  test('identifying completes, also for a second caller', () async {
    final work = Completer<void>();
    var runs = 0;
    Future<void> run() {
      runs++;
      return work.future;
    }

    final first = BillingService.shareRunning('uid', run);
    final second = BillingService.shareRunning('uid', run);
    work.complete();
    await Future.wait([first, second]).timeout(const Duration(seconds: 1));
    expect(runs, 1);

    // the next one runs again
    await BillingService.shareRunning(
      'uid',
      run,
    ).timeout(const Duration(seconds: 1));
    expect(runs, 2);
  });
}
