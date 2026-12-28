"""What agents may do alone. Every case here is a promise to the owner."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / 'scripts'))
import rules  # noqa: E402


@pytest.fixture
def root(tmp_path):
    root = tmp_path / 'game'
    (root / 'data').mkdir(parents=True)
    (root / 'way_out').symlink_to(tmp_path)
    return root


FREE = [
    'ls -la data', 'git status && git log --oneline -5', 'cat a.gd | head -20',
    "sed -n '10,20p' units/unit.gd", 'grep -rn "speed" data 2>/dev/null',
    'tools/run_tests.sh --suite=net', 'git diff HEAD~1 -- data',
    'python3 .claude/skills/balance/scripts/balance.py duel brute scout --set '
    'brute.max_health=300',
    'uv run -q --offline .claude/skills/graphics/scripts/workbench.py brute',
    'uv run --with pytest,numpy pytest .claude/skills/balance/tests -q',
    'timeout 60 tools/run_tests.sh', 'find . -name "*.gd"',
    'time ls | head', 'ls > notes.txt 2>&1', 'cd . ; ls', 'cat a \\\n b', 'tr a-z A-Z',
    'which godot; nproc; free -g', 'git check-ignore scratch', 'set -e; ls',
    'cat data/{a,b}.tres', "grep -n 'a{2}$' data/a.gd", "grep '`x`' a.gd",
    'S=.claude/skills/balance; cat $S/SKILL.md',
    'W="uv run .claude/skills/graphics/scripts/workbench.py"\n$W brute',
    'D=build/drafts/a; mkdir -p $D/ui; cp data/a.gd ${D}/ui/a.gd',
    'mkdir build', 'cp data/a.gd data/b.gd build/',
]
ASKS = [
    'rm a.gd', 'rm -rf .', 'ls; rm a', 'ls && rm a', 'ls | xargs rm',
    'ls\nrm a', 'ls & rm a', '(rm a)', 'echo $(rm a)', 'echo `rm a`',
    'cat <(rm a)', 'git push', 'git commit -m x', 'git checkout .',
    'git reset --hard', 'git clean -fd', 'git branch -D x', 'git -C / status',
    'git log --output=x', 'git diff --ext-diff', 'pip install x',
    'uv pip install x', 'sudo ls', 'curl http://x', 'find . -delete',
    'find . -exec rm {} +', 'sort -o a b', 'sort -oa b', 'sort --output=a b',
    'sed -i s/a/b/ x', "sed -n 'w out' x", "sed -n 1p -i x", 'awk 1 x',
    'rg --pre=x y', 'cat /etc/passwd', 'cat ~/.ssh/id_rsa', 'cat ../x',
    'cat .env', 'ls > /tmp/x', 'ls > .git/config', 'ls >> .claude/settings.json',
    'cat < /etc/passwd', 'python3 -c 1', 'python3 x.py', 'bash x.sh',
    'uv run x.py', 'uv run python -c 1', 'uv run --with x bash',
    'uv run --with pytest pytest /tmp/t', 'FOO=1 ls', 'cd /; ls', 'cd data; ls',
    'cat way_out/x', 'cat $HOME/x', 'cat "unclosed', 'eval ls', 'timeout 5 rm a',
    'cat a >| b/../../x', 'tools/run_tests.sh; tools/export.sh',
    '.claude/skills/x/scripts/../../../../tools/export.sh', 'ls 2> /etc/x',
    'cat {/etc/passwd,x}', 'cat ${HOME}/x',
    'uv run --with pytest,evil pytest .claude/skills/x/tests',
    'grep x --file=/etc/passwd', 'ls &> /tmp/x', 'env rm a', 'tee x',
    'cat {..,x}/y', 'cat .en{v,w}', '{rm,ls} a', 'cat /{etc,x}/passwd',
    'cat a{b,$(rm a)}', '''echo "it's $(rm a) it's"''', '''echo "'`rm a`'"''',
    "echo \\'$(rm a)\\'", 'S=/etc; cat $S/passwd', 'S=rm; $S a',
    'S=data; S=/etc; cat $S/passwd', 'ls; S=/etc; cat $S/x', 'S=$(rm a); ls',
    'S="a;rm b"; ls', 'PATH=build; ls', 'LD=x ls', 'S=~; cat $S/x',
    'mkdir /tmp/x', 'mkdir .git/x', 'cp a /tmp/a', 'cp /etc/passwd a',
    'cp data/CLAUDE.md .', 'cp a .claude/settings.json', 'cp -r a b',
    'cp .env a', 'cp data/* .', 'cp a', 'cp a way_out/b', 'set -o history',
    'time git push', 'time -o x ls', 'time',
]


@pytest.mark.parametrize('command', FREE)
def test_free_commands(root, command):
    assert rules.decide('Bash', {'command': command}, root) == ('allow', '')


@pytest.mark.parametrize('command', ASKS)
def test_commands_that_ask(root, command):
    verdict, why = rules.decide('Bash', {'command': command}, root)
    assert verdict == 'ask' and why


@pytest.mark.parametrize('path, verdict', [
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
