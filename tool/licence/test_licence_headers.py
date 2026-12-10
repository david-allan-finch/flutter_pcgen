# FP-173 R3: tests of the header tool's drop rules and its independent
# lost-line check. Run from the repo root:
#   python -m unittest tool/licence/test_licence_headers.py
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import licence_headers as lh  # noqa: E402

HEADER = ['// Copyright 2026 (C) Someone', '//', '// Licence line.']


def body(text):
    """The kept comment lines and code after the new header."""
    out, dropped = lh.new_text(text, HEADER)
    return out.split('\n')[len(HEADER) + 1:], dropped


class DropRules(unittest.TestCase):
    def test_f1_copyright_inside_a_doc_line_is_kept(self):
        kept, dropped = body('// Copyright 2010 (C) Old Author\n'
                             '//\n'
                             '// campaign in rank order, the Section 15 lines (COPYRIGHT), the OGL /\n'
                             '// licence text.\n'
                             '\n'
                             'void main() {}\n')
        self.assertIn('// campaign in rank order, the Section 15 lines (COPYRIGHT), the OGL /', kept)
        self.assertIn('Copyright 2010 (C) Old Author', dropped)

    def test_f1_copyright_and_c_lines_are_dropped(self):
        for line in ['// Copyright 2010 Someone', '// (C) 2010 Someone', '//  * COPYRIGHT 2001 x']:
            kept, dropped = body(line + '\n\nvoid main() {}\n')
            self.assertEqual(kept[0], 'void main() {}', line)
            self.assertEqual(len(dropped), 1, line)

    def test_n1_blank_comment_line_inside_kept_comment_is_kept(self):
        kept, _ = body('// Copyright 2010 (C) Old Author\n'
                       '//\n'
                       '// First paragraph.\n'
                       '//\n'
                       '// Second paragraph.\n'
                       '\n'
                       'void main() {}\n')
        self.assertEqual(kept[:4], ['// First paragraph.', '//', '// Second paragraph.', ''])

    def test_n1_blank_comment_line_next_to_licence_text_goes(self):
        kept, _ = body('// Kept doc.\n'
                       '//\n'
                       '// Copyright 2010 (C) Old Author\n'
                       '\n'
                       'void main() {}\n')
        self.assertEqual(kept[:2], ['// Kept doc.', ''])


class LostLineCheck(unittest.TestCase):
    def test_notice_text_wrapped_any_way_is_expected(self):
        for s in ['This program is free software; you can redistribute it and/or modify it under',
                  '51 Franklin Street, Fifth Floor, Boston, MA 02110-1301, USA',
                  'version 2.1 of the License, or (at your option) any later version.',
                  'under the terms of the GNU Lesser General Public License v2.1+.',
                  'Copyright 2008 (C) Tom Parker', 'Translation of pcgen.core.Foo']:
            self.assertTrue(lh.expected_loss(s), s)

    def test_doc_text_is_not_expected(self):
        for s in ['campaign in rank order, the Section 15 lines (COPYRIGHT), the OGL /',
                  'Shows the licences of the loaded sources.',
                  'Translation of pcgen.core.Foo, with the port\'s own cache']:
            self.assertFalse(lh.expected_loss(s), s)

    def test_lost_lines_counts_each_line(self):
        old = '// A\n// B\n// A\n\nx\n'
        new = '// A\n// B\n\nx\n'
        self.assertEqual(lh.lost_lines(old, new), ['A'])


class FakeJava(lh.Java):
    """Java sources given as text, by class."""

    def __init__(self, sources):
        self.sources = sources

    def source(self, fq):
        return (self.sources[fq], '') if fq in self.sources else (None, 'not-found')


LGPL_HEAD = (' * This library is free software; you can redistribute it and/or modify it under\n'
             ' * the terms of the GNU Lesser General Public License as published by the Free\n')


def java_file(notice):
    return '/*\n' + notice + LGPL_HEAD + ' */\npackage pcgen.x;\n\npublic class X {}\n'


