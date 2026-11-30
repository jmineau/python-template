"""Command line entry point of the test package."""

import argparse


def main() -> None:
    """Parse the command line, which has no options but ``--help``."""
    argparse.ArgumentParser(prog="testpackage", description="A test command.").parse_args()


if __name__ == "__main__":
    main()
