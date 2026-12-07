#!/usr/bin/env bash
# Release ohdsi-atlas-client to PyPI.
#
#   scripts/release_python.sh 0.2.0
#
# Runs the checks, builds the distributions, validates them, and creates the
# annotated tag that the "Publish Python package to PyPI" workflow publishes.
# Pushing the tag is the only manual step:
#
#   git push origin HEAD --tags
#
# One-time PyPI setup (a "Pending Publisher" for the environment `pypi`) is in
# RELEASING.md.

set -euo pipefail

VERSION="${1:-}"
if [ -z "${VERSION}" ]; then
  echo "usage: $0 <version>   e.g. $0 0.1.0" >&2
  exit 2
fi

ROOT="$(git rev-parse --show-toplevel)"
PKG_DIR="${ROOT}/ohdsi-atlas-client"
cd "${PKG_DIR}"

PY="${PYTHON:-python3}"

echo "==> Setting version ${VERSION}"
"${PY}" - "${VERSION}" <<'PY'
import pathlib, re, sys
version = sys.argv[1]
if not re.fullmatch(r"\d+\.\d+\.\d+([.-][0-9A-Za-z.-]+)?", version):
    raise SystemExit(f"not a valid version: {version!r}")
path = pathlib.Path("pyproject.toml")
path.write_text(re.sub(r'(?m)^version = .*$', f'version = "{version}"', path.read_text(), count=1))
vpath = pathlib.Path("src/ohdsi_atlas_client/_version.py")
vpath.write_text(re.sub(r'(?m)^__version__ = .*$', f'__version__ = "{version}"', vpath.read_text(), count=1))
PY
grep -m1 '^version' pyproject.toml
grep -m1 '__version__' src/ohdsi_atlas_client/_version.py

echo "==> Installing dev dependencies"
"${PY}" -m pip install -q -e ".[dev]"

echo "==> Lint and type-check"
"${PY}" -m ruff check .
"${PY}" -m mypy src

echo "==> Tests"
"${PY}" -m pytest -q

echo "==> Build"
rm -rf dist
"${PY}" -m build

echo "==> Validate distributions"
"${PY}" -m twine check dist/*

echo "==> Smoke test the wheel"
SMOKE="$(mktemp -d)"
"${PY}" -m venv "${SMOKE}/venv"
"${SMOKE}/venv/bin/pip" install -q dist/*.whl
"${SMOKE}/venv/bin/python" -c "import ohdsi_atlas_client as c; assert c.__version__ == '${VERSION}', c.__version__"
"${SMOKE}/venv/bin/ohdsi-atlas-client" --version
rm -rf "${SMOKE}"

echo "==> Tagging python-v${VERSION}"
git -C "${ROOT}" tag -a "python-v${VERSION}" -m "ohdsi-atlas-client ${VERSION}"

cat <<MSG

Done. Distributions are in ${PKG_DIR}/dist/:
$(ls -1 "${PKG_DIR}/dist")

Publish by pushing the tag:

  git push origin HEAD --tags

GitHub Actions (.github/workflows/python-release.yml) will publish to
https://pypi.org/project/ohdsi-atlas-client/ using trusted publishing.
To build without publishing, run the workflow manually with "dry-run" on.
MSG
