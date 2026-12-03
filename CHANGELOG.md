# Changelog

All notable changes to the template are documented here. The format follows
[Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/), and versions
follow [Semantic Versioning](https://semver.org/): a major version for changes
that need manual follow-up in projects, a minor one for new tooling, a patch
for fixes. Pull requests leave this file alone: the entries are written at
release. (`template/CHANGELOG.md` is the one generated projects start with.)

## [Unreleased]

## [1.5.2] - 2026-12-03

### Fixed

- Editing a pull request's title or body no longer starts a run whose jobs all show as skipped beside the real ones; a base change alone starts no run, so rebase a stacked pull request once the one below it merges (ci)

### By hand after `copier update`

- Remove `edited` from the `pull_request` types, the `if: github.event.action != 'edited' || github.event.changes.base` lines and the `-edit` concurrency suffix from every workflow and job the project added by hand (a slow-tests workflow, a job added to Tests).

## [1.5.1] - 2026-12-03

### Fixed

- Tests, Code Quality and Documentation run on pull requests into any branch, so a pull request stacked on another is checked, and run again when its base changes (the pull request below it merged); a title or body edit starts a run that skips its jobs and cancels no real run (ci)
- The Code Quality workflow keeps the blank lines around the Import contracts step (ci)
- The Upgrade lock workflow's comment no longer refers to Dependabot, which projects do not use (ci)

### By hand after `copier update`

- A job the project added by hand to the Tests, Code Quality or Documentation workflow needs the same `if: github.event.action != 'edited' || github.event.changes.base` as the template's jobs; without it the job reruns on every title or body edit.
- A stacked pull request that was open before the update gets checks once its head or base contains the new workflows: after the update merges, rebase (or merge `main` into) the bottom branch of each stack.

## [1.5.0] - 2026-12-02

### Added

- A `versioning` question: `semver` (the default, as before) or `calver`, which writes the `YYYY.M.PATCH` rule into CONTRIBUTING.md and AGENTS.md, adds `just next-version`, and makes `just release` refuse any other version (copier)
- A `docs_intersphinx` question: the other projects' docs to link to, as `{name: docs URL}`, which fill `intersphinx_mapping` in `docs/conf.py` (docs)
- A `test_extras` question: the flags the tests job passes to `uv sync` to install extras (default `--all-extras`; `--extra a --extra b`; empty for none) (ci)
- An `import_contracts` question (default no): import-linter in the dev tools, `just imports` (also run by `just quality-check`), a Code Quality step and a starter `[tool.importlinter]` contract (ci)
- A `cli` question (default blank): a Tests job that builds the wheel, installs it in a clean environment and runs `import <package>`, `python -m <package> --help` and `<cli> --help` (ci)
- A `pixi` question (default no): a Tests job that runs the suite in the pixi environment with coverage, a monthly `pixi-update.yml` that opens a pull request for `pixi.lock`, and a starter `[tool.pixi]` (ci)
- The Code Quality job runs every pre-commit hook (`just pre-commit`) (ci)

### Changed

- The docs have one layout: `getting_started/`, `guides/`, `tutorials/`, `reference/` (API pages generated into `reference/api/`) and `development/`; `installation.rst`, `api.rst` and `contributing.rst` move into it and `usage.rst` becomes `getting_started/quickstart.rst` (docs)
- macOS and Windows test only the oldest supported Python and 3.14; Linux tests every version (ci)
- The Upgrade lock workflow starts every workflow that has a `workflow_dispatch` trigger and no `schedule`, not a fixed list (ci)
- `just test` runs pytest-xdist with `--dist worksteal`, so a few slow tests no longer pile up on one worker; `just cov` lists the 25 slowest tests (ci)
- Projects get no `.github/dependabot.yml`: the template bumps its action and hook pins every month, and they arrive with `copier update` (ci)
- Pins: `astral-sh/setup-uv` v10.4.0, `prefix-dev/setup-pixi` v0.11.3, zizmor hook v1.33.1, validate-pyproject v0.27 (ci)

### By hand after `copier update`

- Answer the new questions to match what the project already does: `versioning` (`calver` only for calendar versions), `docs_intersphinx` (move the project's own entries out of `docs/conf.py` into it), `test_extras` (the extras the tests job already installed; `--all-extras` when every extra installs on every system), `import_contracts` (yes if the project has a `[tool.importlinter]`; keep its contracts and drop the starter one), `cli` (the `[project.scripts]` name; drop a hand-written wheel smoke-test job, keep project-specific steps in a workflow of the project's own), `pixi` (yes if the project has a `[tool.pixi]`; keep its table, drop a hand-written pixi job and `pixi-update.yml`).
- The docs layout: `copier update` deletes the old `docs/installation.rst`, `api.rst`, `contributing.rst` and `usage.rst` where they were unchanged, and adds the new folders. Move the project's own pages into the folders, or delete the new pages it does not use and keep its own layout. `just build-docs` and `just clean` now delete `docs/reference/api/`: keep no hand-written file there.
- In the Upgrade lock workflow, drop the workflow names a project added by hand.
- With `pixi: true`, run `pixi lock` if the project has no `pixi.lock` yet.

## [1.4.2] - 2026-11-27

### Fixed

- The docs deploy retries the `gh-pages` push when a `main` and a release-tag deploy race, so a release's docs no longer fail and need a re-run (ci)

## [1.4.1] - 2026-11-26

### Changed

- `publish.yml` pins its actions to commit SHAs, with the version in a comment; other workflows keep tag pins (ci)
- The generated `.gitignore` is cut to what the packages use (226 to 58 lines); `copier update` may conflict on it, keep the project's own extra lines (ci)
- `just cov` runs the `test` recipe (ci)
- The copyright year defaults to the current year (copier)

### Fixed

- Docs deploys queue per ref, so a newer run cannot cancel a waiting release deploy (ci)
- Publish checks that `CHANGELOG.md` has the release's section before uploading to PyPI (ci)
- `copier` rejects `"` and `\` in the project name and description, which broke `pyproject.toml` and `.zenodo.json` (copier)
- `just test` checks `docs_versions.py` on a scratch site (ci)

## [1.4.0] - 2026-11-17

### Added

- A Tests job installs every dependency at its declared minimum (ci)
- The docs use `docs/_static/logo.svg` (`logo_dark.svg`), `favicon.ico` and `social-preview.png` when they exist, and write link-preview tags from the short description (docs)
- A Pyrefly badge in the README (docs)
- README setup step 8: rulesets that protect the default branch and the `v*` release tags, and a `pypi` environment limited to those tags (docs)

### Changed

- Codecov stops commenting on pull requests, and its checks are informational and never fail one (ci)
- The docs navbar shows the package name; the version stays in the site title (docs)

### Fixed

- A dataclass field whose default is a function gets a page for the field, not the function (docs)
- A constant a subclass sets again gets an API page that shows its value (docs)
- The empty code box above a figure made in a suppressed `.. ipython::` block is hidden (docs)

## [1.3.1] - 2026-10-27

### Fixed

- Leave uv.lock to the Upgrade lock workflow, not Dependabot (ci)

## [1.3.0] - 2026-10-26

### Added

- A monthly workflow runs `uv lock --upgrade` and opens a pull request (ci)
- Docstring examples run as tests (test)

### Changed

- A pull request leaves CHANGELOG.md alone; the release step writes it

## [1.2.1] - 2026-10-11

### Fixed

- Raise the pydata-sphinx-theme floor to 0.22 (docs)

## [1.2.0] - 2026-10-09

### Added

- Examples run when the docs build (docs)
- `.. ipython::` blocks run in .rst pages (docs)
- Notebooks and Markdown code cells are a copier question (docs)

### Fixed

- `docs-serve` ignores `docs/_build` and `__pycache__` (docs)

## [1.1.3] - 2026-10-08

### Fixed

- GitHub Pages serves the gh-pages branch; the workflow only pushes it (docs)
- A package's page lists the public names it re-exports (docs)

## [1.1.2] - 2026-10-07

### Changed

- AGENTS.md asks for a docstring on each public attribute and property

### Fixed

- The API-pages extension loads autodoc and autosummary itself (docs)

## [1.1.1] - 2026-10-07

### Fixed

- Inherited-member links resolve however the docs name the base class (docs)

## [1.1.0] - 2026-10-07

### Added

- Pandas-style class pages, with a page per member (docs)
- A subclass page links to what it inherits (docs)
- NumPy pydocstyle by default, a `test_os` question, and an adoption guide
- README and AGENTS examples are kept as written; AGENTS.md says how tests handle warnings

### Fixed

- Follow-ups from moving the packages onto v1.0.0

## [1.0.0] - 2026-10-06

### Changed

- **Breaking:** The template moved from cookiecutter to copier, with modernized tooling
- Versioned docs, changelog drafts (`just changelog`), uv 0.12, wider Dependabot coverage

### Fixed

- Pin setup-uv to an exact release; it publishes no v10 tag (ci)

[Unreleased]: https://github.com/jmineau/python-template/compare/v1.5.2...HEAD
[1.5.2]: https://github.com/jmineau/python-template/compare/v1.5.1...v1.5.2
[1.5.1]: https://github.com/jmineau/python-template/compare/v1.5.0...v1.5.1
[1.5.0]: https://github.com/jmineau/python-template/compare/v1.4.2...v1.5.0
[1.4.2]: https://github.com/jmineau/python-template/compare/v1.4.1...v1.4.2
[1.4.1]: https://github.com/jmineau/python-template/compare/v1.4.0...v1.4.1
[1.4.0]: https://github.com/jmineau/python-template/compare/v1.3.1...v1.4.0
[1.3.1]: https://github.com/jmineau/python-template/compare/v1.3.0...v1.3.1
[1.3.0]: https://github.com/jmineau/python-template/compare/v1.2.1...v1.3.0
[1.2.1]: https://github.com/jmineau/python-template/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/jmineau/python-template/compare/v1.1.3...v1.2.0
[1.1.3]: https://github.com/jmineau/python-template/compare/v1.1.2...v1.1.3
[1.1.2]: https://github.com/jmineau/python-template/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/jmineau/python-template/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/jmineau/python-template/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/jmineau/python-template/releases/tag/v1.0.0
