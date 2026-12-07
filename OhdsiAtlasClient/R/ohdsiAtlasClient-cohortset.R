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

# Cohort definition sets.
#
# The format belongs to CohortGenerator. This package only fetches the pieces
# from ATLAS and lays them out the way CohortGenerator reads them, so the result
# can be handed to CohortGenerator::generateCohortSet() without conversion.
# `CohortGenerator` is a Suggests dependency and is used only by
# `cohortDefinitionSetInPackage()` and the tests: nothing here needs it to
# produce a set.

#' Get a cohort definition set from ATLAS
#'
#' Returns a `cohortDefinitionSet` data frame ready for
#' `CohortGenerator::generateCohortSet()`: one row per cohort, with the ATLAS
#' ID, the cohort JSON, the SQL rendered for your database, and the cohort
#' description.
#'
#' The columns are the ones `ROhdsiWebApi::exportCohortDefinitionSet()` used
#' (`atlasId`, `cohortId`, `cohortName`, `json`, `sql`, `logicDescription`)
#' plus `generateStats`, and are added to the `cohortDefinitionSet` class that
#' CohortGenerator defines.
#'
#' ATLAS returns cohort SQL as a *template* containing `@cdm_database_schema`
#' and similar placeholders, and CohortGenerator executes that column
#' unchanged. An unrendered template produces an empty cohort without any
#' error, so this function always renders the SQL and refuses to run without a
#' CDM schema unless you ask it to skip SQL.
#'
#' @param client An [OhdsiAtlasClient] client from [connectAtlas()].
#' @param cohortIds Cohort definition IDs. Defaults to every cohort the client
#'   can read.
#' @param cdmDatabaseSchema Schema holding the CDM tables. Required when
#'   `generateSql = TRUE`.
#' @param vocabularyDatabaseSchema Vocabulary schema; defaults to
#'   `cdmDatabaseSchema`.
#' @param resultsDatabaseSchema Schema CohortGenerator writes the cohort table
#'   to; defaults to `cdmDatabaseSchema`.
#' @param targetDialect `DatabaseConnector` dialect, for example
#'   `"postgresql"`. When `NULL` the SQL is rendered but not translated.
#' @param generateStats Emit cohort statistics statements (`TRUE`/`FALSE`).
#'   Defaults to `FALSE`.
#' @param generateSql Render the SQL column (`TRUE`, the default). When
#'   `FALSE` the column is `NA`; CohortGenerator cannot run that set.
#' @return A data frame of class `cohortDefinitionSet` with columns
#'   `atlasId`, `cohortId`, `cohortName`, `json`, `sql`, `logicDescription`,
#'   `generateStats`.
#' @family cohort definition sets
#' @export
#' @examples
#' \dontrun{
#' atlas <- connectAtlas("https://atlas.example.org", apiKey = Sys.getenv("ATLAS_API_KEY"))
#' cohortDefinitionSet <- getCohortDefinitionSetFromAtlas(
#'   atlas,
#'   cohortIds = c(1, 2),
#'   cdmDatabaseSchema = "cdm",
#'   vocabularyDatabaseSchema = "vocab",
#'   resultsDatabaseSchema = "results",
#'   targetDialect = "postgresql"
#' )
#'
#' CohortGenerator::generateCohortSet(
#'   connectionDetails = connectionDetails,
#'   cdmDatabaseSchema = "cdm",
#'   cohortDatabaseSchema = "results",
#'   cohortTableNames = CohortGenerator::getCohortTableNames("cohort"),
#'   cohortDefinitionSet = cohortDefinitionSet
#' )
#' }
getCohortDefinitionSetFromAtlas <- function(client,
                                            cohortIds = NULL,
                                            cdmDatabaseSchema = NULL,
                                            vocabularyDatabaseSchema = NULL,
                                            resultsDatabaseSchema = NULL,
                                            targetDialect = NULL,
                                            generateStats = FALSE,
                                            generateSql = TRUE) {
  if (!inherits(client, "OhdsiAtlasClient")) {
    abort(
      "`client` must be an OhdsiAtlasClient object from connectAtlas().",
      class = "ohdsi_atlas_client_error"
    )
  }
  checkmate::assertLogical(generateSql, len = 1)
  checkmate::assertLogical(generateStats, len = 1)
  if (isTRUE(generateSql)) {
    if (!requireNamespace("SqlRender", quietly = TRUE)) {
      abort(
        paste(
          "Rendering cohort SQL requires 'SqlRender'.",
          "Install it with install.packages(\"SqlRender\"),",
          "or pass generateSql = FALSE to get JSON only."
        ),
        class = "ohdsi_atlas_client_error"
      )
    }
    if (is.null(cdmDatabaseSchema)) {
      abort(
        paste(
          "Set cdmDatabaseSchema so the cohort SQL is rendered for your database.",
          "CohortGenerator executes the sql column as given, so an unrendered",
          "template would silently generate an empty cohort."
        ),
        class = "ohdsi_atlas_client_error"
      )
    }
  }

  available <- client$cohorts$list()
  if (length(available) == 0) {
    abort(
      "No cohort definitions are visible to this client.",
      class = "ohdsi_atlas_client_error"
    )
  }
  known <- vapply(available, function(cohort) as.integer(cohort$id), integer(1))

  if (is.null(cohortIds)) {
    cohortIds <- known
  }
  cohortIds <- unique(as.integer(cohortIds))
  missing <- setdiff(cohortIds, known)
  if (length(missing) > 0) {
    abort(
      paste0(
        "Cohort definition(s) not found: ", paste(missing, collapse = ", "),
        ". Available: ", paste(known, collapse = ", "), "."
      ),
      class = "ohdsi_atlas_client_error"
    )
  }

  rows <- lapply(cohortIds, function(cohortId) {
    raw <- client$cohorts$raw(cohortId)
    sql <- NA_character_
    if (isTRUE(generateSql)) {
      expression <- client$cohorts$expression(cohortId)
      template <- client$cohorts$sql(expression, generateStats = isTRUE(generateStats))
      rendered <- SqlRender::render(
        sql = template,
        cdm_database_schema = cdmDatabaseSchema,
        vocabulary_database_schema = vocabularyDatabaseSchema %||% cdmDatabaseSchema,
        target_database_schema = resultsDatabaseSchema %||% cdmDatabaseSchema,
        target_cohort_table = "cohort",
        target_cohort_id = as.integer(cohortId),
        warnOnMissingParameters = FALSE
      )
      sql <- if (is.null(targetDialect)) rendered else
        SqlRender::translate(sql = rendered, targetDialect = targetDialect)
    }
    data.frame(
      atlasId = as.integer(cohortId),
      cohortId = as.integer(cohortId),
      cohortName = as.character(raw$name %||% paste0("Cohort ", cohortId)),
      json = as.character(ohdsiAtlasClientCohortJson(raw)),
      sql = as.character(sql),
      logicDescription = as.character(raw$description %||% NA),
      generateStats = isTRUE(generateStats),
      stringsAsFactors = FALSE
    )
  })

  cohortDefinitionSet <- do.call(rbind, rows)
  rownames(cohortDefinitionSet) <- NULL
  class(cohortDefinitionSet) <- c("cohortDefinitionSet", "data.frame")
  cohortDefinitionSet
}

