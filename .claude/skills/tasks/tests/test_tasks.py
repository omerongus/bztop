"""Tests of the tasks tool.

uv run --with pytest pytest .claude/skills/tasks/tests
"""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import tasks  # noqa: E402

places = tasks.places
REAL = tasks.FILE
TEXT = '''# TODO

Some words, and **bold** ones.

## 1. First

- [ ] **1.1** Play it on two
  monitors. S. *kb/log.md*
  **Left:** a real screen.
- [x] **1.2** Music (owner). S-M. *New*
- [ ] Something without a number.

## 2. Second

## Shelved

- Old idea: branch `x`.
'''


@pytest.fixture(autouse=True)
def todo(monkeypatch, tmp_path):
    path = tmp_path / 'TODO.md'
    path.write_text(TEXT)
    monkeypatch.setattr(tasks, 'FILE', path)
    monkeypatch.setattr(places, 'TALK', tmp_path / 'talk.json')
    monkeypatch.setattr(places, 'LOCAL', tmp_path / 'local')
    monkeypatch.setattr(places, 'AGENTS', tmp_path)
    (tmp_path / 'design.md').write_text('')
    return path


def changed(path):
    """Lines that are gone and lines that are new."""
    old, new = TEXT.split('\n'), path.read_text().split('\n')
    return [x for x in old if x not in new], [x for x in new if x not in old]


def test_reads_every_part_of_a_task():
    a, b, c = tasks.read()
    assert a['text'] == ('Play it on two monitors. S. *kb/log.md* **Left:** a '
                         'real screen.')
    assert (a['id'], a['size'], a['source'], a['done'], a['owner']) == (
        '1.1', 'S', 'kb/log.md', False, False)
    assert (b['size'], b['done'], b['owner']) == ('S-M', True, True)
    assert c['id'] == 'line 11' and c['section'] == '1. First'


def test_ticking_changes_one_line_only(todo):
    tasks.tick('1.1', True)
    assert changed(todo) == (['- [ ] **1.1** Play it on two'],
                             ['- [x] **1.1** Play it on two'])
    tasks.tick('1.1', False)
    assert todo.read_text() == TEXT


def test_a_note_and_a_new_task_fit_the_file(todo):
    tasks.note('1.1', '**Done:** ' + 'word ' * 30)
    gone, new = changed(todo)
    assert gone == [] and len(new) == 3
    assert all(x.startswith('  ') and len(x) <= 79 for x in new)
    assert tasks.add('1', 'More. S. *New*') == '1.3'
    assert tasks.add('2', 'Else. S. *New*') == '2.1'
    text = todo.read_text()
    assert '- [ ] Something without a number.\n- [ ] **1.3** More' in text
    assert '## 2. Second\n\n- [ ] **2.1** Else. S. *New*\n\n## Shel' in text
    with pytest.raises(ValueError, match='1. First; 2. Second'):
        tasks.add('9', 'x')


def test_editing_keeps_the_mark_the_number_and_the_status_lines(todo):
    tasks.edit('1.1', 'Shorter. S. *New* **Left:** all of it.')
    assert ('- [ ] **1.1** Shorter. S. *New*\n  **Left:** all of it.\n'
            '- [x] **1.2**') in todo.read_text()
    tasks.edit('line 10', 'It has words.')
    assert '- [ ] It has words.\n' in todo.read_text()
    with pytest.raises(ValueError):
        tasks.edit('1.1', '  ')


@pytest.mark.parametrize('number, before, order', [
    ('1.1', None, ['1.2', 'line 8', '1.1']),
    ('1.1', 'line 11', ['1.2', '1.1', 'line 11']),
    ('1.2', '1.1', ['1.2', '1.1', 'line 11'])])
def test_moving_changes_only_the_order(todo, number, before, order):
    tasks.move(number, before)
    assert [t['id'] for t in tasks.read()] == order
    assert sorted(todo.read_text().split('\n')) == sorted(TEXT.split('\n'))


def test_what_somebody_else_changed_is_not_overwritten():
    seen = tasks.find('1.1')['raw']
    tasks.note('1.1', 'news')
    with pytest.raises(ValueError, match='changed meanwhile'):
        tasks.edit('1.1', 'Mine', seen)


def test_who_has_a_task():
    tasks.hand('1.1', 'design')
    assert tasks.handed()['1.1']['agent'] == 'design'
    with pytest.raises(ValueError, match='There are: .*design'):
        tasks.hand('1.1', 'nobody')
    tasks.tick('1.1', True)                     # done: nobody has it
    assert tasks.handed() == {}


def test_the_real_file_is_understood_and_survives(todo):
    todo.write_text(REAL.read_text())
    found = tasks.read()
    assert len(found) > 20
    assert len(found) == REAL.read_text().count('\n- [')
    for t in found:
        tasks.tick(t['id'], not t['done'])
        tasks.tick(t['id'], t['done'])
    assert todo.read_text() == REAL.read_text()
