"""What agents may do alone. Every case here is a promise to the owner."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import rules  # noqa: E402

rules.SCRATCH = '/tmp/scratch-of-the-tests'     # pytest works in the real one


@pytest.fixture
def root(tmp_path):
    root = tmp_path / 'game'
    (root / 'data').mkdir(parents=True)
    (root / 'way_out').symlink_to(tmp_path)
    return root


FREE = [
    'ls -la data', 'git status && git log --oneline -5', 'git -C . diff HEAD~1',
    'git --no-pager log', 'sed -i s/a/b/ x', 'awk 1 x', 'bash x.sh',
    'tools/run_tests.sh --suite=net 2>&1 | tail -5', 'python3 x.py',
    'uv run --with pillow python sheet.py', 'uv run -q x.py', 'echo $(ls)',
    'for f in a b; do cp $f build/; done', 'find . -name "*.gd" -exec cat {} +',
    'set -e\nD=build/x; mkdir -p $D\ncat > a.gd <<\'E\'\nvar a := 1\nE\nls',
    "cat > kb/a.md <<'E'\nrm it, then\ngit push\nE",
    "python3 - <<'E'\np = open('a').read()\ngit = 1\nrm = 2\nE",
    'grep -rn "git push" kb', 'cat form.gd', 'ls firm; echo rm', 'git grep x',
    'rm build/x.png', 'rm -rf build/drafts/a build/probe',
    'D=build/x; rm -r $D/old', f'rm {rules.SCRATCH}/a.png', 'rm $TMPDIR/a',
    'rm -f ${TMPDIR}/a 2>/dev/null', 'timeout 60 tools/run_tests.sh',
]
ASKS = [
    # deleting, also behind something else
    'rm a.gd', 'rm -rf .', 'ls; rm a', 'ls && rm a', 'ls | xargs rm',
    'ls | xargs -0 rm -f', 'ls\nrm a', 'ls & rm a', '(rm a)', 'echo $(rm a)',
    'echo `rm a`', 'timeout 5 rm a', 'env rm a', 'A=1 rm a', '/bin/rm a',
    '\\rm a', 'time rm a', 'if true; then rm a; fi', 'S=rm; $S a',
    'for f in *; do rm $f; done', "bash -c 'rm a'", 'bash <<E\nrm a\nE',
    'rm build/../a', 'rm -r build', 'rm build/a b', 'rm $X/a', 'rm way_out/x',
    'D=data; rm $D/a', 'rm \\\n a', 'rmdir data', 'unlink a', 'find . -delete',
    'find . -exec rm {} +', "python3 -c 'import os; os.remove(1)'",
    "python3 - <<'E'\nimport shutil\nshutil.rmtree('data')\nE",
    'python3 - <<E\nPath("a").unlink()\nE', '"rm" a',
    # git, the internet, programs, the system
    'git push', 'git commit -m x', 'git add -A', 'git checkout .',
    'git reset --hard', 'git clean -fd', 'git branch -D x', 'git stash',
    'git -C /x push', 'git -c a=b commit', 'time git push', 'gh pr merge 1',
    'pip install x', 'uv pip install x', 'uv tool install x', 'uv add x',
    'npm i x', 'sudo ls', 'pacman -S x', 'pkill godot', 'kill 1',
    'systemctl --user stop x', 'systemd-run --user x',
]


@pytest.mark.parametrize('command', FREE)
def test_free_commands(root, command):
    assert rules.decide('Bash', {'command': command}, root) == ('allow', '')


@pytest.mark.parametrize('command', ASKS)
def test_commands_that_ask(root, command):
    verdict, why = rules.decide('Bash', {'command': command}, root)
    assert verdict == 'ask' and why


def test_leaving_the_sandbox_asks(root):
    verdict, why = rules.decide('Bash', {
        'command': 'ls', 'dangerouslyDisableSandbox': True}, root)
    assert verdict == 'ask' and why


@pytest.mark.parametrize('path, verdict', [
    (f'{rules.SCRATCH}/a.png', 'allow'), (f'{rules.SCRATCH}/../x', 'ask'),
    ('data/a.tres', 'allow'), ('new/deep/file.gd', 'allow'),
    ('../x', 'ask'), ('/etc/x', 'ask'), ('way_out/x', 'ask'),
    ('.git/config', 'ask'), ('.claude/settings.json', 'ask'),
    ('.claude/agents/design.md', 'ask'), ('data/../.git/config', 'ask'),
    ('.claude/skills/studio/scripts/rules.py', 'ask'),
    ('.claude/skills/balance/SKILL.md', 'allow'), ('CLAUDE.md', 'ask'),
    ('.gitignore', 'allow'), ('.env', 'ask'), ('', 'ask')])
def test_edits(root, path, verdict):
    for tool in ('Edit', 'Write'):
        assert rules.decide(tool, {'file_path': path}, root)[0] == verdict
    if not path:
        return
    full = str(root / path)
    assert rules.decide('Write', {'file_path': full}, root)[0] == verdict


def test_a_file_another_agent_is_changing_asks(root):
    taken = {'data/a.tres': 'Gameplay'}
    verdict, why = rules.decide('Edit', {'file_path': 'data/a.tres'}, root,
                                taken)
    assert verdict == 'ask' and 'Gameplay' in why


@pytest.mark.parametrize('tool', ['WebFetch', 'Agent', 'Task', 'KillShell',
                                  'mcp__other__send', 'SomethingNew'])
def test_unknown_tools_ask(root, tool):
    assert rules.decide(tool, {}, root)[0] == 'ask'


def test_reading_outside_asks(root):
    assert rules.decide('Read', {'file_path': '/etc/x'}, root)[0] == 'ask'
    assert rules.decide('Grep', {'path': '/etc'}, root)[0] == 'ask'
    assert rules.decide('Grep', {'pattern': 'x'}, root)[0] == 'allow'
    assert rules.decide('Read', {'file_path': 'a.gd'}, root)[0] == 'allow'