#' Write a cohort definition set into an R package
#'
#' Creates the files `CohortGenerator::getCohortDefinitionSet()` reads from a
#' package, the same layout
#' `ROhdsiWebApi::insertCohortDefinitionSetInPackage()` produced:
#'
#' ```text
#' <package>/inst/settings/CohortsToCreate.csv
#' <package>/inst/cohorts/<cohortId>.json
#' <package>/inst/sql/sql_server/<cohortId>.sql
#' ```
#'
#' With `insertTableSql = TRUE` it also writes the SQL that creates the cohort
#' table (and the statistics tables when `generateStats = TRUE`). With
#' `insertCohortCreationR = TRUE` it writes `R/CreateCohorts.R` with a
#' `createCohorts()` function that generates every cohort through
#' CohortGenerator.
#'
#' The cohort SQL is written as-is. [getCohortDefinitionSetFromAtlas()] already
#' rendered it for your schemas, so the files hold executable SQL rather than
#' `@cdm_database_schema` templates.
#'
#' Requires the `CohortGenerator` package (a Suggests dependency). Existing
#' files are overwritten.
#'
#' @param cohortDefinitionSet A set from [getCohortDefinitionSetFromAtlas()]
#'   built with `generateSql = TRUE`.
#' @param packageDirectory Root of the R package to write into.
#' @param settingsFileName Settings CSV, relative to `packageDirectory`.
#' @param jsonFolder Folder for the cohort JSON, relative to
#'   `packageDirectory`.
#' @param sqlFolder Folder for the SQL, relative to `packageDirectory`.
#' @param rFileName File for `createCohorts()`, relative to `packageDirectory`.
#' @param insertTableSql Write SQL that creates the cohort tables.
#' @param insertCohortCreationR Write `R/CreateCohorts.R`.
#' @param cohortTableName Cohort table name used in the generated `createCohorts()`.
#' @return `cohortDefinitionSet`, invisibly.
#' @family cohort definition sets
#' @export
#' @examples
#' \dontrun{
#' cohortDefinitionSet <- getCohortDefinitionSetFromAtlas(
#'   atlas, cohortIds = c(1, 2), cdmDatabaseSchema = "cdm", targetDialect = "postgresql"
#' )
#' cohortDefinitionSetInPackage(cohortDefinitionSet, packageDirectory = "MyStudyPackage")
#' }
cohortDefinitionSetInPackage <- function(cohortDefinitionSet,
                                         packageDirectory = ".",
                                         settingsFileName = "inst/settings/CohortsToCreate.csv",
                                         jsonFolder = "inst/cohorts",
                                         sqlFolder = "inst/sql/sql_server",
                                         rFileName = "R/CreateCohorts.R",
                                         insertTableSql = TRUE,
                                         insertCohortCreationR = TRUE,
                                         cohortTableName = "cohort") {
  if (!requireNamespace("CohortGenerator", quietly = TRUE)) {
    abort(
      "Writing a cohort definition set into a package requires 'CohortGenerator'.",
      class = "ohdsi_atlas_client_error"
    )
  }
  checkmate::assertDataFrame(cohortDefinitionSet, min.rows = 1)
  required <- c("cohortId", "cohortName", "json", "sql")
  missingColumns <- setdiff(required, names(cohortDefinitionSet))
  if (length(missingColumns) > 0) {
    abort(
      paste0(
        "cohortDefinitionSet is missing column(s): ",
        paste(missingColumns, collapse = ", "),
        ". Build it with getCohortDefinitionSetFromAtlas()."
      ),
      class = "ohdsi_atlas_client_error"
    )
  }
  if (anyNA(cohortDefinitionSet$sql)) {
    abort(
      "cohortDefinitionSet has no SQL. Build it with generateSql = TRUE.",
      class = "ohdsi_atlas_client_error"
    )
  }
  checkmate::assertString(packageDirectory, min.chars = 1)
  if (!dir.exists(packageDirectory)) {
    dir.create(packageDirectory, recursive = TRUE, showWarnings = FALSE)
  }

  # Settings CSV holds everything except the file data (json, sql).
  settingsPath <- file.path(packageDirectory, settingsFileName)
  dir.create(dirname(settingsPath), recursive = TRUE, showWarnings = FALSE)
  settings <- cohortDefinitionSet[, setdiff(names(cohortDefinitionSet), c("json", "sql")), drop = FALSE]
  utils::write.csv(settings, file = settingsPath, row.names = FALSE)

  cohortJsonFolder <- file.path(packageDirectory, jsonFolder)
  cohortSqlFolder <- file.path(packageDirectory, sqlFolder)
  dir.create(cohortJsonFolder, recursive = TRUE, showWarnings = FALSE)
  dir.create(cohortSqlFolder, recursive = TRUE, showWarnings = FALSE)
  for (row in seq_len(nrow(cohortDefinitionSet))) {
    root <- as.character(cohortDefinitionSet$cohortId[row])
    writeLines(cohortDefinitionSet$json[row], con = file.path(cohortJsonFolder, paste0(root, ".json")), useBytes = TRUE)
    writeLines(cohortDefinitionSet$sql[row], con = file.path(cohortSqlFolder, paste0(root, ".sql")), useBytes = TRUE)
  }

  if (isTRUE(insertTableSql)) {
    tableNames <- CohortGenerator::getCohortTableNames(cohortTable = cohortTableName)
    ddl <- c(
      "-- Cohort table",
      SqlRender::render(
        "CREATE TABLE @cohort_database_schema.@cohort_table (cohort_definition_id int NOT NULL, subject_id bigint NOT NULL, cohort_start_date date NOT NULL, cohort_end_date date NOT NULL);",
        cohort_database_schema = "@cohort_database_schema",
        cohort_table = tableNames$cohortTable,
        warnOnMissingParameters = FALSE
      ),
      if (isTRUE(any(as.logical(cohortDefinitionSet$generateStats)))) {
        c(
          "",
          "-- Cohort statistics tables",
          .ohdsiAtlasClientCreateCohortTable(template = "CREATE TABLE @cohort_database_schema.@cohort_inclusion (cohort_definition_id int NOT NULL, rule_sequence int NOT NULL, name varchar(255) NULL, description varchar(1000) NULL);", tableNames = tableNames),
          .ohdsiAtlasClientCreateCohortTable(template = "CREATE TABLE @cohort_database_schema.@cohort_inclusion_result (cohort_definition_id int NOT NULL, mode_id int NOT NULL, inclusion_rule_mask bigint NOT NULL, person_count bigint NOT NULL);", tableNames = tableNames),
          .ohdsiAtlasClientCreateCohortTable(template = "CREATE TABLE @cohort_database_schema.@cohort_inclusion_stats (cohort_definition_id int NOT NULL, rule_sequence int NOT NULL, mode_id int NOT NULL, person_count bigint NOT NULL, gain_count bigint NOT NULL, person_total bigint NOT NULL);", tableNames = tableNames),
          .ohdsiAtlasClientCreateCohortTable(template = "CREATE TABLE @cohort_database_schema.@cohort_summary_stats (cohort_definition_id int NOT NULL, mode_id int NOT NULL, base_count bigint NOT NULL, final_count bigint NOT NULL);", tableNames)
        )
      }
    )
    writeLines(ddl, con = file.path(cohortSqlFolder, "CreateCohortTable.sql"), useBytes = TRUE)
  }

  if (isTRUE(insertCohortCreationR)) {
    rPath <- file.path(packageDirectory, rFileName)
    dir.create(dirname(rPath), recursive = TRUE, showWarnings = FALSE)
    createCohorts <- c(
      "#' Generate the cohorts in the database",
      "#'",
      "#' @param connectionDetails A DatabaseConnector connection details object",
      "#' @param cdmDatabaseSchema Schema that holds the CDM",
      "#' @param cohortDatabaseSchema Schema to write the cohort table to",
      paste0("#' @param cohortTable Cohort table name (default \"", cohortTableName, "\")"),
      "#' @export",
      "createCohorts <- function(connectionDetails,",
      "                        cdmDatabaseSchema,",
      "                        cohortDatabaseSchema,",
      paste0('                        cohortTable = "', cohortTableName, '") {'),
      "  cohortDefinitionSet <- CohortGenerator::getCohortDefinitionSet(",
      '    settingsFileName = "settings/CohortsToCreate.csv",',
      '    jsonFolder = "cohorts",',
      '    sqlFolder = "sql",',
      "    packageName = utils::packageName(),",
      "    verbose = TRUE",
      "  )",
      "  CohortGenerator::generateCohortSet(",
      "    connectionDetails = connectionDetails,",
      "    cdmDatabaseSchema = cdmDatabaseSchema,",
      "    cohortDatabaseSchema = cohortDatabaseSchema,",
      "    cohortTableNames = CohortGenerator::getCohortTableNames(cohortTable = cohortTable),",
      "    cohortDefinitionSet = cohortDefinitionSet",
      "  )",
      "}"
    )
    writeLines(createCohorts, con = rPath, useBytes = TRUE)
  }

  invisible(cohortDefinitionSet)
}

# One table's DDL, with the names from CohortGenerator::getCohortTableNames()
# substituted for the placeholder that table uses.
.ohdsiAtlasClientCreateCohortTable <- function(template, tableNames) {
  values <- list(
    cohort_database_schema = "@cohort_database_schema",
    cohort_inclusion = tableNames$cohortInclusionTable,
    cohort_inclusion_result = tableNames$cohortInclusionResultTable,
    cohort_inclusion_stats = tableNames$cohortInclusionStatsTable,
    cohort_summary_stats = tableNames$cohortSummaryStatsTable
  )
  do.call(SqlRender::render, c(list(sql = template), values, list(warnOnMissingParameters = FALSE)))
}

ohdsiAtlasClientCohortJson <- function(raw) {
  expression <- raw$expression
  if (is.character(expression) && length(expression) == 1) {
    parsed <- tryCatch(
      jsonlite::fromJSON(expression, simplifyVector = FALSE),
      error = function(error) expression
    )
    return(jsonlite::toJSON(
      parsed,
      auto_unbox = TRUE, null = "null", digits = NA, pretty = TRUE
    ))
  }
  jsonlite::toJSON(expression, auto_unbox = TRUE, null = "null", digits = NA, pretty = TRUE)
}
