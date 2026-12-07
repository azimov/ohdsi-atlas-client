# Releasing

Same flow as [Circepy](https://github.com/OHDSI/Circepy): push a `vX.Y.Z` tag and
GitHub does the rest.

```bash
# 1. Bump the version and finalise the changelog
#    ohdsi-atlas-client/pyproject.toml
#    ohdsi-atlas-client/src/ohdsi_atlas_client/_version.py
#    ohdsi-atlas-client/CHANGELOG.md
# 2. Commit, tag, push
git commit -am "ohdsi-atlas-client 0.2.0"
git tag -a v0.2.0 -m "Release version 0.2.0"
git push origin main v0.2.0
```

Pushing the tag runs two workflows:

- **Release** (`.github/workflows/release.yml`): builds the sdist and wheel,
  checks them, verifies the version matches the tag, creates the GitHub release
  with changelog notes, and attaches the distributions.
- **Publish to PyPI** (`.github/workflows/publish-pypi.yml`): builds again,
  verifies the tag, and uploads to
  <https://pypi.org/project/ohdsi-atlas-client/> with Trusted Publishing (or
  `PYPI_API_TOKEN` if set).

Both also run from *Actions → … → Run workflow*.

## One-time setup

**PyPI Trusted Publisher.** <https://pypi.org/manage/account/publishing/> →
add:

| Field | Value |
|---|---|
| PyPI project name | `ohdsi-atlas-client` |
| Owner | `azimov` |
| Repository name | `ohdsi-atlas-client` |
| Workflow name | `publish-pypi.yml` |
| Environment name | `pypi` |

**GitHub environment.** *Settings → Environments → New environment → `pypi`*.

Optional fallback: add a `PYPI_API_TOKEN` secret; the publish workflow uses it
if trusted publishing fails.

**Moving to `OHDSI` later.** Add a second pending publisher with Owner `OHDSI`
and Repository `OhdsiAtlasClient`, then update the `azimov` URLs in `README.md`,
`CITATION.cff`, `mkdocs.yml`, `docs/index.md`, `OhdsiAtlasClient/DESCRIPTION`,
and `ohdsi-atlas-client/pyproject.toml`.
