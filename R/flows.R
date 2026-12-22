#' Call phenotype recommendation flow
#' @param client ACP client object
#' @param study_intent non-empty study intent string
#' @param top_k number of candidates to retrieve
#' @param max_results maximum recommendations to return
#' @param candidate_limit optional candidate limit forwarded to ACP
#' @return parsed ACP response
#' @export
acp_suggest_phenotypes <- function(client,
                                   study_intent,
                                   top_k = 20,
                                   max_results = 10,
                                   candidate_limit = NULL) {
  if (is.null(study_intent) || !nzchar(trimws(as.character(study_intent)))) {
    stop("Provide a non-empty study_intent.")
  }
  body <- list(
    study_intent = trimws(as.character(study_intent)),
    top_k = top_k,
    max_results = max_results
  )
  if (!is.null(candidate_limit)) body$candidate_limit <- candidate_limit
  acp_call_flow(client, "phenotype_recommendation", body)
}


#' Prepare a selected phenotype for review-gated conversion or composition
#' @param client ACP client object
#' @param phenotype_id selected stable phenotype identifier
#' @param recommendation_context optional audit context such as role and workflow type
#' @param check_vocabulary_database whether ACP should check deployed OMOP vocabularies
#' @return parsed ACP preparation package
#' @export
acp_phenotype_conversion_prepare <- function(client,
                                             phenotype_id,
                                             expected_domains = character(0),
                                             recommendation_context = list(),
                                             check_vocabulary_database = TRUE) {
  phenotype_id <- trimws(as.character(phenotype_id %||% ""))
  if (!nzchar(phenotype_id)) stop("Provide a non-empty phenotype_id.")
  if (!is.list(recommendation_context)) stop("recommendation_context must be a list.")
  if (!is.logical(check_vocabulary_database) || length(check_vocabulary_database) != 1L || is.na(check_vocabulary_database)) {
    stop("check_vocabulary_database must be TRUE or FALSE.")
  }
  expected_domains <- unique(trimws(as.character(expected_domains %||% character(0))))
  expected_domains <- expected_domains[nzchar(expected_domains)]
  acp_call_flow(client, "phenotype_conversion_prepare", list(
    phenotype_id = phenotype_id,
    recommendation_context = recommendation_context,
    check_vocabulary_database = isTRUE(check_vocabulary_database),
    expected_domains = as.list(expected_domains)
  ))
}

#' Call phenotype recommendation advice flow
#' @param client ACP client object
#' @param study_intent non-empty study intent string
#' @return parsed ACP response
#' @export
acp_phenotype_recommendation_advice <- function(client, study_intent) {
  if (is.null(study_intent) || !nzchar(trimws(as.character(study_intent)))) {
    stop("Provide a non-empty study_intent.")
  }
  acp_call_flow(client, "phenotype_recommendation_advice", list(study_intent = trimws(as.character(study_intent))))
}

#' Call phenotype improvements flow
#' @param client ACP client object
#' @param protocol_path local path to protocol markdown or text; the client reads and sends inline protocol_text
#' @param cohort_paths local cohort JSON paths; the client reads and sends inline cohorts
#' @return parsed ACP response
#' @export
acp_review_phenotypes <- function(client, protocol_path, cohort_paths) {
  cohort_paths <- as.character(cohort_paths %||% character(0))
  if (!length(cohort_paths)) stop("Provide at least one cohort path.")
  body <- list(
    protocol_text = .acp_read_text_file(protocol_path, label = "protocol_path"),
    cohorts = lapply(cohort_paths, function(path) .acp_load_cohort_from_path(path, label = "cohort_path"))
  )
  acp_call_flow(client, "phenotype_improvements", body)
}

#' Call cohort methods intent split flow
#' @param client ACP client object
#' @param study_intent non-empty study intent string
#' @return parsed ACP response
#' @export
acp_cohort_methods_intent_split <- function(client, study_intent) {
  if (is.null(study_intent) || !nzchar(trimws(as.character(study_intent)))) {
    stop("Provide a non-empty study_intent.")
  }
  acp_call_flow(client, "cohort_methods_intent_split", list(study_intent = trimws(as.character(study_intent))))
}

