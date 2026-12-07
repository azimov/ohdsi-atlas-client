# Releasing the Python package

`ohdsi-atlas-client` is published to PyPI by GitHub Actions using **Trusted
Publishing**: no PyPI password or API token is stored in the repo.

## One-time setup (you do this once)

1. **Claim the name on PyPI.** On <https://pypi.org/manage/account/publishing/>
   add a *pending publisher*:

   | Field | Value |
   |---|---|
   | PyPI project name | `ohdsi-atlas-client` |
   | Owner | `OHDSI` |
   | Repository name | `OhdsiAtlasClient` |
   | Workflow name | `python-release.yml` |
   | Environment name | `pypi` |

   (If the repo is owned by a personal account, use that owner instead.)
   The name is checked on first publish, so nothing else is needed.

2. **Create the GitHub environment.** In the repo: *Settings → Environments →
   New environment* → name it `pypi`. Optional: add a deployment rule so only
   `OHDSI` maintainers can approve a release.

3. **Protect version tags.** *Settings → Rules → Rulesets* (or branch
   protection): restrict creation of `python-v*` tags to maintainers.

4. **Make the badge real.** The GitHub repository must be named
   `OhdsiAtlasClient` for the URLs in `README.md` and `pyproject.toml` to
   resolve.

## Every release

```bash
# from the repository root, on main
scripts/release_python.sh 0.1.0
git push origin HEAD --tags
```

The script sets the version in `pyproject.toml` and
`src/ohdsi_atlas_client/_version.py`, runs ruff, mypy, pytest, builds the sdist
and wheel, runs `twine check`, smoke-tests the wheel in a fresh venv, and tags
`python-v0.1.0`. Pushing the tag runs the `python-release.yml` workflow, which
repeats those checks, verifies the tag matches the package version, and uploads
to PyPI.

To rehearse without publishing, run *Actions → Publish Python package to PyPI
→ Run workflow* with **dry-run** ticked.

## Manual fallback (no GitHub Actions)

```bash
cd ohdsi-atlas-client
python -m build
python -m twine upload dist/*
```

`twine` prompts for `__token__` plus a PyPI API token.

## Checklist before tagging

- [ ] `CHANGELOG.md` has an entry for the version
- [ ] `README.md` quick start still runs (`python -c "import ohdsi_atlas_client"`)
- [ ] `main` is green on the `Python` workflow
- [ ] Tag is `python-vX.Y.Z` and matches `pyproject.toml`
