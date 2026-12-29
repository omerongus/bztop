"""What the owner chose for this computer: .studio/settings.json."""
import places

# automatic: agents go on alone, and Claude Code judges what the rules do not
# allow. Without it, that waits for the owner.
DEFAULTS = {'automatic': True}


def load():
    return {**DEFAULTS, **places.read(places.LOCAL / 'settings.json', {})}


def change(name, value):
    if name not in DEFAULTS or type(value) is not type(DEFAULTS[name]):
        raise ValueError(f'There is no setting "{name}" like that.')
    settings = {**load(), name: value}
    places.write(places.LOCAL / 'settings.json', settings)
    return settings
