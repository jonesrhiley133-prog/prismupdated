import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/members/field_studio/services/field_image_refs.dart';

void main() {
  group('parseImageRefs', () {
    test('finds tag refs with alt and size fragments, skips external', () {
      const md =
          'Intro ![a cat](cat-1) text ![](dog#50%) '
          '![x](https://example.com/a.png) ![](prism-media://abc)';
      final refs = parseImageRefs(md);
      expect(refs.map((r) => r.tag), ['cat-1', 'dog', 'prism-media://abc']);
      expect(refs[0].alt, 'a cat');
      expect(refs[1].fragment, '50%');
      expect(refs[0].fragment, isNull);
    });

    test('empty / imageless markdown', () {
      expect(parseImageRefs(''), isEmpty);
      expect(parseImageRefs('just [a link](https://x.y)'), isEmpty);
    });
  });

  group('append', () {
    test('appends each image as its own paragraph, preserving text', () {
      final out = appendImageTokens('Hello', ['![](a)', '![](b)']);
      expect(out, 'Hello\n\n![](a)\n\n![](b)');
    });

    test('empty value becomes just the images', () {
      expect(appendImageTokens('', ['![](a)']), '![](a)');
      expect(appendImageTokens('  \n', ['![](a)']), '![](a)');
    });

    test('no tokens is a no-op', () {
      expect(appendImageTokens('keep  ', []), 'keep  ');
    });
  });

  group('remove / strip / replace', () {
    const md = 'Top\n\n![](a)\n\nMiddle\n\n![](b)\n\n![](c)';

    test('removeImageRefAt removes only that reference', () {
      expect(removeImageRefAt(md, 1), 'Top\n\n![](a)\n\nMiddle\n\n![](c)');
    });

    test('removeImageRefAt out of range is a no-op', () {
      expect(removeImageRefAt(md, 9), md);
    });

    test('stripImageRefs keeps all text', () {
      expect(stripImageRefs(md), 'Top\n\nMiddle');
    });

    test('replaceImageTokens swaps images but keeps text', () {
      expect(replaceImageTokens(md, ['![](z)']), 'Top\n\nMiddle\n\n![](z)');
    });

    test('removeImageTag removes every occurrence', () {
      expect(removeImageTag('![](a) ![](b) ![](a)', 'a'), '![](b)');
    });
  });

  group('reorder / alt / rename', () {
    test('reorder moves image tokens but never the text', () {
      const md = 'T1 ![](a) T2 ![](b) T3 ![](c)';
      expect(reorderImageRefs(md, 0, 2), 'T1 ![](b) T2 ![](c) T3 ![](a)');
      expect(reorderImageRefs(md, 2, 0), 'T1 ![](c) T2 ![](a) T3 ![](b)');
    });

    test('setImageAltAt keeps the size fragment', () {
      expect(
        setImageAltAt('![](a#40%)', 0, 'Sunset [edit]'),
        '![Sunset  edit](a#40%)',
      );
    });

    test('renameImageTag rewrites refs only for the matching tag', () {
      expect(
        renameImageTag('![x](old#2em) ![](other)', 'old', 'new'),
        '![x](new#2em) ![](other)',
      );
    });
  });

  test('added/removed counts are multiset differences', () {
    expect(addedImageCount('![](a)', '![](a) ![](a) ![](b)'), 2);
    expect(removedImageCount('![](a) ![](b)', '![](b)'), 1);
    expect(addedImageCount('![](a)', '![](a)'), 0);
  });
}
