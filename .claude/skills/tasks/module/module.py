"""The Tasks page: TODO.md as a list to tick, order, write and hand over."""
import tasks


def board(q):
    return {'sections': tasks.sections(), 'tasks': tasks.read(),
            'handed': tasks.handed()}


def tick(q):
    tasks.tick(q['id'], q['done'], q['raw'])
    return board(q)


def edit(q):
    tasks.edit(q['id'], q['text'], q['raw'])
    return board(q)


def add(q):
    number = tasks.add(q['section'], q['text'])
    return dict(board(q), id=number)


def move(q):
    tasks.move(q['id'], q['before'], q['raw'])
    return board(q)


def hand(q):
    tasks.hand(q['id'], q['agent'])
    return board(q)


GET = {'board': board}
POST = {'tick': tick, 'edit': edit, 'add': add, 'move': move, 'hand': hand}
