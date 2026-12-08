import pytest


@pytest.mark.network
def test_needs_network():
    raise AssertionError("a plain pytest run must skip network tests")


@pytest.mark.slow
def test_is_slow():
    raise AssertionError("a plain pytest run must skip slow tests")