class Notices(unittest.TestCase):
    def test_r4_f1_a_wrapped_notice_is_kept_whole(self):
        j = FakeJava({'pcgen.a.Operator': java_file(
            ' * Copyright 2014 (C) Tom Parker <thpr@users.sourceforge.net> Copyright (c)\n'
            ' * andrew wilson, 2010\n')})
        self.assertEqual(j.copyright_lines('pcgen.a.Operator')[0],
                         ['Copyright 2014 (C) Tom Parker <thpr@users.sourceforge.net> Copyright (c)',
                          'andrew wilson, 2010'])

    def test_r4_f1_three_credits_wrapped_stay_in_java_order_with_their_emails(self):
        j = FakeJava({'pcgen.a.Loader': java_file(
            ' * LstObjecttFileLoader and GenericLoader Copyright 2008-10 (C) Tom Parker\n'
            ' * <thpr@users.sourceforge.net> Copyright 2003 (C) David Hibbs\n'
            ' * <sage_sam@users.sourceforge.net> Copyright 2001 (C) Bryan McRoberts\n'
            ' * <merton_monk@yahoo.com>\n')})
        header, _ = lh.header_for('ported', ['pcgen.a.Loader'], j)
        self.assertEqual(header[:4], [
            '// LstObjecttFileLoader and GenericLoader Copyright 2008-10 (C) Tom Parker',
            '// <thpr@users.sourceforge.net> Copyright 2003 (C) David Hibbs',
            '// <sage_sam@users.sourceforge.net> Copyright 2001 (C) Bryan McRoberts',
            '// <merton_monk@yahoo.com>'])

    def test_r4_f1_the_notice_stops_at_a_blank_line(self):
        j = FakeJava({'pcgen.a.T': '/**\n * Copyright 2008 Andrew Wilson\n * <nuance@users.sourceforge.net>.\n *\n'
                                   ' * Some class doc.\n */\npackage pcgen.a;\n'})
        self.assertEqual(j.copyright_lines('pcgen.a.T')[0],
                         ['Copyright 2008 Andrew Wilson', '<nuance@users.sourceforge.net>.'])

    def test_r4_n1_one_original_keeps_java_order_newest_first(self):
        j = FakeJava({'pcgen.a.N': java_file(' * Copyright 2009 (C) New Person\n *\n * Copyright 2001 (C) Old Person\n')})
        header, _ = lh.header_for('ported', ['pcgen.a.N'], j)
        self.assertEqual(header[:2], ['// Copyright 2009 (C) New Person', '// Copyright 2001 (C) Old Person'])

    def test_r4_f3_several_originals_whole_notices_oldest_first(self):
        j = FakeJava({'pcgen.a.KitLoader': java_file(' * Copyright 2001 (C) Greg Bingleman <byngl@hotmail.com>\n'),
                      'pcgen.b.CDOMKitLoader': java_file(' * Copyright 2008 (C) Tom Parker\n * <thpr@users.sourceforge.net>\n'),
                      'pcgen.b.CDOMSubLineLoader': java_file(' * Copyright 2008 (C) Tom Parker\n * <thpr@users.sourceforge.net>\n')})
        header, _ = lh.header_for('ported', ['pcgen.b.CDOMKitLoader', 'pcgen.a.KitLoader', 'pcgen.b.CDOMSubLineLoader'], j)
        self.assertEqual(header[:3], ['// Copyright 2001 (C) Greg Bingleman <byngl@hotmail.com>',
                                      '// Copyright 2008 (C) Tom Parker', '// <thpr@users.sourceforge.net>'],
                         'the same notice twice is written once')
        self.assertEqual([h for h in header if h.startswith('// Translation of')],
                         ['// Translation of pcgen.b.CDOMKitLoader', '// Translation of pcgen.a.KitLoader',
                          '// Translation of pcgen.b.CDOMSubLineLoader'])

    def test_r4_f3_one_translation_line_when_the_file_has_a_fuller_one(self):
        header = ['// Copyright 2001 (C) X', '//', '// Translation of pcgen.a.KitLoader']
        text = '// Translation of pcgen.a.KitLoader, with the sub-line dispatch of CDOMKitLoader.\n\nimport x;\n'
        self.assertEqual(lh.one_translation(header, text), ['// Copyright 2001 (C) X'])
        bare = '// Translation of pcgen.a.KitLoader\n\nimport x;\n'
        self.assertEqual(lh.one_translation(header, bare), header, 'a bare line is the header\'s own')

    def test_r4_f4_an_own_file_carries_the_credits_of_the_java_it_follows(self):
        j = FakeJava({'pcgen.gui3.dialog.ExportDialogController': java_file(' * Copyright 2021 (C) Eitan Adler <lists@eitanadler.com>\n'),
                      'pcgen.io.ExportUtilities': java_file(' * Copyright 2013 (C) James Dempsey <jdempsey@users.sourceforge.net>\n')})
        header, _ = lh.header_for('own', [], j, True,
                                  ['pcgen.gui3.dialog.ExportDialogController', 'pcgen.io.ExportUtilities'])
        self.assertEqual(header[:3], ['// Copyright 2013 (C) James Dempsey <jdempsey@users.sourceforge.net>',
                                      '// Copyright 2021 (C) Eitan Adler <lists@eitanadler.com>', '// ' + lh.OUR_LINE])
        self.assertEqual(header[-1], '// ' + lh.BASED_ON)
        self.assertFalse(any(h.startswith('// Translation of') for h in header))


class Credits(unittest.TestCase):
    def test_r4_g1_based_on_tsv_gives_the_credits(self):
        b = lh.load_based_on()
        self.assertEqual(b['lib/src/gui2/prefs/location_panel.dart'][2],
                         ['pcgen.gui3.preferences.LocationPreferencesPanelController'])
        self.assertEqual(b['lib/src/gui2/dialog/export_dialog.dart'][2],
                         ['pcgen.gui3.dialog.ExportDialogController', 'pcgen.io.ExportUtilities'])

    def test_r4_g1_check_finds_a_credit_missing_from_the_file(self):
        j = FakeJava({'pcgen.io.ExportUtilities': java_file(
            ' * Copyright 2013 (C) James Dempsey\n * <jdempsey@users.sourceforge.net>\n')})
        ok = '// Copyright 2013 (C) James Dempsey\n// <jdempsey@users.sourceforge.net>\n// ' + lh.OUR_LINE + '\n\nimport x;\n'
        self.assertEqual(lh.credits_missing(ok, ['pcgen.io.ExportUtilities'], j), [])
        dropped = '// ' + lh.OUR_LINE + '\n\nimport x;\n'
        self.assertEqual(lh.credits_missing(dropped, ['pcgen.io.ExportUtilities'], j),
                         ['Copyright 2013 (C) James Dempsey', '<jdempsey@users.sourceforge.net>'])


if __name__ == '__main__':
    unittest.main()
