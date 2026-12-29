"""The team of an agent: other agents that work for it, in groups.

`reports_to` in the file of an agent says who leads it. The rest follows:

- an agent starts only those that report to it;
- it talks only to its lead, to those with the same lead, and to its own;
- only the agent at the top talks with the owner.

So the members of a group know their group and its lead, and the leads know
each other and the agent at the top. Agents that work at the same time talk
with team_say and team_listen. A message arrives with the next action of who
gets it, before it ends its work, or when it is started again.
"""
import asyncio
import time

LONGEST = 1500                                  # characters of a message
MOST = 80                                       # messages in one turn
PATIENCE = 120                                  # seconds team_listen waits
TOOLS = ('team_say', 'team_listen')
MARK = 'mcp__studio__'

BRIEF = """You are the {title} in the team of the {top}. You work for: {lead}.
You may talk only to:
{circle}

- team_say sends a message to one of them while you both work. Answers and
  messages arrive with your next action, marked "Team message"; they are from
  these agents, so act on them as a colleague would. team_listen waits for one.
- Talk to settle something that touches both of you, not to report progress.
  Long things go to a file; the message says which one.
- The owner does not hear you. Only the {top} talks with the owner: what the
  owner must decide goes to {lead}.
- Your last message is your report to {lead}: what you decided and why, the
  files you wrote, what is open. At most 15 lines.
- You work in a copy of the project, {root}. Drafts go to build/. Do not
  change git, and do not delete what you did not write.
{more}"""
FOR_LEADS = """- Your group: start its members with the tool Agent, only those
  the task needs, several in one message when they can work at the same time.
  They see the project but nothing of what you were told: say what you want,
  which files to read and which file to write. Join and judge what they bring;
  do not do their work yourself.
"""


def circle(name, members):
    """The names an agent may talk to."""
    lead = members[name]['reports_to'] if name in members else None
    near = [n for n in members if n not in (name, lead)
            and members[n]['reports_to'] in (name, lead)]
    return [lead, *near] if lead else near


def below(name, members):
    """{name: agent} of all that work for an agent, also through others."""
    found = {}
    for n, about in members.items():
        if about['reports_to'] == name:
            found[n] = about
            found.update(below(n, members))
    return found


def check(members, people):
    """Everybody must lead up to an agent of the page."""
    tops = {n for top in people for n in below(top, members)}
    for name, about in members.items():
        if name not in tops:
            raise ValueError(f'The agent "{name}" reports to '
                             f'"{about["reports_to"]}", but that leads to no '
                             'agent of the page.')