#' Call cohort methods specification recommendation flow
#' @param client ACP client object
#' @param study_intent protocol context string
#' @param analytic_settings_description free-text analytic settings description
#' @return parsed ACP response
#' @export
acp_suggest_cohort_method_specs <- function(client,
                                            study_intent,
                                            analytic_settings_description) {
  if (is.null(study_intent) || !nzchar(trimws(as.character(study_intent)))) {
    stop("Provide a non-empty study_intent.")
  }
  if (is.null(analytic_settings_description) || !nzchar(trimws(as.character(analytic_settings_description)))) {
    stop("Provide a non-empty analytic_settings_description.")
  }
  body <- list(
    study_intent = trimws(as.character(study_intent)),
    study_description = trimws(as.character(analytic_settings_description)),
    analytic_settings_description = trimws(as.character(analytic_settings_description))
  )
  acp_call_flow(client, "cohort_methods_specifications_recommendation", body)
}

# Flatten the structured dialogue context to the ACP flow payload.
.flatten_workflow_context_dialogue_payload <- function(stage_context, message) {
  if (!is.list(stage_context)) stop("stage_context must be a list.")
  if (is.null(message) || !nzchar(trimws(as.character(message)))) {
    stop("Provide a non-empty message.")
  }

  dialogue <- stage_context$dialogue %||% list()
  current_context <- stage_context$legacy_context %||% list()
  if (!is.list(current_context)) current_context <- list()

  current_context$contract_version <- current_context$contract_version %||% stage_context$contract_version %||% NULL
  current_context$step_label <- current_context$step_label %||% stage_context$step_label %||% NULL
  current_context$entities <- current_context$entities %||% stage_context$entities %||% list()
  current_context$available_artifacts <- current_context$available_artifacts %||% stage_context$available_artifacts %||% list()
  current_context$prior_questions <- current_context$prior_questions %||% dialogue$prior_questions %||% list()
  current_context$prior_answers <- current_context$prior_answers %||% dialogue$prior_answers %||% list()
  current_context$constraints <- current_context$constraints %||% stage_context$constraints %||% list()

  # ACP context-contract v1 categories. Keep the established flat fields above
  # during migration so existing shells and constrained deployments remain compatible.
  current_context$context_contract_version <- current_context$context_contract_version %||% "1"
  current_context$workflow <- current_context$workflow %||% list(
    workflow_type = stage_context$workflow_type %||% "",
    current_step = stage_context$current_step %||% "",
    step_label = stage_context$step_label %||% ""
  )
  current_context$artifacts <- current_context$artifacts %||% current_context$available_artifacts
  current_context$dialogue_summary <- current_context$dialogue_summary %||% list(
    prior_questions = current_context$prior_questions,
    prior_answers = current_context$prior_answers
  )

  current_role <- current_context$active_role %||% (stage_context$entities %||% list())$active_role %||% ""

  list(
    user_prompt = trimws(as.character(message)),
    study_intent = trimws(as.character(stage_context$user_goal %||% "")),
    workflow_type = trimws(as.character(stage_context$workflow_type %||% "")),
    current_step = trimws(as.character(stage_context$current_step %||% "")),
    current_role = trimws(as.character(current_role)),
    current_context = .normalize_acp_body(current_context)
  )
}

#' Call workflow context dialogue flow
#' @param client ACP client object
#' @param stage_context workflow-stage context object
#' @param message latest user message
#' @return parsed ACP response
#' @export
acp_workflow_context_dialogue <- function(client, stage_context, message) {
  body <- .flatten_workflow_context_dialogue_payload(stage_context = stage_context, message = message)
  acp_call_flow(client, "workflow_context_dialogue", body)
}

