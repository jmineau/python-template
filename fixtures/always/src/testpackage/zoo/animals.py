"""Classes with inherited members, a private mixin and an enum, for the API pages."""

import enum


class _Walks:
    """A private mixin: its members count as the class's own."""

    def walk(self) -> str:
        """Take a step."""
        return "step"


class Color(enum.Enum):
    """The colors a coat can have."""

    BROWN = "brown"
    BLACK = "black"


class Animal:
    """
    An animal.

    Methods
    -------
    speak
        Listed in the class docstring only, so nothing shows twice.

    Attributes
    ----------
    legs : int
        The legs entry in the class docstring, dropped for the property's own page.
    tail : str
        Its tail, described only in the class docstring.
    """

    @property
    def legs(self) -> int:
        """How many legs it stands on."""
        return 4

    # docstr-coverage:excused `described in the class docstring`
    @property
    def tail(self) -> str:  # noqa: D102
        return "long"

    def speak(self) -> str:
        """Make its sound."""
        return "..."


class Dog(Animal, _Walks):
    """A dog."""

    def fetch(self) -> str:
        """Bring the stick back."""
        return "stick"
