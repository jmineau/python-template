# python-template

A [copier](https://copier.readthedocs.io) template for Python packages, built
from the conventions of [lair](https://github.com/jmineau/lair),
[fips](https://github.com/jmineau/fips), [PYSTILT](https://github.com/jmineau/PYSTILT),
[arl-met](https://github.com/jmineau/arl-met) and friends. Unlike a one-shot
generator, copier records which template version a project came from, so
`copier update` brings later template improvements into existing projects as
an ordinary, reviewable diff.

## Use it

```bash
uv tool install copier          # or run it ad hoc: uvx copier ...
copier copy gh:jmineau/python-template my-package
```

Copier asks a few questions and prints the next steps (`uv lock`, `git init`,
`uv sync`, `uv run pre-commit install`). The author questions have no defaults; to
answer them once for every template, put them in copier's [user settings](https://copier.readthedocs.io/en/stable/settings/)
(`~/.config/copier/settings.yml`):

```yaml
defaults:
  full_name: Ada Lovelace
  email: ada@example.org
  github_username: ada
  orcid: 0000-0000-0000-0000
  affiliation: Analytical Engine Society
```

Later, from inside the project:

```bash
copier update                   # pull in template changes since your last copy/update
```

Copier merges the template's changes with yours; review the diff (conflicts get
git-style markers) and commit it like any other change.

### Questions

| Question | Default | Notes |
|---|---|---|
| `full_name`, `email`, `github_username` | — | Author and repository owner; required, so `--defaults` needs them as `--data` |
| `orcid`, `affiliation` | blank | For CITATION.cff and Zenodo |
| `project_name` | — | Human-readable, e.g. "My Package"; no `"` or `\` |
| `repository_name` | from `project_name` | `my-package` |
| `distribution_name` | from `repository_name` | The `pip install` / PyPI name |
| `package_name` | from `distribution_name` | The import name (`mypackage`) |
| `project_short_description` | — | One line; no `"` or `\` |
| `python_min` | 3.11 | Oldest supported Python; CI tests it through 3.14 |
| `publish_to_pypi` | yes | Adds trusted publishing to PyPI on release |
| `versioning` | semver | `semver`: you choose each `X.Y.Z`. `calver`: `YYYY.M.PATCH`, M the month of the release (`2026.11.1`, `2026.11.2`, `2026.12.1`); adds `just next-version`, which prints the next version from the `v*` tags and today's date, and `just release` refuses any other |
| `docs_intersphinx` | none | Other projects' docs the API pages link to (intersphinx), as `name: docs URL`, e.g. `{pandas: https://pandas.pydata.org/docs/}`; `python` and `numpy` are always in |
| `docs_notebooks` | no | Runs notebooks, and code cells in Markdown pages, when the docs build ([myst-nb](https://myst-nb.readthedocs.io)); adds Jupyter to the dev tools |
| `pixi` | no | A [pixi](https://pixi.sh) environment (`[tool.pixi]` in `pyproject.toml`, `pixi.lock`) for dependencies pip cannot install, such as conda-forge's ESMF: adds a Tests job that runs the suite in it with coverage, and the monthly Pixi update workflow, which opens a pull request when `pixi update` changes `pixi.lock`. Run `pixi lock` and commit the lock before the first push |
| `cli` | none | The command-line entry point's name (the template writes `[project.scripts]` and a `__main__.py` with `main()` to extend); adds a Tests job that builds the wheel, installs it in a clean environment and runs `NAME --help` |
| `import_contracts` | no | Checks import contracts with [import-linter](https://import-linter.readthedocs.io): adds `just imports` (in `quality-check` and a Code Quality step) and a starter `[tool.importlinter]` contract to keep beside the package's own |
| `test_os` | Linux, macOS, Windows | Where the tests run; Linux is required (coverage uploads from it). Linux runs every Python; the others run `python_min` and 3.14 only |
| `test_extras` | `--all-extras` | Flags the tests job gives `uv sync`; `--extra a --extra b` when an extra will not install on every system, empty for none |
| `copyright_year` | this year | LICENSE |

## Adopting it in an existing package

Copier can't merge a template into a project that didn't start from it, so the
first time is by hand; `copier update` takes over from then on.

1. Render the template with the package's answers into a scratch folder, and
   compare it with the package:

   ```bash
   copier copy --defaults --data project_name=mypkg --data full_name=... --data email=... --data github_username=... \
       --data publish_to_pypi=true ... \
       gh:jmineau/python-template /tmp/mypkg-baked
   diff -ru /tmp/mypkg-baked mypkg
   ```

2. Port what applies, and keep what is the package's own (a compiled extension,
   extra CI jobs, a release schedule). One commit per concern reads best:
   versions from tags (setuptools-scm: drop the static version and its copies,
   and CITATION.cff's `version`), the type checker, the Python floor, the
   template's tooling, docstring style.
3. Copy the rendered `.copier-answers.yml` into the package, then check that
   `copier update --defaults` in a clean clone changes nothing.
4. Expect warnings-as-errors to find things. Fix the package's own warnings;
   a test that triggers one on purpose asserts it with `pytest.warns`; a
   third-party one is ignored by message and module in `[tool.pytest]`.
5. Seed the docs site with the latest release, or the site opens at `dev/`
   until the next tag. Build the release's docs from its tag, add them to the
   `gh-pages` branch with the template's script, and push it:

   ```bash
   git worktree add --detach ../mypkg-docs vX.Y.Z
   (cd ../mypkg-docs && uv sync --frozen && uv run sphinx-build -M html docs docs/_build)
   git clone --single-branch --branch gh-pages https://github.com/OWNER/mypkg site  # or, if none yet:
   #   git init site && git -C site checkout --orphan gh-pages
   uv run --no-project --with packaging python mypkg/.github/scripts/docs_versions.py \
       site ../mypkg-docs/docs/_build/html X.Y.Z --base-url https://OWNER.github.io/mypkg/
   git -C site add --all && git -C site commit -m "docs: publish X.Y.Z" && git -C site push origin gh-pages
   ```

   Without a seed, the Documentation workflow creates the branch on its first
   run on main.
6. On GitHub, once the `gh-pages` branch exists: Settings > Pages > Source:
   Deploy from a branch, branch `gh-pages`, folder `/ (root)`; or

   ```bash
   echo '{"build_type": "legacy", "source": {"branch": "gh-pages", "path": "/"}}' |
       gh api -X PUT repos/OWNER/mypkg/pages --input -
   ```

   GitHub Pages then rebuilds the site after every push to the branch.
7. On GitHub: Settings > Actions > General > Workflow permissions: tick "Allow
   GitHub Actions to create and approve pull requests", so the monthly Upgrade
   lock workflow can open its pull request.
8. On GitHub, protect what a release depends on:
   - Settings > Rules > Rulesets > New branch ruleset, target the default
     branch: "Restrict deletions" and "Block force pushes".
   - New tag ruleset, target `refs/tags/v*`, no bypass: "Restrict deletions",
     "Restrict updates" and "Block force pushes", so a release tag cannot be
     moved or removed once published.
   - With `publish_to_pypi`: Settings > Environments > `pypi` (the Publish
     workflow creates it on its first run, or add it first) > Deployment
     branches and tags > Selected, add the tag rule `v*`, so only a release
     tag can publish.

## Moving a package onto the docs layout

The template's docs have one layout: `getting_started/`, `guides/`, `tutorials/`,
`reference/` (the generated API pages in `reference/api/`) and `development/`.
`copier update` keeps a package's own pages where they are, so a package adopted
before the layout moves its pages itself. A package with nothing for a folder
leaves it out of `index.rst` (runtraj has no `tutorials/`).

Every move is the same four things:

1. Move each page into its folder, then fix each `toctree` and `:doc:` link;
   `index.rst` lists the section indexes.
2. Point the API pages at `reference/api/`: `:toctree: api` in the reference
   pages that list the API, and the template's `.gitignore` line and `just`
   recipes (`build-docs`, `docs-serve`'s `--re-ignore`, `clean`). Also anything
   else that names the old folder (`exclude_patterns` in `docs/conf.py`, a test
   that skips generated pages, `AGENTS.md`).
3. Fix the links outside `docs/`: `README.md`, `CONTRIBUTING.md`, `AGENTS.md`
   and the docstrings.
4. `just build-docs`: warnings are errors, so a broken link fails the build.

A moved page has a new URL. The versioned docs keep the old versions at the old
URLs, but a link to `stable/<old page>` breaks, so move pages together with a
change that already rewrites them.

What it takes in each package, checked on 2026-12-09 against the default branch
of each (all on template v1.5.2):

| Package | Docs now | What moving takes |
|---|---|---|
| PYSTILT | On the layout, API pages in `reference/_api/` | Rename it to `reference/api/` in the `:toctree: _api` lines, `.gitignore`, the three `justfile` lines (`build-docs`, `docs-serve`, `clean`; the template's replace the hand-edited ones), `exclude_patterns` in `docs/conf.py` and the `_api` filter in `tests/test_docs_examples.py` |
| runtraj | The same, no `tutorials/` | The same rename; its `.gitignore` already lists `reference/api/` |
| uataq | `getting_started/`, `guides/`, `reference/`; `contributing.rst` at the top; API pages in `docs/api/` | `contributing.rst` to `development/`; `docs/api/` to `reference/api/`: the `:toctree: ../api` lines in `reference/functions_and_modules.rst` become `api`, plus `.gitignore`, the `justfile` and the `docs/api/` sentence in `contributing.rst` |
| fips | `getting_started/`, `user_guide/` (13 pages and `examples/`), `reference/`; API pages already in `reference/api/` | `user_guide/` to `guides/`, `user_guide/examples/` to `tutorials/`, a `development/` with the contributing page; links to `user_guide/` in the docs, `README.md`, `AGENTS.md` and `CONTRIBUTING.md`; drop the dead `docs/_autosummary/` line from `.gitignore` |
| arl-met | 23 flat pages | `installation`, `quickstart`, `getting-started` to `getting_started/`; `user-guides` (becomes `guides/index`) and the nine task pages (`downloading`, `mirroring`, `converting`, `cataloging`, `cropping`, `concatenating`, `writing`, `checking`, `sampling`) and `vertical` to `guides/`; `to-a-hysplit-run` to `tutorials/`; `reference`, `api`, `format` and `hysplit` to `reference/`; `contributing` and `development` to `development/`. `api.rst`'s `:toctree: _autosummary` becomes `api`, with `.gitignore`, the `justfile` and `AGENTS.md` |
| lair | `install`, `quickstart`, `data`, `api` at the top and `examples/` | `install` to `getting_started/installation`, `quickstart` to `getting_started/`, `examples/` (each page a worked example) to `tutorials/`, `api` and `data` to `reference/`; the `api` move is the `_autosummary` change above |
| slv | `installation`, `quickstart`, `api`, `contributing` at the top and `guides/` | `installation` and `quickstart` to `getting_started/`, `api` to `reference/`, `contributing` to `development/`; the `_autosummary` change above |

## What you get

| Area | Tooling |
|---|---|
| Environment | [uv](https://docs.astral.sh/uv/) with a committed `uv.lock`; dev tools and docs in one PEP 735 `dev` group |
| Tasks | [just](https://just.systems/): `just quality-check`, `just test`, `just build-docs`, `just release X.Y.Z`, ... CI runs the same recipes |
| Packaging | setuptools, `src/` layout, PEP 639 license, `py.typed` |
| Versions | [setuptools-scm](https://setuptools-scm.readthedocs.io): the version is the git tag; `.devN` versions between releases |
| Lint and format | [ruff](https://docs.astral.sh/ruff/) (`E F UP B SIM I D D213 NPY RUF100`; pydocstyle with the NumPy convention) |
| Types | [pyrefly](https://pyrefly.org) |
| Tests | pytest 9 (strict, warnings are errors, `network`/`slow` markers), parallel with pytest-xdist, pytest-cov, Codecov (no pull request comment; its checks are informational, so they never fail a pull request); the `>>>` examples in docstrings run as tests (`--doctest-modules`) |
| Docstrings | NumPy style, [docstr-coverage](https://github.com/HunterMcGushion/docstr_coverage) ≥ 95% |
| Docs | Sphinx + PyData theme, one layout (`getting_started/`, `guides/`, `tutorials/`, `reference/`, with the generated API pages in `reference/api/`, and `development/`), pandas-style API pages (a page per class, with tables of its attributes and methods, and a page per member), copy buttons, examples that run when the docs build (matplotlib's `.. plot::` in docstrings, IPython's `.. ipython::` in `.rst` pages, and with `docs_notebooks`, notebooks and code cells in Markdown pages), live preview (`just docs-serve`), built with warnings as errors; versioned on GitHub Pages (`dev/`, one folder per release, `stable/`) with a version dropdown; optional logo, favicon and link-preview image ([below](#logo-favicon-and-link-preview)) |
| pre-commit | pre-commit-hooks, rST checks, validate-pyproject, [zizmor](https://docs.zizmor.sh); `uv lock`, ruff and pyrefly run from `.venv`, so `uv.lock` pins their versions |
| Changelog | Keep a Changelog, written at release (pull requests leave it alone): `just changelog` drafts the entries from Conventional Commits ([git-cliff](https://git-cliff.org)) |
| CI | Tests (the chosen operating systems × all supported Pythons, plus one job with every dependency at its declared minimum, `just sync-floors`; the `cli` and `pixi` questions add jobs, and `import_contracts` a step, see the questions above), Code Quality, Documentation, Publish (tag push → PyPI trusted publishing with attestations → GitHub Release from CHANGELOG → Zenodo) |
| Upkeep | no Dependabot in a package: this repository's monthly Bump pins workflow moves the action pins, hook revs and `uv_version` and opens one pull request (Dependabot moves only this repository's own workflows), and packages get them from `copier update`; in each package a monthly workflow runs `uv lock --upgrade` and opens a pull request when `uv.lock` changes, so the newest release for each supported Python gets tested (never raises minimum versions) |
| Project files | AGENTS.md, CONTRIBUTING.md, CHANGELOG.md, CITATION.cff, `.zenodo.json`, issue forms, PR template |

Generated projects score clean on the Scientific Python
[repo-review](https://learn.scientific-python.org/development/guides/repo-review/)
(deliberate exceptions are listed in `[tool.repo-review]`), and their workflows
pass [actionlint](https://github.com/rhysd/actionlint) and zizmor.

## Logo, favicon and link preview

All optional. The docs pick up each file in `docs/_static/` that exists; no
change to `conf.py` is needed. The list below is written so it can be handed
as is to whoever (or whatever agent) draws them.

1. **`logo.svg`**: the symbol, without the package name (the navbar already
   shows the name as text beside it). A true vector SVG: no embedded bitmaps,
   any text converted to paths, a square `viewBox` and no fixed
   `width`/`height`, under about 20 KB, no scripts or external references.
   It must read at 40 px tall on white, the navbar size, and stay
   recognisable at 16 px: few shapes, thick strokes, no fine detail.
2. **`logo_dark.svg`** (optional): the same symbol recoloured for a dark
   background (about `#121212`). Without it, `logo.svg` is used in both themes.
3. **`favicon.ico`**: the browser-tab icon, made from `logo.svg`, with 16, 32
   and 48 px images:
   `magick -background none docs/_static/logo.svg -define icon:auto-resize=48,32,16 docs/_static/favicon.ico`
4. **`social-preview.png`**: the picture Slack, Discord and the like show for
   a link to the docs. 1200×630 PNG, under 1 MB, solid background (no
   transparency): the symbol, the package name and a one-line tagline from
   `description` in `pyproject.toml`, all at least 60 px from the edges since
   some sites crop them. The docs point at it on the `main` branch on GitHub,
   so a preview shows only once it is merged. Upload the same file in the
   repository's Settings > General > Social preview for GitHub's own links.

Use two or three flat colours that work on both light and dark backgrounds,
with no gradients. Before calling it done: render each file to PNG and look
at it (the logo at 40 px and 16 px, the preview card at full size), then run
`just build-docs` and check that `docs/_build/html/index.html` references
`_static/logo.svg`.

## Layout

```
copier.yml          questions, computed values (python_max, uv_version) and the after-copy message
template/           the project; files ending in .jinja are rendered, everything else is copied as is
justfile            `just bake`, `just test` for working on the template
fixtures/           examples `just test` adds to the baked project, one of each kind the docs can run
.github/workflows/  template.yml bakes the template and runs every check in the result
```

See [CONTRIBUTING.md](CONTRIBUTING.md) to change the template.

## License

MIT; see [LICENSE](LICENSE).
