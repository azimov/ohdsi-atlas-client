# OhdsiAtlasClient

Modern R client for **OHDSI ATLAS 3.0** and **WebAPI 3.0**.

```r
# Not yet on CRAN; install from GitHub
remotes::install_github("azimov/ohdsi-atlas-client", subdir = "OhdsiAtlasClient")
```

## Quick start

```r
library(OhdsiAtlasClient)

atlas <- connectAtlas(
  "https://atlas.example.org",
  apiKey = Sys.getenv("OHDSI_ATLAS_CLIENT_API_KEY")
)

atlas$version
vapply(atlas$sources$list(), `[[`, "", "sourceKey")

concepts <- atlas$concepts$search("EUNOMIA", "diclofenac", rows = 10)
counts <- atlas$cdmResults$conceptCounts("EUNOMIA", c(1124300))
```

## Configuration

Database connections and CDM schemas live in `~/.config/ohdsi`; one file can
hold several CDMs that share a connection.

```r
createSourceConfig(
  "ccae",
  database = list(
    driver = "postgresql",
    connection = list(
      server = "${OHDSI_DB_SERVER}",
      port = 5432,
      user = "${OHDSI_DB_USER}",
      password = "${OHDSI_DB_PASSWORD}"
    )
  ),
  cdms = list(
    CCAE_1 = list(cdm_database_schema = "cdm_v1",
                  results_database_schema = "scratch.scratch_jg"),
    CCAE_2 = list(cdm_database_schema = "cdm_v2",
                  results_database_schema = "scratch.scratch_jg")
  )
)

details <- connectionDetails("ccae", cdm = "CCAE_2")
```

`${VAR}` placeholders are read from the process environment, then `.Renviron`,
then `.env`. See the [configuration guide](../docs/configuration.md).

## Cohorts

```r
cohort <- atlas$cohorts$create("My cohort", expression)
print(atlas$cohorts$sql(expression))
job <- atlas$cohorts$generate(cohort$id, "EUNOMIA")
atlas$jobs$wait(job, timeout = 600)
```

## Cohort definition sets for CohortGenerator

`getCohortDefinitionSetFromAtlas()` returns the `cohortDefinitionSet` data
frame that [CohortGenerator](https://ohdsi.github.io/CohortGenerator/) consumes,
ready for `generateCohortSet()`:

```r
cohortDefinitionSet <- getCohortDefinitionSetFromAtlas(
  atlas,
  cohortIds = c(1, 2),
  cdmDatabaseSchema = "cdm",
  vocabularyDatabaseSchema = "vocab",
  resultsDatabaseSchema = "results",
  targetDialect = "postgresql"
)
```

ATLAS returns cohort SQL as a template with `@cdm_database_schema`-style
placeholders, and CohortGenerator runs that column unchanged, so the helper
renders it for the schemas you pass and fails if one is missing.

## Every endpoint

The typed methods cover the common resources. `call()` and `request()` reach
the rest of the 344-operation WebAPI 3.0 catalog:

```r
atlas$call("cohortdefinition.getCohortDefinitionRaw", id = 1)
atlas$request("GET", "/cohortdefinition/1/info")
```

## Documentation

* [Recipes](../docs/recipes.md) - task-oriented examples
* [API reference](../docs/reference.md) - every method, both languages
* [Migrating from ROhdsiWebApi](vignettes/migrating-from-rohdsiwebapi.Rmd)
* [HADES compliance](extras/HADES_COMPLIANCE.md)

## License

Apache License 2.0.
