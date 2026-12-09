"""Move the action pins in template/.github/workflows/*.jinja, and uv_version in copier.yml, to the newest releases.

Dependabot skips `.jinja` files, so this does what it does for the packages' own
workflows: `owner/repo@v7` and `owner/repo@v10.2.0` keep their precision, and
`owner/repo@<sha> # v7.0.1` gets the new commit and the new version comment. A
release younger than a week is skipped, as Dependabot's cooldown did. uv_version
(the uv every project's CI installs) follows the same rule. Needs
the `gh` CLI, signed in. Edits the files in place and prints each change.
"""

import json
import re
import subprocess
from pathlib import Path

PIN = re.compile(r"(uses: )([\w.-]+/[\w.-]+)@(\S+)(?: # (v\S+))?")
NEWEST_ELIGIBLE = (
    "[.[] | select(.draft == false and .prerelease == false"
    " and (.published_at | fromdate) < now - 7 * 86400)][0].tag_name // empty"
)


def gh(path: str, jq: str) -> str:
    return subprocess.check_output(["gh", "api", path, "--jq", jq], text=True).strip()


def version(tag: str) -> tuple[int, ...]:
    return tuple(int(part) for part in tag.removeprefix("v").split("."))


newest: dict[str, str] = {}  # repo -> newest eligible release tag


def bump(match: re.Match) -> str:
    prefix, repo, ref, comment = match.groups()
    is_sha = re.fullmatch(r"[0-9a-f]{40}", ref) is not None
    current = comment if is_sha else ref
    if repo not in newest:
        newest[repo] = gh(f"repos/{repo}/releases?per_page=30", NEWEST_ELIGIBLE)
    latest = newest[repo]
    if not latest:
        return match.group(0)
    n = len(version(current))  # `v7` stays a major pin
    if version(latest)[:n] <= version(current):
        return match.group(0)
    tag = "v" + ".".join(str(p) for p in version(latest)[:n])
    print(f"{repo}: {current} -> {tag}")
    if is_sha:
        sha = gh(f"repos/{repo}/commits/{latest}", ".sha")
        return f"{prefix}{repo}@{sha} # {latest}"
    return f"{prefix}{repo}@{tag}"


root = Path(__file__).resolve().parents[2] / "template/.github/workflows"
for path in sorted(root.glob("*.jinja")):
    text = path.read_text()
    new = PIN.sub(bump, text)
    if new != text:
        path.write_text(new)

copier = root.parents[2] / "copier.yml"
text = copier.read_text()
UV_VERSION = re.compile(r'(uv_version:\n  type: str\n  default: ")([\d.]+)"')
current = UV_VERSION.search(text).group(2)
latest = gh("repos/astral-sh/uv/releases?per_page=30", NEWEST_ELIGIBLE)
if latest and version(latest) > version(current):
    print(f"astral-sh/uv: {current} -> {latest}")
    copier.write_text(UV_VERSION.sub(rf'\g<1>{latest}"', text))
