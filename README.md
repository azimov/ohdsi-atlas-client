# OhdsiAtlasClient

[![PyPI](https://img.shields.io/badge/PyPI-ohdsi--atlas--client-blue)](https://pypi.org/project/ohdsi-atlas-client/)
[![Python](https://github.com/OHDSI/OhdsiAtlasClient/actions/workflows/python-ci.yml/badge.svg)](https://github.com/OHDSI/OhdsiAtlasClient/actions/workflows/python-ci.yml)
[![R-CMD-check](https://github.com/OHDSI/OhdsiAtlasClient/actions/workflows/R_CMD_check_Hades.yaml/badge.svg)](https://github.com/OHDSI/OhdsiAtlasClient/actions/workflows/R_CMD_check_Hades.yaml)

Aligned Python and R clients for **OHDSI ATLAS 3.0** and **WebAPI 3.0**. They succeed
[`ROhdsiWebApi`](https://ohdsi.github.io/ROhdsiWebApi/) (ATLAS 2.x) for ATLAS 3.0 and later.

| | Python | R |
|---|---|---|
| Package | `ohdsi-atlas-client` | `OhdsiAtlasClient` |
| Install | `pip install ohdsi-atlas-client` | `remotes::install_github("OHDSI/OhdsiAtlasClient", subdir = "OhdsiAtlasClient")` |
| Import | `from ohdsi_atlas_client import Atlas` | `library(OhdsiAtlasClient)` |
| Source | [`ohdsi-atlas-client/`](ohdsi-atlas-client/) | [`OhdsiAtlasClient/`](OhdsiAtlasClient/) |

Both clients accept **personal API keys only** (no passwords or JWTs), discover the
WebAPI root from any ATLAS URL, refuse servers older than 3.0, and expose the same
344-operation endpoint catalog.

## Install

```bash
pip install ohdsi-atlas-client                     # Python
pip install "ohdsi-atlas-client[circe,keyring]"    # + Circepy models, OS keyring
remotes::install_github("OHDSI/OhdsiAtlasClient", subdir = "OhdsiAtlasClient")  # R
```

## Use

```python
import os
from ohdsi_atlas_client import Atlas

atlas = Atlas("https://atlas.example.org",
              api_key=os.environ["OHDSI_ATLAS_CLIENT_API_KEY"])
atlas.concepts.search("EUNOMIA", "diclofenac", rows=10)
atlas.cdm_results.concept_counts("EUNOMIA", [1124300])
cohort = atlas.cohorts.create("My cohort", expression)
atlas.cohorts.generate(cohort.id, "EUNOMIA")
```

```r
library(OhdsiAtlasClient)

atlas <- connectAtlas("https://atlas.example.org",
                      apiKey = Sys.getenv("OHDSI_ATLAS_CLIENT_API_KEY"))
atlas$concepts$search("EUNOMIA", "diclofenac", rows = 10)

# CohortGenerator-ready: json, rendered sql, atlasId, logicDescription
cohortDefinitionSet <- getCohortDefinitionSetFromAtlas(
  atlas, cohortIds = c(1, 2),
  cdmDatabaseSchema = "cdm", targetDialect = "postgresql"
)
```

Every endpoint has a low-level escape hatch: `atlas.call("cohortdefinition.generateCohort", id = 1, sourceKey = "EUNOMIA")`.

## Documentation

- [Recipes](docs/recipes.md) · [API reference](docs/reference.md) · [Endpoint coverage](docs/endpoints.md) · [Parity](docs/parity.md)
- [Authentication](docs/authentication.md) · [Configuration](docs/configuration.md) · [Troubleshooting](docs/troubleshooting.md)
- [Migrating from ROhdsiWebApi](docs/migrating-from-rohdsiwebapi.md)
- R vignettes: `vignette("ohdsi_atlas_client", package = "OhdsiAtlasClient")`

## Releasing

```bash
cd ohdsi-atlas-client
python -m pip install -e ".[dev]"
./scripts/release.sh 0.1.0      # tests, lint, build, twine check, tags python-v0.1.0
git push origin main --tags     # GitHub Actions publishes to PyPI (trusted publishing)
```

See [`RELEASING.md`](RELEASING.md) for the one-time PyPI setup.

## License

Apache License 2.0. See [`LICENSE`](LICENSE).
