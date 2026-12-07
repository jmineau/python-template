"""A package that re-exports its classes from a submodule, for the API pages."""

from .animals import Animal, Color, Dog

__all__ = ["Animal", "Color", "Dog"]
