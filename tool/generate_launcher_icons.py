#!/usr/bin/env python3
"""Builds Prism's launcher icons from the rendered designs.

1. Render the designs at 432 px:
     flutter test --no-pub tool/app_icon_art_preview_test.dart
2. Run this script from the repository root:
     python3 tool/generate_launcher_icons.py

It writes one full-bleed WebP and one adaptive-icon XML per design, the
matching <activity-alias> entries in AndroidManifest.xml and the id list in
AppIcon.kt. Every design becomes a real launcher icon (no shortcuts).
"""
import os
import re
import sys

from PIL import Image

SRC = 'build/icon_art'
RES = 'android/app/src/main/res'
MANIFEST = 'android/app/src/main/AndroidManifest.xml'
KOTLIN = 'android/app/src/main/kotlin/com/prismplural/prism/AppIcon.kt'
MARK = '        <!-- Icon gallery designs (generated). -->\n'


def res_name(i):
    return re.sub(r'([a-z])([A-Z0-9])', r'\1_\2', i).lower()


def alias(i):
    return '.Launcher' + i[0].upper() + i[1:]


def main():
    ids = [l.split('|')[0] for l in open(os.path.join(SRC, '_ids.txt')).read().split('\n') if l]
    if not ids:
        sys.exit('No designs rendered.')
    draw = os.path.join(RES, 'drawable-nodpi')
    anydpi = os.path.join(RES, 'mipmap-anydpi-v26')
    for f in os.listdir(draw):
        if f.startswith('ic_launcher_art_'):
            os.remove(os.path.join(draw, f))
    for f in os.listdir(anydpi):
        if f.startswith('ic_launcher_') and 'Generated: Prism app icon design' in open(os.path.join(anydpi, f)).read():
            os.remove(os.path.join(anydpi, f))
    for i in ids:
        r = res_name(i)
        im = Image.open(os.path.join(SRC, i + '.png')).convert('RGB')
        if im.size != (432, 432):
            sys.exit(f'{i}: render at 432 px (got {im.size}).')
        im.save(os.path.join(draw, f'ic_launcher_art_{r}.webp'), 'WEBP', quality=80, method=6)
        with open(os.path.join(anydpi, f'ic_launcher_{r}.xml'), 'w') as f:
            f.write(
                f'<?xml version="1.0" encoding="utf-8"?>\n'
                f'<!-- Generated: Prism app icon design "{i}" (tool/generate_launcher_icons.py). -->\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                f'    <background android:drawable="@drawable/ic_launcher_art_{r}"/>\n'
                '    <foreground android:drawable="@android:color/transparent"/>\n'
                '    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>\n'
                '</adaptive-icon>\n'
            )

    m = open(MANIFEST).read()
    start = m.index(MARK)
    end = m.rindex('</activity-alias>\n') + len('</activity-alias>\n')
    block = MARK
    for i in ids:
        r = res_name(i)
        block += (
            '        <activity-alias\n'
            f'            android:name="{alias(i)}"\n'
            '            android:exported="true"\n'
            '            android:enabled="false"\n'
            f'            android:icon="@mipmap/ic_launcher_{r}"\n'
            f'            android:roundIcon="@mipmap/ic_launcher_{r}"\n'
            '            android:targetActivity=".MainActivity">\n'
            '            <intent-filter>\n'
            '                <action android:name="android.intent.action.MAIN"/>\n'
            '                <category android:name="android.intent.category.LAUNCHER"/>\n'
            '            </intent-filter>\n'
            '        </activity-alias>\n'
        )
    open(MANIFEST, 'w').write(m[:start] + block + m[end:])

    k = open(KOTLIN).read()
    a = k.index('    val artIds = listOf(')
    b = k.index('    )\n', a) + len('    )\n')
    lines = ''
    row = []
    for i in ids:
        row.append(f'"{i}"')
        if len(row) == 8:
            lines += '        ' + ', '.join(row) + ',\n'
            row = []
    if row:
        lines += '        ' + ', '.join(row) + ',\n'
    open(KOTLIN, 'w').write(k[:a] + '    val artIds = listOf(\n' + lines + '    )\n' + k[b:])
    print(f'{len(ids)} launcher icons written.')


if __name__ == '__main__':
    main()