#' Call keeper concept set generation flow
#' @param client ACP client object
#' @param phenotype phenotype label
#' @param domain_keys optional character vector of domain keys
#' @param vocab_search_provider optional vocabulary search provider override
#' @param phoebe_provider optional related-concepts provider override
#' @param candidate_limit candidate limit
#' @param min_record_count optional minimum record count filter
#' @param include_diagnostics whether to request diagnostics
#' @return parsed ACP response
#' @export
acp_keeper_concept_sets_generate <- function(client,
                                             phenotype,
                                             domain_keys = NULL,
                                             vocab_search_provider = NULL,
                                             phoebe_provider = NULL,
                                             candidate_limit = 5,
                                             min_record_count = NULL,
                                             include_diagnostics = TRUE) {
  if (is.null(phenotype) || !nzchar(trimws(as.character(phenotype)))) {
    stop("Provide a non-empty phenotype.")
  }
  domain_keys <- as.character(domain_keys %||% character(0))
  body <- list(
    phenotype = trimws(as.character(phenotype)),
    candidate_limit = candidate_limit,
    include_diagnostics = isTRUE(include_diagnostics)
  )
  if (length(domain_keys)) body$domain_keys <- as.list(domain_keys)
  if (!is.null(vocab_search_provider) && nzchar(trimws(as.character(vocab_search_provider)))) {
    body$vocab_search_provider <- trimws(as.character(vocab_search_provider))
  }
  if (!is.null(phoebe_provider) && nzchar(trimws(as.character(phoebe_provider)))) {
    body$phoebe_provider <- trimws(as.character(phoebe_provider))
  }
  if (!is.null(min_record_count)) body$min_record_count <- as.numeric(min_record_count)
  acp_call_flow(client, "keeper_concept_sets_generate", body)
}

.acp_minimize_keeper_row <- function(keeper_row) {
  if (!is.list(keeper_row) || !length(keeper_row)) return(list())
  allowed_keys <- c(
    "age", "gender", "sex", "visitContext", "visits", "presentation",
    "priorDisease", "symptoms", "comorbidities", "priorDrugs", "priorTreatmentProcedures",
    "diagnosticProcedures", "measurements", "alternativeDiagnosis", "alternativeDiagnoses",
    "afterDisease", "postDisease", "afterDrugs", "postDrugs",
    "afterTreatmentProcedures", "postTreatmentProcedures", "death"
  )
  out <- keeper_row[intersect(names(keeper_row), allowed_keys)]
  out[vapply(out, is.null, logical(1))] <- NULL
  out
}

.acp_minimize_keeper_concept_sets <- function(keeper_concept_sets) {
  if (!is.list(keeper_concept_sets) || !length(keeper_concept_sets)) return(list())
  lapply(keeper_concept_sets, function(item) {
    if (!is.list(item)) return(item)
    Filter(
      Negate(is.null),
      list(
        conceptId = item$conceptId %||% item$concept_id %||% NULL,
        conceptName = item$conceptName %||% item$concept_name %||% NULL,
        vocabularyId = item$vocabularyId %||% item$vocabulary_id %||% NULL,
        domainId = item$domainId %||% item$domain_id %||% NULL,
        conceptClassId = item$conceptClassId %||% item$concept_class_id %||% NULL,
        conceptSetName = item$conceptSetName %||% item$concept_set_name %||% NULL,
        target = item$target %||% NULL
      )
    )
  })
}

