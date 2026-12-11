import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/features/notes/studio/note_blocks.dart';

void main() {
  group('blocks round trip', () {
    test('legacy note bodies survive unchanged in meaning', () {
      const md = '## Morning\n\nHow did we **sleep**?\nSecond line\n\n- [ ] Water\n- [x] Meds\n  - [ ] nested\n\n1. one\n2. two\n\n> a quote\n\n---\n\n```dart\nvoid main() {}\n```\n\n| A | B |\n|---|---|\n| 1 | 2 |';
      final blocks = parseBlocks(md);
      expect(blocks.map((b) => b.type).toList(), [
        BlockType.heading, BlockType.paragraph, BlockType.todo, BlockType.todo, BlockType.todo,
        BlockType.numbered, BlockType.numbered, BlockType.quote, BlockType.divider, BlockType.code, BlockType.table,
      ]);
      expect(blocks[1].text, 'How did we **sleep**?\nSecond line');
      expect(blocks[3].checked, isTrue);
      expect(blocks[4].indent, 1);
      expect(blocks[9].lang, 'dart');
      expect(blocks[10].rows, [['A', 'B'], ['1', '2']]);
      final again = blocksToMarkdown(blocks);
      expect(blocksToMarkdown(parseBlocks(again)), again);
      expect(again, contains('- [x] Meds\n  - [ ] nested'));
      expect(again, contains('1. one\n2. two'));
    });

    test('callouts, toggles, maths, media, sketches and attributes', () {
      final blocks = [
        NoteBlock(type: BlockType.callout, kind: 'warning', title: 'Careful', text: 'Hot pan'),
        NoteBlock(type: BlockType.toggle, title: 'More', text: 'Hidden *text*', attrs: {'open': '1'}),
        NoteBlock(type: BlockType.math, text: r'x^{2} + \alpha'),
        NoteBlock(type: BlockType.image, src: 'att:123', text: 'A cat', attrs: {'width': '0.5'}),
        NoteBlock(type: BlockType.file, src: 'att:9', text: 'plan.pdf'),
        NoteBlock(type: BlockType.sketch, text: SketchData(strokes: [SketchStroke(tool: 'pen', color: 0xFF112233, width: 3, points: [(1, 2), (3, 4)])]).encode()),
        NoteBlock(type: BlockType.paragraph, text: 'Centred', attrs: {'align': 'center', 'who': 'm1'}),
        NoteBlock(type: BlockType.todo, text: 'Call', attrs: {'due': '2026-01-02', 'desc': 'ask about "times"'}),
      ];
      final md = blocksToMarkdown(blocks);
      final back = parseBlocks(md);
      expect(back.map((b) => b.type).toList(), blocks.map((b) => b.type).toList());
      expect(back[0].kind, 'warning');
      expect(back[0].title, 'Careful');
      expect(back[0].text, 'Hot pan');
      expect(back[1].title, 'More');
      expect(back[1].attrs['open'], '1');
      expect(back[2].text, r'x^{2} + \alpha');
      expect(back[3].src, 'att:123');
      expect(back[3].width, 0.5);
      expect(back[4].text, 'plan.pdf');
      expect(SketchData.decode(back[5].text).strokes.single.points, [(1.0, 2.0), (3.0, 4.0)]);
      expect(back[6].align, 'center');
      expect(back[6].author, 'm1');
      expect(back[7].description, 'ask about "times"');
      expect(back[7].due, DateTime(2026, 1, 2));
    });

    test('unknown text is kept as paragraphs', () {
      final b = parseBlocks('<div>raw html</div>\nmore');
      expect(b.single.type, BlockType.paragraph);
      expect(b.single.text, '<div>raw html</div>\nmore');
    });
  });

  group('inline', () {
    test('runs rebuild the source exactly', () {
      const s = 'a **b _c_** <u>u</u> ~~s~~ ==h== `k` x^2^ H~2~O [l](https://x.y) [[Note]] <span style="color:#ff0000">red</span>';
      final runs = parseInline(s);
      expect(runs.map((r) => r.text).join(), s);
      expect(runs.firstWhere((r) => r.text == 'c').styles, containsAll(['bold', 'italic']));
      expect(runs.firstWhere((r) => r.text == 'u').styles, contains('underline'));
      expect(runs.firstWhere((r) => r.text == '2' && r.styles.contains('sup')).styles, contains('sup'));
      expect(runs.firstWhere((r) => r.text == 'Note').wiki, 'Note');
      expect(runs.firstWhere((r) => r.text == 'red').color, '#ff0000');
      expect(inlinePlain('**bold** and [link](u)'), 'bold and link');
    });

    test('toggleWrap adds and removes markers', () {
      final a = toggleWrap('hello world', 0, 5, '**', '**');
      expect(a.text, '**hello** world');
      final b = toggleWrap(a.text, a.start, a.end, '**', '**');
      expect(b.text, 'hello world');
    });
  });

  test('maths and code helpers', () {
    expect(texToUnicode(r'\alpha^{2} + x_{1} \leq \frac{a}{b}'), 'α² + x₁ ≤ (a)⁄(b)');
    final toks = highlightCode('final x = "hi"; // note', 'dart');
    expect(toks.where((t) => t.$2 == CodeTok.keyword).map((t) => t.$1), ['final']);
    expect(toks.where((t) => t.$2 == CodeTok.string).map((t) => t.$1), ['"hi"']);
    expect(toks.where((t) => t.$2 == CodeTok.comment).map((t) => t.$1), ['// note']);
    final py = highlightCode('x = 1 # c', 'python');
    expect(py.last, ('# c', CodeTok.comment));
  });
}
