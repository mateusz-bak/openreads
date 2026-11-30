# Checks the translation files against en-US.json, so a broken translation can't reach a release:
# same structure, same placeholders, valid plural forms.
import json
import re
import sys
from pathlib import Path

directory = Path('assets/translations')
template = 'en-US.json'
plural_forms = {'zero', 'one', 'two', 'few', 'many', 'other'}
placeholder = re.compile(r'\{[^{}]*\}')

failed = False


def report(level, file, key, message):
    global failed
    if level == 'error':
        failed = True
    # the log shows only the text after ::, so it names the file too
    print(f'::{level} file={file}::{Path(file).name}: {key}: {message}')


def placeholders(text):
    return sorted(placeholder.findall(text))


def check(file, source, translation, path=''):
    for key, value in translation.items():
        key_path = f'{path}{key}'

        if key not in source:
            # plural forms other languages need, but English doesn't
            if path and key in plural_forms:
                expected = source.get('other')
            else:
                report('warning', file, key_path, 'not in en-US.json')
                continue
        else:
            expected = source[key]

        if isinstance(expected, dict):
            if not isinstance(value, dict):
                report('error', file, key_path, 'must be a group of strings like in en-US.json')
                continue
            check(file, expected, value, f'{key_path}.')
            forms = plural_forms & value.keys()
            if forms and 'other' not in value:
                report('error', file, key_path, 'plural forms need "other"')
            continue

        if not isinstance(value, str):
            report('error', file, key_path, 'must be text')
            continue
        if not value.strip():
            report('error', file, key_path, 'empty translation')
            continue
        if value.count('{') != value.count('}'):
            report('error', file, key_path, 'unbalanced { }')
        elif placeholders(value) != placeholders(expected):
            report('error', file, key_path, f'placeholders {placeholders(value)} must be {placeholders(expected)}')


source = json.loads((directory / template).read_text(encoding='utf-8'))
for path in sorted(directory.glob('*.json')):
    if path.name == template:
        continue
    try:
        translation = json.loads(path.read_text(encoding='utf-8'))
    except ValueError as error:
        report('error', path, 'file', f'invalid JSON: {error}')
        continue
    check(path, source, translation)

sys.exit(1 if failed else 0)