#' Call keeper profile generation flow
#' @param client ACP client object
#' @param cohort_database_schema cohort results schema
#' @param cohort_table cohort table name
#' @param cohort_definition_id cohort definition ID to sample from
#' @param cdm_database_schema CDM schema
#' @param keeper_concept_sets list of normalized Keeper concept-set rows
#' @param keeper_concept_sets_path optional local path to a JSON artifact containing concept_sets; the client loads it before calling ACP
#' @param sample_size requested sample size
#' @param person_ids optional character vector of person IDs to restrict to
#' @param phenotype_name optional phenotype label for output metadata
#' @param use_descendants whether to expand descendant concepts
#' @param remove_pii whether to strip PII from generated rows
#' @return parsed ACP response
#' @export
acp_keeper_profiles_generate <- function(client,
                                         cohort_database_schema,
                                         cohort_table,
                                         cohort_definition_id,
                                         cdm_database_schema,
                                         keeper_concept_sets = NULL,
                                         keeper_concept_sets_path = NULL,
                                         sample_size = 20,
                                         person_ids = NULL,
                                         phenotype_name = NULL,
                                         use_descendants = TRUE,
                                         remove_pii = TRUE) {
  if (is.null(cohort_database_schema) || !nzchar(trimws(as.character(cohort_database_schema)))) {
    stop("Provide a non-empty cohort_database_schema.")
  }
  if (is.null(cohort_table) || !nzchar(trimws(as.character(cohort_table)))) {
    stop("Provide a non-empty cohort_table.")
  }
  if (is.null(cdm_database_schema) || !nzchar(trimws(as.character(cdm_database_schema)))) {
    stop("Provide a non-empty cdm_database_schema.")
  }
  cohort_definition_id <- suppressWarnings(as.integer(cohort_definition_id))
  if (is.na(cohort_definition_id)) stop("Provide a numeric cohort_definition_id.")
  person_ids <- as.character(person_ids %||% character(0))

  body <- list(
    cohort_database_schema = trimws(as.character(cohort_database_schema)),
    cohort_table = trimws(as.character(cohort_table)),
    cohort_definition_id = cohort_definition_id,
    cdm_database_schema = trimws(as.character(cdm_database_schema)),
    sample_size = as.integer(sample_size),
    person_ids = as.list(person_ids),
    use_descendants = isTRUE(use_descendants),
    remove_pii = isTRUE(remove_pii)
  )
  if (!is.null(keeper_concept_sets_path) && nzchar(trimws(as.character(keeper_concept_sets_path)))) {
    keeper_concept_sets <- .acp_load_keeper_concept_sets(keeper_concept_sets_path)
  }
  if (!is.list(keeper_concept_sets) || !length(keeper_concept_sets)) {
    stop("Provide a non-empty keeper_concept_sets list or keeper_concept_sets_path.")
  }
  body$keeper_concept_sets <- .acp_minimize_keeper_concept_sets(keeper_concept_sets)
  if (!is.null(phenotype_name) && nzchar(trimws(as.character(phenotype_name)))) {
    body$phenotype_name <- trimws(as.character(phenotype_name))
  }
  acp_call_flow(client, "keeper_profiles_generate", body)
}

#' Call phenotype validation review flow
#' @param client ACP client object
#' @param disease_name disease or phenotype name
#' @param keeper_row sanitized Keeper-style review row
#' @param keeper_row_path optional local path to a Keeper review artifact; the client loads and minimizes it before calling ACP
#' @param row_index optional 1-based row index when loading from keeper_row_path
#' @return parsed ACP response
#' @export
acp_phenotype_validation_review <- function(client,
                                            disease_name,
                                            keeper_row = NULL,
                                            keeper_row_path = NULL,
                                            row_index = NULL) {
  if (is.null(disease_name) || !nzchar(trimws(as.character(disease_name)))) {
    stop("Provide a non-empty disease_name.")
  }
  if ((is.null(keeper_row) || !length(keeper_row)) && (is.null(keeper_row_path) || !nzchar(trimws(as.character(keeper_row_path))))) {
    stop("Provide keeper_row or keeper_row_path.")
  }
  body <- list(disease_name = trimws(as.character(disease_name)))
  if (!is.null(keeper_row_path) && nzchar(trimws(as.character(keeper_row_path)))) {
    keeper_row <- .acp_load_keeper_row(keeper_row_path, row_index = row_index)
  }
  if (!is.list(keeper_row) || !length(keeper_row)) {
    stop("Provide keeper_row as a non-empty list.")
  }
  body$keeper_row <- .acp_minimize_keeper_row(keeper_row)
  acp_call_flow(client, "phenotype_validation_review", body)
}

