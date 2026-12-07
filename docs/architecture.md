# Architecture

## Layers

```
                 +-------------------------------+
                 |  OhdsiAtlasClient / AtlasClient         |
                 |  URL, auth, resources, call   |
                 +---------------+---------------+
                                 |
        +------------------------+------------------------+
        |                                                 |
+-------v--------+                               +--------v--------+
|  Discovery     |                               |  HTTP transport |
|  /info         |                               |  X-API-KEY      |
|  version gate  |                               |  retries        |
|                |                               |  errors         |
+----------------+                               +-----------------+
                                 |
        +------------------------+------------------------+
        |                        |                        |
+-------v--------+      +--------v--------+      +--------v--------+
|  Resources     |      |  Config         |      |  Endpoint      |
|  sources       |      |  ~/.config/ohdsi|      |  catalog       |
|  concepts      |      |  database + cdm |      |  344 ops       |
|  concept sets  |      |  ${VAR} secrets |      |  call()        |
|  cohorts       |      +-----------------+      +----------------+
|  analyses      |
+----------------+
```

## Python layout

```
src/ohdsi_atlas_client/
  client.py          AtlasClient, login, resources, request/call
  discovery.py       URL candidates, /info, version gate
  credentials.py     keyring + 0600 JSON fallback
  http.py            httpx transport, retry policy, error mapping
  models.py          pydantic models for the typed resources
  config.py          database/CDM YAML, ${VAR} resolution, connection details
  endpoints.py       catalog loader + generic invoker
  circe.py           optional Circepy adapters and validation
  resources/         one module per resource group
  data/endpoints.json
  cli.py
```

## R layout

```
R/
  ohdsiAtlasClient-client.R        OhdsiAtlasClient R6 class, connectAtlas, login, request
  ohdsiAtlasClient-discovery.R     URL candidates, /info, version gate
  ohdsiAtlasClient-credentials.R   keyring + 0600 JSON fallback
  ohdsiAtlasClient-http.R          httr2 transport, retry policy, errors
  ohdsiAtlasClient-endpoints.R     catalog loader + generic invoker
  ohdsiAtlasClient-config.R        database/CDM YAML + connection details
  ohdsiAtlasClient-cohortset.R     cohortDefinitionSet for CohortGenerator
  ohdsiAtlasClient-resources.R     resource R6 classes
  ohdsiAtlasClient-utils.R         URL/version/hash helpers
inst/extdata/endpoints.json
tests/testthat/
vignettes/
```

## Error model

| Condition | Python | R |
|---|---|---|
| Invalid config | `ConfigurationError` | `ohdsi_atlas_client_configuration_error` |
| No WebAPI found | `DiscoveryError` | `ohdsi_atlas_client_discovery_error` |
| WebAPI < 3.0 | `UnsupportedVersionError` | `ohdsi_atlas_client_unsupported_version_error` |
| Bad key | `AuthenticationError` | `ohdsi_atlas_client_authentication_error` |
| No permission | `PermissionDeniedError` | `ohdsi_atlas_client_permission_error` |
| Missing resource | `NotFoundError` | `ohdsi_atlas_client_not_found_error` |
| Conflict | `ConflictError` | `ohdsi_atlas_client_conflict_error` |
| Server error | `ServerError` | `ohdsi_atlas_client_server_error` |

All HTTP errors expose the status, method, URL, and a safe server message.
Headers and credentials are never included in exception text.

## Retries

* Idempotent methods (`GET`, `HEAD`, `OPTIONS`, `PUT`, `DELETE`) retry up to
  three times on `429`, `500`, `502`, `503`, and `504`.
* `POST` and `PATCH` do not retry by default, to avoid duplicate asset
  creation. Python allows `idempotent=True` for a specific call.
* `Retry-After` is honoured up to 30 seconds; exponential backoff is capped.
* TLS verification is always on in R; Python exposes `verify=False` only for
  local development.

## Serialisation

* Python sends pydantic models with `by_alias=True, exclude_none=True`.
* R sends lists with `auto_unbox = TRUE, null = "null"`; JSON arrays that must
  stay arrays (concept ID lists) are wrapped with `I()`.
* Cohort expressions returned by WebAPI as strings are parsed into objects;
  the raw string is kept in `rawExpression` on the Python model.
* Concept set creation is two-step on the server; `create`/`update` hide it.

## Testing

* Python: pytest unit tests (no network) + `-m integration` against a live
  deployment. `httpx.MockTransport` covers discovery and HTTP errors.
* R: testthat unit tests (no network) + opt-in live tests. R CMD check runs
  offline and passes with `_R_CHECK_FORCE_SUGGESTS_=false` when the optional
  `keyring` package is unavailable.
* The endpoint catalog is checked in both packages and compared in
  `scripts/sync_endpoints.py` and CI.

## Versioning

Both packages use semantic versioning. The major version tracks breaking API
changes, not the ATLAS version. The supported WebAPI range is expressed in the
discovery gate (`>= 3.0.0`) and documented in the README.

## Design decisions

* **No generated client from OpenAPI.** WebAPI 3.0 does not expose an OpenAPI
  document on the reference deployment; the endpoint catalog is generated from
  the Spring annotations and reviewed against a live server.
* **Dicts/lists at the boundary.** Python models are convenient but the client
  accepts plain dicts everywhere and never requires Circepy. R returns lists so
  unknown fields survive.
* **No hidden global state.** Credentials live on the client instance and in
  the credential store; there is no package-global token environment.
* **API keys only.** The clients do not implement password, JWT, OAuth, or
  browser login. A key is supplied by the caller or loaded from the credential
  store; `login()` only validates and stores that key.
* **No bespoke cohort-set format.** WebAPI has no set resource. Rather than
  invent one, the R client returns the `cohortDefinitionSet` data frame that
  CohortGenerator defines, so rendering, checksums, and generation stay in
  CohortGenerator. Python has no equivalent.