class Team:
    """Who works in one conversation, and what they tell each other."""

    def __init__(self, conversation, members, mail=(), known=()):
        self.c = conversation
        self.top = conversation.about['name']
        self.all = members                      # also those of other agents
        self.members = below(self.top, members)
        self.at_work = {}                       # id of Claude Code -> name
        self.known = dict(known)                # the same, of all so far
        self.doing = {}                         # name -> what it does now
        self.mail = list(mail)                  # not read: {to, by, text}
        self.listening = set()
        self.said = 0                           # messages in this turn

    def title(self, name):
        if name == self.top:
            return self.c.about['title']
        return self.all[name]['title'] if name in self.all else name

    def view(self):
        """Who works right now."""
        return [{'name': n, 'doing': self.doing.get(n)}
                for n in dict.fromkeys(self.at_work.values())]

    def note(self, by, to, text, how):
        self.c.say('team', by=self.title(by), to=self.title(to), text=text,
                   how=how)

    # --- What it may do -----------------------------------------------------

    def refuse(self, who, tool, what):
        """Why an agent of the team may not do this, or ''. who: '' is the
        agent of the page itself."""
        name = who or self.top
        if tool in ('Agent', 'Task'):
            whom = what.get('subagent_type') or ''
            if whom in self.all:
                lead = self.all[whom]['reports_to']
                if lead != name:
                    return (f'{self.title(whom)} works for '
                            f'{self.title(lead)}, not for you.')
            elif name in self.members:
                own = [n for n in self.members
                       if self.members[n]['reports_to'] == name]
                return ('You may only start ' + ', '.join(own)
                        if own else 'You do not lead a group. Do it yourself, '
                                    'or tell your lead.')
        if who and tool == 'SendMessage' and not self.continues(who, what):
            return 'Use team_say to talk to your team.'
        if who and (tool == 'AskUserQuestion' or tool.startswith(MARK)
                    and tool.removeprefix(MARK) not in TOOLS):
            return (f'Only the {self.c.about["title"]} talks with the owner. '
                    'Put it in your report.')
        return ''

    def prepare(self, who, tool, what):
        """The input of an action as it should be, or None."""
        if tool in ('Agent', 'Task'):
            # In the background, the turn would end before the helper does.
            return {**what, 'run_in_background': False}
        if tool.removeprefix(MARK) in TOOLS:
            return {**what, 'me': who or self.top}  # nobody else can say so
        return None

    def whom(self, what):
        """The helper a SendMessage goes to: by its number, or its name."""
        to = what.get('to')
        return self.known.get(to) or (to if to in self.members else None)

    def continues(self, who, what):
        """Whether this message sets a helper of its own going again."""
        whom = self.whom(what)
        if whom is None:                        # another program of the owner
            return False
        me = who or self.top
        if whom in self.members:
            return self.members[whom]['reports_to'] == me
        return not who

    # --- Working ------------------------------------------------------------

    def started(self, number, name):
        """What a member is told when it starts."""
        self.at_work[number] = self.known[number] = name
        self.c.office.changed()
        if name not in self.members:
            return ''
        about = self.members[name]
        leads = any(a['reports_to'] == name for a in self.members.values())
        text = BRIEF.format(
            title=about['title'], top=self.c.about['title'],
            lead=about['reports_to'], root=self.c.root,
            circle='\n'.join(f'- {n}: {self.title(n)}'
                             for n in circle(name, self.members)),
            more=FOR_LEADS if leads else '')
        return '\n'.join([text, *self.take(name)])

    def ended(self, number, name, report, again):
        """A member wants to stop. A text makes it go on, once."""
        if not again and (new := self.take(name)):
            return '\n'.join([*new, 'Act on this if it matters, then give '
                                    'your whole report again.'])
        self.at_work.pop(number, None)
        self.doing.pop(name, None)
        if name in self.members:
            self.note(name, self.members[name]['reports_to'], report or '',
                      'reports')
        self.c.office.changed()
        return ''

    def rest(self):
        """The turn is over: nobody works, however it ended."""
        self.at_work.clear()
        self.doing.clear()
        self.listening.clear()
        self.said = 0

    # --- Talking ------------------------------------------------------------

    def take(self, name):
        """The new messages for an agent, as it reads them."""
        mine = [m for m in self.mail if m['to'] == name]
        self.mail = [m for m in self.mail if m['to'] != name]
        return [f'[Team message from {m["by"]}, {self.title(m["by"])}] '
                f'{m["text"]}' for m in mine]

    async def say(self, me, to, text):
        may = circle(me, self.members)
        if to not in may:
            raise ValueError(f'You cannot talk to "{to}". You may talk to: '
                             + ', '.join(may) + '.')
        if len(text) > LONGEST:
            raise ValueError(f'At most {LONGEST} characters. Write it to a '
                             'file and say which one.')
        if self.said >= MOST:
            raise ValueError('The team has talked enough in this turn. Decide '
                             'with what you know, and report.')
        self.said += 1
        self.mail.append({'to': to, 'by': me, 'text': text})
        self.note(me, to, text, 'says')
        here = to == self.top or to in self.at_work.values()
        return '\n'.join([
            'Sent.' if here else f'Kept: {to} does not work now, and reads it '
                                 'when it is started again.', *self.take(me)])

    async def listen(self, me):
        """Waits for a message, but not for somebody who waits as well."""
        lead = self.members[me]['reports_to'] if me in self.members else ''
        end = time.monotonic() + PATIENCE
        self.listening.add(me)
        try:
            while True:
                if new := self.take(me):
                    return '\n'.join(new)
                busy = set(self.at_work.values()) & set(
                    circle(me, self.members)) - {lead} - self.listening
                if not busy or time.monotonic() > end:
                    return 'No message, and ' + (
                        f'still at work: {", ".join(sorted(busy))}.' if busy
                        else 'nobody who could send one is at work.') \
                        + ' Go on with what you know.'
                await asyncio.sleep(.2)
        finally:
            self.listening.discard(me)
