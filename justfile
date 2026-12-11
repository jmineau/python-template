# python-template maintenance tasks.

tmp := env("TMPDIR", "/tmp")

# Show available recipes
list:
    @just --list

# Generate a project from the working tree (uncommitted changes included)
bake dest=(tmp / "python-template-bake") *data:
    rm -rf {{ dest }}
    uvx copier copy --defaults --vcs-ref=HEAD --data project_name="Test Package" --data full_name="Test Author" --data email=test@example.invalid --data github_username=testuser {{ data }} . {{ dest }}
    @echo "Baked into {{ dest }}"

# Bake with every yes/no question answered yes (versioning calver), then no (semver), and run every check, release step and version check in each
test:
    #!/usr/bin/env bash
    set -euo pipefail
    template="$PWD"
    root="{{ tmp }}/python-template-test"
    rm -rf "$root"
    mkdir -p "$root"
    # The author questions have no defaults.
    author=(--data full_name="Test Author" --data email=test@example.invalid --data github_username=testuser)
    git_() { git -c user.name="Template Test" -c user.email="test@example.invalid" "$@"; }
    # opt answers the yes/no questions: publish_to_pypi, docs_notebooks, import_contracts and pixi; it also
    # picks the versioning question's answer: calver for true, semver for false.
    # An answer that goes into quoted strings may not hold a " (or a \: the same check).
    for q in full_name affiliation project_name project_short_description; do
        if uvx copier copy --defaults --vcs-ref=HEAD "${author[@]}" --data project_name="Test Package" --data "$q"='A "quoted" one' \
            "$template" "$root/quoted-$q" >/dev/null 2>&1; then
            echo "$q accepts a quote." >&2; exit 1
        fi
    done
    for opt in true false; do
        if [ "$opt" = true ]; then ver=calver; cli=testpackage; extras=--all-extras; else ver=semver; cli=; extras=; fi
        # docs_intersphinx: one of these packages' docs with the yes answers, none with the no.
        if [ "$opt" = true ]; then links='{arlmet: https://jmineau.github.io/arl-met/stable/}'; else links='{}'; fi
        dest="$root/optional-$opt"
        echo "::group::bake optional=$opt"
        uvx copier copy --defaults --vcs-ref=HEAD "${author[@]}" \
            --data project_name="Test Package" \
            --data publish_to_pypi="$opt" --data docs_notebooks="$opt" --data import_contracts="$opt" --data cli="$cli" --data test_extras="$extras" --data pixi="$opt" --data versioning="$ver" \
            --data docs_intersphinx="$links" \
            "$template" "$dest"
        cd "$dest"
        grep -qx 'required-version = ">=0.12"' pyproject.toml  # a fixed minimum, whatever uv_version is
        # Examples that run when the docs build: a figure in a docstring and an .rst
        # page with IPython blocks; with docs_notebooks, a Markdown page with a code
        # cell and a notebook too.
        cp -r "$template/fixtures/always/." .
        pages='session'
        if [ "$opt" = true ]; then
            cp -r "$template/fixtures/notebooks/." .
            # Branding files: with them the site gets a logo and a link preview.
            cp -r "$template/fixtures/branding/." .
            pages='session\n   guide\n   notebook'
        fi
        sed -i "s|^   tutorials/index$|   tutorials/index\n   $pages|" docs/index.rst
        grep -qx '   session' docs/index.rst
        git_ init --quiet && git_ checkout --quiet -b main
        uv lock
        # Without docs_notebooks, Jupyter stays out of the dev tools.
        if [ "$opt" = false ] && grep -q '^name = "ipykernel"$' uv.lock; then
            echo "uv.lock has ipykernel without docs_notebooks." >&2; exit 1
        fi
        git_ add --all
        git_ commit --quiet -m "chore: start from python-template"
        git_ tag v0.1.0
        uv sync --locked
        echo "::endgroup::"

        echo "::group::checks optional=$opt"
        uv run just quality-check
        # import_contracts: quality-check ran `just imports`; the starter contract fails on pytest.
        if [ "$opt" = true ]; then
            echo "import pytest" > src/testpackage/_bad.py
            if uv run just imports; then echo "imports passed with a forbidden import." >&2; exit 1; fi
            rm src/testpackage/_bad.py
        else
            if grep -q 'lint-imports\|importlinter\|import-linter' justfile pyproject.toml .github/workflows/quality.yml; then
                echo "Import contracts in a bake without import_contracts." >&2; exit 1
            fi
        fi
        # pytest collects the docstring examples under src/ next to the tests folder.
        collected="$(uv run pytest --collect-only -q)"
        grep -qF 'src/testpackage/plotting.py::testpackage.plotting.square' <<<"$collected"
        grep -qF 'tests/test_pkg.py::test_version' <<<"$collected"
        # A plain pytest run skips the network and slow tests; -m brings them back.
        if grep -qF 'test_marks.py' <<<"$collected"; then echo "pytest collected a network or slow test." >&2; exit 1; fi
        uv run pytest --collect-only -q -m network | grep -qF 'tests/test_marks.py::test_needs_network'
        uv run pytest --collect-only -q -m slow | grep -qF 'tests/test_marks.py::test_is_slow'
        # The test job's steps run in bash on every system, Windows included.
        grep -q 'shell: bash' .github/workflows/tests.yml
        # A push to main never cancels another push's run: only a pull request's run is cancelled.
        for w in tests quality docs; do
            grep -q "cancel-in-progress: .*github.event_name == 'pull_request'" ".github/workflows/$w.yml"
        done
        for w in tests quality; do
            grep -qF "&& github.ref || github.sha" ".github/workflows/$w.yml"
        done
        uv run just build-docs
        # The examples ran: each page's output and figures are in its HTML.
        sed 's/<[^>]*>//g' docs/_build/html/session.html | grep -qF 'square(5) = 25'
        grep -q 'session_squares.png' docs/_build/html/session.html
        grep -q 'class="plot-directive"' docs/_build/html/reference/api/testpackage.plotting.square.html
        # A constant a subclass sets again has a page that shows its value
        # (docs/_ext/api_pages.py), and a subclass of that subclass lists it as inherited.
        api=docs/_build/html/reference/api
        sed 's/<[^>]*>//g' "$api/testpackage.shapes.Triangle.name.html" | grep -q 'Triangle.name.*= .*triangle'
        sed 's/<[^>]*>//g' "$api/testpackage.shapes.Triangle.corners.html" | grep -q 'Triangle.corners.*= 3'
        sed 's/<[^>]*>//g' "$api/testpackage.shapes.RightTriangle.html" | grep -q 'From Triangle: corners, name'
        # A dataclass field whose default is a function is documented as the field: its
        # own comment and default on an attribute page, not the function's signature and
        # docstring. One described only in the class docstring has no page.
        sed 's/<[^>]*>//g' "$api/testpackage.fields.Logger.write.html" | grep -q 'Logger.write: Callable.*shout'
        sed 's/<[^>]*>//g' "$api/testpackage.fields.Logger.write.html" | grep -q 'Where the messages go, a function of one string'
        if grep -q 'Print text in capitals\|Prints the values to a stream' "$api"/testpackage.fields.Logger*.html; then
            echo "A Logger page shows a default function's docstring." >&2; exit 1
        fi
        test ! -e "$api/testpackage.fields.Logger.echo.html"
        sed 's/<[^>]*>//g' "$api/testpackage.fields.Logger.html" | grep -q 'Where a copy goes'
        test -e "$api/testpackage.fields.Logger.send.html"
        # A class page lists its members in tables, a page each (zoo/animals.py). The class
        # docstring's Methods section, and the Attributes entry of a member with a page, are
        # dropped so nothing shows twice; an attribute only the docstring describes stays, with no page.
        text() { sed 's/<[^>]*>//g' "$api/$1.html"; }
        z=testpackage.zoo.animals
        text $z.Animal | grep -q 'Make its sound'
        text $z.Animal | grep -q 'How many legs it stands on'
        text $z.Animal | grep -q 'Its tail, described only in the class docstring'
        if text $z.Animal | grep -q 'Listed in the class docstring only\|The legs entry in the class docstring'; then
            echo "A class page shows its docstring's Methods or Attributes entries again." >&2; exit 1
        fi
        test -e "$api/$z.Animal.speak.html"
        test -e "$api/$z.Animal.legs.html"
        test ! -e "$api/$z.Animal.tail.html"
        # A subclass links to the base class's pages; a private mixin's members are its own.
        text $z.Dog | grep -q 'From Animal: legs, speak'
        test -e "$api/$z.Dog.walk.html"
        test -e "$api/$z.Dog.fetch.html"
        test ! -e "$api/$z.Dog.speak.html"
        test ! -e "$api/$z.Dog.legs.html"
        # An enum's members are listed on its page.
        text $z.Color | grep -q "BROWN = "
        test ! -e "$api/$z.Color.BROWN.html"
        # A package page lists what it re-exports, without a second page for it.
        text testpackage.zoo | grep -q 'Exported from submodules'
        text testpackage.zoo | grep -q 'The colors a coat can have'
        test ! -e "$api/testpackage.zoo.Animal.html"
        grep -q 'og:description' docs/_build/html/index.html
        # session.rst's arlmet.Catalog links to arl-met's docs only through docs_intersphinx.
        if [ "$opt" = true ]; then
            grep -q 'href="https://jmineau.github.io/arl-met/stable/[^"]*arlmet.Catalog' docs/_build/html/session.html
        else
            if grep -q 'jmineau.github.io/arl-met' docs/_build/html/session.html; then echo "session.html links arl-met without docs_intersphinx." >&2; exit 1; fi
        fi
        if [ "$opt" = true ]; then
            grep -q '_static/logo.svg' docs/_build/html/index.html
            grep -q 'og:image.*social-preview.png' docs/_build/html/index.html
        else
            if grep -q 'og:image' docs/_build/html/index.html; then echo "index.html has a link preview without branding files." >&2; exit 1; fi
            if grep -q '_static/logo.svg' docs/_build/html/index.html; then echo "index.html has a logo without branding files." >&2; exit 1; fi
        fi
        if [ "$opt" = true ]; then
            grep -qF 'square(4) = 16' docs/_build/html/guide.html
            grep -qF 'square(3) = 9' docs/_build/html/notebook.html
            grep -q '<img' docs/_build/html/notebook.html
        fi
        # The installation page leaves the developer setup to the contributing page, and links it.
        grep -q 'href="../development/contributing.html"' docs/_build/html/getting_started/installation.html
        # The setup steps a new contributor copies work as written: just is in .venv, not on PATH.
        if grep -nE '^ *just ' README.md docs/getting_started/installation.rst; then
            echo "A setup page runs a bare just." >&2; exit 1
        fi
        uv run pre-commit run --all-files
        # Code Quality's pre-commit step skips the hooks its lint and type steps already run:
        # the SKIP list must name real hooks, so that all three show as skipped.
        skip="$(sed -nE 's/^ +SKIP: (.*)$/\1/p' .github/workflows/quality.yml)"
        test "$(SKIP="$skip" uv run just pre-commit | grep -cE '^(ruff check|ruff format|pyrefly)\.+Skipped$')" = 3
        uv run just dist
        # cli: the template writes the command and its __main__.py; run the smoke test job's own steps on the wheel just built.
        if [ "$opt" = true ]; then
            sed -n '/^  package:/,$p' .github/workflows/tests.yml | sed -nE 's/^ +(uv venv .*|uv pip .*|\.pkgtest\/.*)$/\1/p' | bash -euxo pipefail
            test "$(.pkgtest/bin/testpackage --help | head -1)" = "usage: testpackage [-h]"
            rm -rf .pkgtest
        elif grep -q 'package smoke test' .github/workflows/tests.yml || grep -q 'project.scripts' pyproject.toml || test -e src/testpackage/__main__.py; then
            echo "A command or smoke test job without cli." >&2; exit 1
        fi
        # pixi: lock the environment, then run the pixi job's own test command in it.
        if [ "$opt" = true ]; then
            command -v pixi >/dev/null || { echo "pixi is not installed (https://pixi.sh)." >&2; exit 1; }
            export PIXI_CACHE_DIR="$root/pixi-cache"
            # pixi-update.yml opens its pull request the way lock-upgrade.yml does.
            grep -q 'chore(deps): update pixi.lock' .github/workflows/pixi-update.yml
            if grep -q 'set -o pipefail\|switch --create' .github/workflows/pixi-update.yml; then
                echo "pixi-update.yml opens its pull request its own way again." >&2; exit 1
            fi
            pixi lock
            grep -q 'osx-arm64' pixi.lock  # a contributor on a Mac can install it too
            if grep -q 'win-64\|osx-64' pixi.lock; then echo "pixi.lock names a platform the starter does not lock." >&2; exit 1; fi
            sed -n '/^  pixi:/,/Upload coverage/p' .github/workflows/tests.yml | sed -nE 's/^ +run: (pixi run .*)$/\1/p' | bash -euxo pipefail
            test -s coverage.xml
            rm -rf pixi.lock .pixi coverage.xml
        else
            if grep -q 'pixi' pyproject.toml .github/workflows/tests.yml CONTRIBUTING.md || test -e .github/workflows/pixi-update.yml; then
                echo "pixi files in a bake without pixi." >&2; exit 1
            fi
        fi
        echo "::endgroup::"

        echo "::group::versions optional=$opt"
        test "$(uv run python -m setuptools_scm)" = 0.1.0
        test "$(uv run python -c 'import testpackage; print(testpackage.__version__)')" = 0.1.0
        ls dist/test_package-0.1.0.tar.gz dist/test_package-0.1.0-py3-none-any.whl
        # The command `just release` runs before it tags: it works in the src layout, and finds nothing new since the tag.
        grep -q 'griffe check testpackage --search src' justfile
        uv run --no-sync griffe check testpackage --search src --against v0.1.0
        test -z "$(git status --porcelain)" || { git status --short; echo "Checks left the tree dirty." >&2; exit 1; }
        git_ commit --quiet --allow-empty -m "chore: a commit after the release"
        uv sync --locked  # cache-keys: the new commit rebuilds the editable install
        dev="$(uv run python -c 'import testpackage; print(testpackage.__version__)')"
        echo "after one more commit: $dev"
        case "$dev" in 0.1.1.dev1+g*) ;; *) echo "expected 0.1.1.dev1+g..., got $dev" >&2; exit 1;; esac
        echo "::endgroup::"

        echo "::group::versioning=$ver optional=$opt"
        if [ "$ver" = semver ]; then
            if grep -q 'next-version\|YYYY\.M\.PATCH' justfile CONTRIBUTING.md AGENTS.md; then
                echo "The semver bake mentions calver." >&2; exit 1
            fi
        else
            grep -q '^next-version:' justfile
            grep -qF 'YYYY.M.PATCH' CONTRIBUTING.md
            grep -qF 'YYYY.M.PATCH' AGENTS.md
            # next-version in a throwaway repo; a fake `date` stands in for the calendar.
            nv="$root/next-version"
            mkdir -p "$nv/bin" && cp justfile "$nv/"
            printf '#!/bin/sh\necho "$FAKE_YM"\n' > "$nv/bin/date" && chmod +x "$nv/bin/date"
            nvgit() { git -c user.name="Template Test" -c user.email="test@example.invalid" -C "$nv" "$@"; }
            nvgit init --quiet
            next() { (cd "$nv" && PATH="$nv/bin:$PATH" FAKE_YM="$1" just next-version); }
            nvgit commit --quiet --allow-empty -m first
            # No tags: the first release of this month, from the real date.
            test "$(cd "$nv" && just next-version)" = "$(date +%Y.%-m).1"
            nvgit tag v0.1.0; nvgit tag v2026.11.1; nvgit tag v2026.11.2; nvgit tag v2026.11.3rc1
            nvgit tag v2026.1.7; nvgit tag v2026.10.9
            test "$(next 2026.11)" = 2026.11.3   # same month: one more (not the rc, not 2026.1.x)
            test "$(next 2026.12)" = 2026.12.1   # a new month starts again at 1
            test "$(next 2027.1)" = 2027.1.1     # and a new year
            test "$(next 2026.1)" = 2026.1.8     # M has no leading zero and 2026.10 is another month
            # just release refuses any other version, before it touches anything.
            git init --quiet --bare "$root/origin.git"
            git remote add origin "$root/origin.git" && git push --quiet origin main
            out="$(just release 2020.1.1 2>&1 || true)"
            grep -qF '2020.1.1 is not the next version' <<<"$out" || { echo "$out" >&2; exit 1; }
            out="$(just release "$(just next-version)" 2>&1 || true)"
            grep -qF "has no '## [" <<<"$out" || { echo "$out" >&2; exit 1; }  # got past the version check
        fi
        echo "::endgroup::"

        echo "::group::lock upgrade starts the on-demand workflows optional=$opt"
        # Run the workflow's own loop with a stub `gh`, over the baked workflows and one
        # more that a package adds: it starts those with workflow_dispatch and no schedule.
        loop="$(sed -n '/^ *for file in/,/^ *done/p' .github/workflows/lock-upgrade.yml)"
        grep -q workflow_dispatch <<<"$loop" || { echo "no dispatch loop in lock-upgrade.yml" >&2; exit 1; }
        stub="$root/dispatch-$opt"; mkdir -p "$stub/bin"
        printf '#!/bin/sh\necho "$3"\n' > "$stub/bin/gh" && chmod +x "$stub/bin/gh"  # gh workflow run FILE
        printf 'on:\n  workflow_dispatch:\n' > .github/workflows/extra.yml
        started="$(BRANCH=b PATH="$stub/bin:$PATH" bash -c "$loop" | sort | xargs)"
        rm .github/workflows/extra.yml
        test "$started" = "docs.yml extra.yml quality.yml tests.yml" || { echo "started: $started" >&2; exit 1; }
        echo "::endgroup::"

        echo "::group::changelog draft optional=$opt"
        git_ commit --quiet --allow-empty -m "feat(io): read the new format"
        git_ commit --quiet --allow-empty -m "fix!: drop the old reader"
        notes="$(uv run just changelog)"
        echo "$notes"
        grep -q '^### Added' <<<"$notes"
        grep -qF -- '- Read the new format (io)' <<<"$notes"
        grep -qF -- '- **Breaking:** Drop the old reader' <<<"$notes"
        if grep -qi 'a commit after the release' <<<"$notes"; then echo "The changelog draft lists a chore commit." >&2; exit 1; fi
        echo "::endgroup::"

        echo "::group::minimum dependencies optional=$opt"
        # What the Tests workflow's floors job runs, with the extras the test job installs; last, because it replaces .venv.
        floors="$(sed -nE 's/^ +run: uvx --from rust-just (just sync-floors.*)$/\1/p' .github/workflows/tests.yml)"
        test "$floors" = "just sync-floors \"$extras\"" || { echo "floors job runs: $floors" >&2; exit 1; }
        eval "$floors"
        UV_NO_SYNC=1 uv run just test
        echo "::endgroup::"
        cd "$template"
    done
    echo "::group::docs versions"
    # docs_versions.py deletes folders on the live gh-pages branch: run it on a scratch site.
    site="$root/site"; html="$root/html"
    mkdir -p "$site" "$html" && echo built > "$html/index.html"
    for target in dev 0.1.0rc1 0.1.0 0.2.0rc1 0.1.1; do
        uv run --no-project --with packaging python "$template/template/.github/scripts/docs_versions.py" \
            "$site" "$html" "$target" --base-url https://example.github.io/pkg/ --prereleases upcoming
    done
    # The rc before a final release is gone; the upcoming one stays; stable is the newest final.
    test "$(cd "$site" && LC_ALL=C ls -d */ | tr -d / | xargs)" = "0.1.0 0.1.1 0.2.0rc1 dev stable"
    names="$(python3 -c 'import json, sys; print(*(e["name"] for e in json.load(sys.stdin)), sep="|")' < "$site/switcher.json")"
    test "$names" = "dev|0.2.0rc1|0.1.1 (stable)|0.1.0" || { echo "switcher.json lists: $names" >&2; exit 1; }
    grep -q 'url=stable/' "$site/index.html"
    echo "::endgroup::"
    echo "All checks passed for both variants."