#' Start or continue the review-gated phenotype make-computable flow
#' @param client ACP client object
#' @param narrative_statement user-supplied clinical cohort narrative
#' @param confirmed_scope whether the supplied scope has been explicitly confirmed
#' @param scope structured scope, or NULL while requesting clarification
#' @param concept_review_mode one of `required`, `propose`, or `provided_only`
#' @param concept_sets explicitly reviewed concept-set policies for emission
#' @param concept_build_mode optional concept-build mode
#' @param review_delivery requested review delivery mode
#' @param candidate_limit maximum vocabulary candidates per lane (1 through 500)
#' @param scope_draft request an advisory, unconfirmed scope draft
#' @param reviewed_requirements reviewed requirement ledger required with a confirmed scope
#' @param coverage_preflight return deterministic coverage without retrieving concepts
#' @return parsed ACP response
#' @export
acp_phenotype_make_computable <- function(client,
                                          narrative_statement,
                                          confirmed_scope = FALSE,
                                          scope = NULL,
                                          concept_review_mode = "required",
                                          concept_sets = list(),
                                          concept_build_mode = "search_only",
                                          review_delivery = "auto",
                                          candidate_limit = 20,
                                          scope_draft = FALSE,
                                          reviewed_requirements = list(),
                                          coverage_preflight = FALSE) {
  narrative_statement <- trimws(as.character(narrative_statement %||% ""))
  if (!nzchar(narrative_statement)) stop("Provide a non-empty narrative_statement.")
  if (!concept_review_mode %in% c("required", "propose", "provided_only")) {
    stop("concept_review_mode must be required, propose, or provided_only.")
  }
  candidate_limit <- suppressWarnings(as.integer(candidate_limit))
  if (is.na(candidate_limit) || candidate_limit < 1L || candidate_limit > 500L) {
    stop("candidate_limit must be an integer from 1 through 500.")
  }
  if (!is.list(reviewed_requirements)) stop("reviewed_requirements must be a list.")
  if (length(reviewed_requirements) > 50L) stop("reviewed_requirements may contain at most 50 records.")
  if (isTRUE(confirmed_scope) && !length(reviewed_requirements)) stop("reviewed_requirements is required when confirmed_scope is TRUE.")
  if (length(reviewed_requirements)) for (requirement in reviewed_requirements) {
    if (!is.list(requirement) || !all(c("id", "text", "kind") %in% names(requirement))) stop("Each reviewed requirement must include id, text, and kind.")
  }
  body <- list(
    narrative_statement = narrative_statement,
    confirmed_scope = isTRUE(confirmed_scope),
    concept_review_mode = concept_review_mode,
    concept_build_mode = concept_build_mode,
    review_delivery = review_delivery,
    candidate_limit = candidate_limit,
    concept_sets = concept_sets %||% list(),
    scope_draft = isTRUE(scope_draft),
    coverage_preflight = isTRUE(coverage_preflight)
  )
  if (length(reviewed_requirements)) body$reviewed_requirements <- reviewed_requirements
  if (!is.null(scope)) body$scope <- scope
  acp_call_flow(client, "phenotype_make_computable", body)
}

#' Assess a client-held Circe review snapshot
#'
#' Request the partial `circe-review-1` assessment from ACP. This does not
#' approve an expression or authorize artifact emission. Preserve the original
#' snapshot and explicit user attestations for replay. When reading JSON, use
#' `jsonlite::fromJSON(..., simplifyVector = FALSE)` to preserve arrays and
#' empty objects.
#' @param client ACP client object
#' @param snapshot Versioned scope, concept policy, and Circe expression object
#' @param attestations List of explicit user decision objects; empty initially
#' @return Parsed ACP assessment with independent review and validation statuses
#' @export
acp_assess_circe_review <- function(client, snapshot, attestations = list()) {
  .acp_circe_review_request(client, "assess_review", snapshot, attestations)
}

.acp_circe_review_request <- function(client, action, snapshot, attestations) {
  if (!is.list(snapshot) || is.null(names(snapshot))) {
    stop("snapshot must be a named list representing a JSON object.")
  }
  if (!is.list(attestations) || (!is.null(names(attestations)) && length(attestations))) {
    stop("attestations must be a list representing a JSON array.")
  }
  acp_call_flow(client, "phenotype_make_computable", list(
    contract_version = "circe-review-1",
    action = action,
    snapshot = snapshot,
    attestations = attestations
  ))
}

#' Assess concept policies for explicit human review
#' @param client ACP client object
#' @param scope Reviewed scope
#' @param requirements Reviewed requirements
#' @param scope_approval Explicit scope attestation
#' @param concept_policies Exact proposed policies
#' @return Policy review digests; no approval is implied
#' @export
acp_assess_circe_policy <- function(client, scope, requirements, scope_approval, concept_policies) {
  acp_call_flow(client, "phenotype_make_computable", list(contract_version = "circe-review-1", action = "assess_policy",
    scope = scope, requirements = requirements, scope_approval = scope_approval, concept_policies = concept_policies))
}

