// FP-51 (ac-check gap): the conditions on .pcc file lines, end to end. Two
// real .pcc files are read by CampaignLoader and the chosen one is loaded
// by the real SourceFileLoader. A file line whose PRECAMPAIGN fails must
// not be loaded (Java SourceFileLoader.addQualifiedSources); a passing
// one, and a line with no condition, must be. This test fails if the
// loader stops asking CampaignSourceQualifier: every line would load.
// Files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../compat/compat_support.dart' show NullDelegate;

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp51_load_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a file line whose PRECAMPAIGN fails is not loaded; passing lines are', () async {
    void write(String name, String text) => File('${tmp.path}/$name').writeAsStringSync(text);
    write('kept.lst', 'Kept Tongue\n');
    write('needs_other.lst', 'Other Tongue\n');
    write('without_other.lst', 'Lone Tongue\n');
    write('needs_book.lst', 'Book Tongue\n');
    // "Fp51 Other" is installed but not chosen.
    write('fp51_other.pcc', 'CAMPAIGN:Fp51 Other\nGAMEMODE:Fp51Mode\n');
    write('fp51_book.pcc', 'CAMPAIGN:Fp51 Book\nGAMEMODE:Fp51Mode\n'
        'LANGUAGE:kept.lst\n'
        'LANGUAGE:needs_other.lst|PRECAMPAIGN:1,INCLUDES=Fp51 Other\n'
        'LANGUAGE:without_other.lst|!PRECAMPAIGN:1,INCLUDES=Fp51 Other\n'
        'LANGUAGE:needs_book.lst|PRECAMPAIGN:1,Fp51 Book\n');
    await CampaignLoader().loadCampaignLstFile(File('${tmp.path}/fp51_other.pcc').uri);
    await CampaignLoader().loadCampaignLstFile(File('${tmp.path}/fp51_book.pcc').uri);
    final book = Globals.getCampaignByUri(File('${tmp.path}/fp51_book.pcc').uri)!;
    expect(Globals.getCampaignByUri(File('${tmp.path}/fp51_other.pcc').uri), isNotNull);

    final loader = SourceFileLoader(NullDelegate(), [book], 'Fp51Mode');
    await loader.run();
    final names = (loader.getDataSetFacade() as DataSet).languages.map((l) => l.getKeyName()).toSet();

    expect(names, containsAll(['Kept Tongue', 'Lone Tongue', 'Book Tongue']));
    expect(names, isNot(contains('Other Tongue')), reason: 'its PRECAMPAIGN fails: Fp51 Other is not chosen');
  });
}
