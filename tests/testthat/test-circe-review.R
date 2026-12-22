test_that("Circe assessment forwards the exact review snapshot and decisions", {
  captured <- NULL
  local_mocked_bindings(
    acp_call_flow = function(client, flow_name, body) {
      captured <<- list(flow_name = flow_name, body = body)
      list(stage = "technical_validation_required", artifact_emission_authorized = FALSE)
    },
    .package = "slashOhdsiAcpClient"
  )
  snapshot <- jsonlite::fromJSON(
    '{"contract_version":"circe-review-1","canonicalization_version":"study-agent-json-1","scope":{},"concept_policies":{"sets":[]},"circe_expression":{"CensorWindow":{},"InclusionRules":[]}}',
    simplifyVector = FALSE
  )
  attestation <- list(list(decision = "scope", scope_digest = paste(rep("a", 64L), collapse = ""), explicitly_approved = TRUE))
  result <- acp_assess_circe_review(acp_client(check = FALSE), snapshot, attestation)
  expect_identical(captured$flow_name, "phenotype_make_computable")
  expect_identical(captured$body$contract_version, "circe-review-1")
  expect_identical(captured$body$action, "assess_review")
  expect_identical(captured$body$snapshot, snapshot)
  expect_identical(captured$body$attestations, attestation)
  expect_false(result$artifact_emission_authorized)
  json <- jsonlite::toJSON(captured$body, auto_unbox = TRUE, digits = 22)
  expect_match(as.character(json), '"CensorWindow":\\{\\}')
  expect_match(as.character(json), '"InclusionRules":\\[\\]')
  expect_match(as.character(json), '"attestations":\\[\\{')
})

test_that("Circe assessment does not turn invalid inputs into decisions", {
  client <- acp_client(check = FALSE)
  expect_error(acp_assess_circe_review(client, list()), "snapshot")
  expect_error(acp_assess_circe_review(client, list(scope = list()), list(decision = "scope")), "attestations")
})

test_that("draft and technical-check wrappers forward values without approving", {
  captured <- NULL
  local_mocked_bindings(acp_call_flow = function(client, flow_name, body) {
    captured <<- body
    list(status = "incomplete", artifact_emission_authorized = FALSE)
  }, .package = "slashOhdsiAcpClient")
  client <- acp_client(check = FALSE)
  scope <- list(age_gte_years = 18L, drug_free_days = 180L)
  policies <- list(sets = list(list(id = 0L, items = list())))
  draft <- acp_construct_circe_draft(client, scope, policies, list(), list(decision = "scope"), list(decision = "concept_policies"))
  expect_identical(captured$action, "construct_draft")
  expect_identical(captured$scope, scope)
  expect_identical(captured$concept_policies, policies)
  expect_false(draft$artifact_emission_authorized)
  snapshot <- list(scope = scope, concept_policies = policies, circe_expression = list())
  decisions <- list(list(decision = "scope", explicitly_approved = TRUE))
  check <- acp_check_circe_review(client, snapshot, decisions)
  expect_identical(captured$action, "technical_check")
  expect_identical(captured$snapshot, snapshot)
  expect_identical(captured$attestations, decisions)
  expect_false(check$artifact_emission_authorized)
})

test_that("scope, retrieval, and final wrappers forward only explicit decisions", {
  captured <- NULL
  local_mocked_bindings(acp_call_flow = function(client, flow_name, body) { captured <<- body; list(status = "fixture") }, .package = "slashOhdsiAcpClient")
  client <- acp_client(check = FALSE)
  scope <- list(drug_term = "Synthetic drug")
  ledger <- list(list(id = "index", source = "user"))
  acp_assess_circe_scope(client, scope, ledger)
  expect_identical(captured$action, "assess_scope")
  expect_identical(captured$requirements, ledger)
  approval <- list(decision = "scope", explicitly_approved = TRUE, scope_digest = paste(rep("a", 64L), collapse = ""))
  acp_retrieve_circe_candidates(client, scope, ledger, approval, 500L)
  expect_identical(captured$action, "retrieve_candidates")
  expect_identical(captured$scope_approval, approval)
  expect_identical(captured$candidate_limit, 500L)
  expect_error(acp_retrieve_circe_candidates(client, scope, ledger, approval, 501L), "candidate_limit")
  acp_approve_circe_expression(client, list(scope = scope), list(approval))
  expect_identical(captured$action, "approve_expression")
  expect_identical(captured$attestations, list(approval))
})

test_that("Circe capability request is a versioned read-only flow call", {
  captured <- NULL
  local_mocked_bindings(acp_call_flow = function(client, flow_name, body) { captured <<- body; list(status = "unavailable") }, .package = "slashOhdsiAcpClient")
  result <- acp_circe_capabilities(acp_client(check = FALSE))
  expect_identical(captured$contract_version, "circe-review-1")
  expect_identical(captured$action, "capabilities")
  expect_identical(result$status, "unavailable")
})