#' Construct an unapproved bounded Circe draft
#'
#' The server requires explicit scope and concept policy values. The result is
#' an unapproved draft and is not clinical or technical validation.
#' @param client ACP client object
#' @param scope Named list with all explicit supported scope decisions
#' @param concept_policies Named list containing the reviewed policy candidates
#' @param requirements Reviewed requirements
#' @param scope_approval Explicit scope attestation
#' @param policy_approval Explicit policy attestation
#' @return Parsed ACP draft response
#' @export
acp_construct_circe_draft <- function(client, scope, concept_policies, requirements, scope_approval, policy_approval) {
  if (!is.list(scope) || is.null(names(scope))) stop("scope must be a named JSON object.")
  if (!is.list(concept_policies) || is.null(names(concept_policies))) stop("concept_policies must be a named JSON object.")
  acp_call_flow(client, "phenotype_make_computable", list(
    contract_version = "circe-review-1", action = "construct_draft",
    scope = scope, concept_policies = concept_policies, requirements = requirements,
    scope_approval = scope_approval, policy_approval = policy_approval
  ))
}

#' Request fresh technical diagnostics for a Circe review
#'
#' Results remain incomplete until coverage and other service checks are
#' implemented. This function does not create approvals or authorize emission.
#' @param client ACP client object
#' @param snapshot Versioned scope, policy and Circe expression object
#' @param attestations List of explicit user decisions
#' @return Parsed ACP technical-check response
#' @export
acp_check_circe_review <- function(client, snapshot, attestations = list()) {
  .acp_circe_review_request(client, "technical_check", snapshot, attestations)
}

#' Assess an explicit scope before concept retrieval
#' @param client ACP client object
#' @param scope Named list of explicit scope decisions
#' @param requirements List of user-reviewed requirement records
#' @return Parsed scope assessment; no approval is implied
#' @export
acp_assess_circe_scope <- function(client, scope, requirements = list()) {
  if (!is.list(scope) || is.null(names(scope))) stop("scope must be a named JSON object.")
  if (!is.list(requirements) || (!is.null(names(requirements)) && length(requirements))) stop("requirements must be a JSON array.")
  acp_call_flow(client, "phenotype_make_computable", list(
    contract_version = "circe-review-1", action = "assess_scope", scope = scope, requirements = requirements
  ))
}

#' Retrieve candidate concepts for an explicitly approved scope
#' @param client ACP client object
#' @param scope Named list of explicit scope decisions
#' @param requirements List of user-reviewed requirement records
#' @param scope_approval Explicit scope attestation supplied by the user
#' @param candidate_limit Maximum candidates returned per lane, from 1 to 500
#' @return Parsed candidate lanes and truncation provenance
#' @export
acp_retrieve_circe_candidates <- function(client, scope, requirements, scope_approval, candidate_limit = 20L) {
  if (!is.list(scope) || is.null(names(scope))) stop("scope must be a named JSON object.")
  if (!is.list(requirements) || (!is.null(names(requirements)) && length(requirements))) stop("requirements must be a JSON array.")
  if (!is.list(scope_approval) || is.null(names(scope_approval))) stop("scope_approval must be an explicit attestation object.")
  if (!is.numeric(candidate_limit) || length(candidate_limit) != 1L || !is.finite(candidate_limit) || candidate_limit < 1L || candidate_limit > 500L || candidate_limit != as.integer(candidate_limit)) stop("candidate_limit must be an integer from 1 through 500.")
  acp_call_flow(client, "phenotype_make_computable", list(
    contract_version = "circe-review-1", action = "retrieve_candidates", scope = scope,
    requirements = requirements, scope_approval = scope_approval, candidate_limit = as.integer(candidate_limit)
  ))
}

#' Approve a technically checked Circe expression
#' @param client ACP client object
#' @param snapshot Versioned scope, requirement ledger, policies, and Circe expression
#' @param attestations Explicit scope, policy, and expression attestations
#' @return Parsed ACP response; clinical review and execution remain separate
#' @export
acp_approve_circe_expression <- function(client, snapshot, attestations) {
  .acp_circe_review_request(client, "approve_expression", snapshot, attestations)
}

#' Inspect the bounded Circe service capabilities
#' @param client ACP client object
#' @return Parsed tool inventory and version-compatibility status
#' @export
acp_circe_capabilities <- function(client) {
  acp_call_flow(client, "phenotype_make_computable", list(contract_version = "circe-review-1", action = "capabilities"))
}
