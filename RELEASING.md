# Releasing from GitHub

Releases are cut on GitHub. Publishing a GitHub release whose tag is
`python-vX.Y.Z` builds `ohdsi-atlas-client`, uploads it to PyPI with **Trusted
Publishing** (OIDC — no PyPI token is stored), and attaches the sdist and wheel
to the release.

## One-time setup

1. **Pending publisher on PyPI.** <https://pypi.org/manage/account/publishing/>
   → add:

   | Field | Value |
   |---|---|
   | PyPI project name | `ohdsi-atlas-client` |
   | Owner | `OHDSI` |
   | Repository name | `OhdsiAtlasClient` |
   | Workflow name | `python-release.yml` |
   | Environment name | `pypi` |

   Until the first successful publish there is no PyPI project; the pending
   publisher creates it.

2. **GitHub environment.** *Settings → Environments → New environment* → `pypi`.
   Optional: add required reviewers so a maintainer approves each publish.

3. **Version tag rule.** *Settings → Rules → Rulesets* → restrict creation of
   tags matching `python-v*` to maintainers.

## Release

1. Bump the version and tag (runs tests, builds, checks, and creates
   `python-vX.Y.Z`):

   ```bash
   scripts/release_python.sh 0.2.0
   git push origin HEAD --tags
   ```

2. **GitHub → Releases → Draft a new release**, choose tag `python-v0.2.0`,
   set the title and release notes, then **Publish release**.

3. The `Publish Python package to PyPI` workflow runs:
   - verifies the tag matches `pyproject.toml`;
   - runs ruff, mypy and pytest;
   - builds, runs `twine check`, and smoke-tests the wheel;
   - uploads to <https://pypi.org/project/ohdsi-atlas-client/>;
   - attaches the sdist and wheel to the release.

A **draft** release only builds and tests. To rehearse without publishing, use
*Actions → Publish Python package to PyPI → Run workflow* with **dry-run**
ticked (the default); untick it to publish the current version again.

## Manual fallback

```bash
cd ohdsi-atlas-client
python -m build
python -m twine upload dist/*
```

`twine` prompts for `__token__` and a PyPI API token.

## Before you release

- [ ] `CHANGELOG.md` has an entry for the version
- [ ] `Python` workflow is green on `main`
- [ ] The tag is `python-vX.Y.Z` and matches `pyproject.toml`
