"""Named numbers in the part lists that the workbench can turn into sliders.

    cranium(s, 42, 0, knob('brute/skull length', 30, 15, 45), 8.4, 13)

Outside the workbench knob() just returns its default, so it never changes what
export writes. Name and default must be literals, and the name used only once:
the workbench saves a slider by rewriting that default in the source.
"""

overrides = {}      # name -> value being tried in the workbench
seen = {}           # name -> (default, lo, hi), filled as the drawing runs


def knob(name, default, lo, hi):
    """The number called `name` ('unit/what it is'), between lo and hi."""
    seen[name] = (default, lo, hi)
    return overrides.get(name, default)
