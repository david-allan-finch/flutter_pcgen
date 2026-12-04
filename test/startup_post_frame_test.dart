// FP-68 point 6 (ac-check 1): the start-up runs after the first frame. The
// load reports progress through PCGenPreloaderController.notifyListeners at
// once; from initState that is during the build, and Flutter refuses it
// ("setState() or markNeedsBuild() called during build"). The plain smoke
// test passes either way (FP-69's await put the load after the build), so
// this one reports progress as the start-up begins, before any await. No
// data is loaded: the hook stops the start-up there.
import 'package:flutter_pcgen/src/app.dart';
import 'package:flutter_pcgen/src/gui3/preloader/pc_gen_preloader_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('progress at the start of the start-up does not throw: it runs after the first frame',
      (tester) async {
    var started = false;
    debugOnStartUp = (context) {
      started = true;
      context.read<PCGenPreloaderController>().setProgress(0.01, 'Starting...');
      return true;
    };
    addTearDown(() => debugOnStartUp = null);
    await tester.pumpWidget(const PCGenApp());
    await tester.pump();
    expect(started, isTrue);
    expect(tester.takeException(), isNull);
  });
}
