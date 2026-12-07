# Copyright 2026 Observational Health Data Sciences and Informatics
#
# This file is part of OhdsiAtlasClient
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# CohortGenerator compatibility. CohortGenerator is a Suggests dependency: it
# is used here to prove the set this package builds is the set CohortGenerator
# defines, and nowhere in the package itself except the optional package writer.

test_that("cohort definition sets match the CohortGenerator contract", {
  testthat::skip_if_not_installed("CohortGenerator")
  withFakeWebApi({
    fakeWebApi$register("^/WebAPI/cohortdefinition/[0-9]+$", function(path, ...) {
      id <- as.integer(sub(".*/([0-9]+)$", "\\1", path))
      fakeWebApi$respond(200L, list(
        id = id,
        name = paste("Cohort", id),
        description = paste("Description", id),
        expression = jsonlite::toJSON(
          list(ConceptSets = list(), PrimaryCriteria = list()),
          auto_unbox = TRUE
        )
      ))
    })
    fakeWebApi$register("^/WebAPI/cohortdefinition/sql$", function(...) {
      fakeWebApi$respond(200L, list(
        templateSql = paste(
          "SELECT @target_cohort_id AS cohort_definition_id, person_id",
          "FROM @cdm_database_schema.PERSON;"
        )
      ))
    })
    atlas <- fakeClient(apiKey = "wa_1234567890abcdef_secret")

    cohortDefinitionSet <- getCohortDefinitionSetFromAtlas(
      atlas,
      cohortIds = c(1, 2),
      cdmDatabaseSchema = "cdm",
      vocabularyDatabaseSchema = "vocab",
      resultsDatabaseSchema = "results",
      targetDialect = "postgresql"
    )

    # Shaped like ROhdsiWebApi::exportCohortDefinitionSet().
    expect_true(all(
      c("atlasId", "cohortId", "cohortName", "json", "sql", "logicDescription", "generateStats") %in%
        names(cohortDefinitionSet)
    ))
    expect_equal(cohortDefinitionSet$atlasId, c(1L, 2L))
    expect_equal(cohortDefinitionSet$logicDescription, c("Description 1", "Description 2"))
    expect_type(cohortDefinitionSet$json, "character")
    expect_s3_class(cohortDefinitionSet, "data.frame")

    # Accepted by CohortGenerator without conversion.
    checked <- CohortGenerator::checkAndFixCohortDefinitionSetDataTypes(cohortDefinitionSet)
    expect_true(checked$dataTypesMatch)
    expect_equal(names(checked$x), names(cohortDefinitionSet))

    # Executable SQL: rendered and translated. CohortGenerator runs it as-is.
    for (sql in cohortDefinitionSet$sql) {
      expect_false(grepl("@", sql, fixed = TRUE))
      expect_match(sql, "cdm.PERSON", fixed = TRUE)
    }
    # Each cohort gets its own target_cohort_id.
    expect_match(cohortDefinitionSet$sql[2], "SELECT 2 AS cohort_definition_id", fixed = TRUE)

    # JSON is the ATLAS expression, pretty printed.
    parsed <- jsonlite::fromJSON(cohortDefinitionSet$json[1])
    expect_true("PrimaryCriteria" %in% names(parsed))
  })
})

test_that("cohort definition set SQL can be skipped and errors are informative", {
  withFakeWebApi({
    atlas <- fakeClient(apiKey = "wa_1234567890abcdef_secret")
    noSql <- getCohortDefinitionSetFromAtlas(atlas, cohortIds = 1, generateSql = FALSE)
    expect_true(all(is.na(noSql$sql)))

    expect_error(
      getCohortDefinitionSetFromAtlas(atlas, cohortIds = 1),
      class = "ohdsi_atlas_client_error"
    )
    expect_error(
      getCohortDefinitionSetFromAtlas(atlas, cohortIds = 999, cdmDatabaseSchema = "cdm"),
      "not found"
    )
    expect_error(
      getCohortDefinitionSetFromAtlas(list(), cohortIds = 1),
      class = "ohdsi_atlas_client_error"
    )
  })
})

test_that("a set can be written to and read back from a package layout", {
  testthat::skip_if_not_installed("CohortGenerator")
  withFakeWebApi({
    fakeWebApi$register("^/WebAPI/cohortdefinition/[0-9]+$", function(path, ...) {
      id <- as.integer(sub(".*/([0-9]+)$", "\\1", path))
      fakeWebApi$respond(200L, list(
        id = id,
        name = paste("Cohort", id),
        description = "",
        expression = jsonlite::toJSON(list(PrimaryCriteria = list()), auto_unbox = TRUE)
      ))
    })
    fakeWebApi$register("^/WebAPI/cohortdefinition/sql$", function(...) {
      fakeWebApi$respond(200L, list(
        templateSql = "SELECT @target_cohort_id FROM @cdm_database_schema.PERSON;"
      ))
    })
    atlas <- fakeClient(apiKey = "wa_1234567890abcdef_secret")

    cohortDefinitionSet <- getCohortDefinitionSetFromAtlas(
      atlas,
      cohortIds = c(1, 2),
      cdmDatabaseSchema = "cdm",
      targetDialect = "postgresql"
    )

    packageDirectory <- tempfile("MyStudyPackage-")
    dir.create(packageDirectory)
    on.exit(unlink(packageDirectory, recursive = TRUE), add = TRUE)

    expect_invisible(cohortDefinitionSetInPackage(cohortDefinitionSet, packageDirectory))

    expect_true(file.exists(file.path(packageDirectory, "inst", "settings", "CohortsToCreate.csv")))
    expect_true(file.exists(file.path(packageDirectory, "inst", "cohorts", "1.json")))
    expect_true(file.exists(file.path(packageDirectory, "inst", "cohorts", "2.json")))
    expect_true(file.exists(file.path(packageDirectory, "inst", "sql", "sql_server", "1.sql")))
    expect_true(file.exists(file.path(packageDirectory, "inst", "sql", "sql_server", "2.sql")))
    expect_true(file.exists(file.path(packageDirectory, "inst", "sql", "sql_server", "CreateCohortTable.sql")))
    expect_true(file.exists(file.path(packageDirectory, "R", "CreateCohorts.R")))

    sql <- readLines(file.path(packageDirectory, "inst", "sql", "sql_server", "2.sql"))
    expect_false(any(grepl("@cdm_database_schema", sql, fixed = TRUE)))

    createdR <- readLines(file.path(packageDirectory, "R", "CreateCohorts.R"))
    expect_true(any(grepl("createCohorts <- function", createdR)))
    expect_true(any(grepl("generateCohortSet", createdR)))

    # CohortGenerator reads the layout back unchanged.
    roundTripped <- CohortGenerator::getCohortDefinitionSet(
      settingsFileName = file.path(packageDirectory, "inst", "settings", "CohortsToCreate.csv"),
      jsonFolder = file.path(packageDirectory, "inst", "cohorts"),
      sqlFolder = file.path(packageDirectory, "inst", "sql", "sql_server"),
      verbose = FALSE
    )
    expect_equal(sort(roundTripped$cohortId), c(1, 2))
    expect_equal(
      sort(roundTripped$cohortName),
      c("Cohort 1", "Cohort 2")
    )
    expect_false(anyNA(roundTripped$json))
  })
})
