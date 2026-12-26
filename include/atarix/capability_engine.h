#ifndef ATARIX_CAPABILITY_ENGINE_H
#define ATARIX_CAPABILITY_ENGINE_H

#include <stddef.h>
#include <stdint.h>

#include "atarix/capability.h"
#include "atarix/discovery.h"
#include "atarix/rings.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef enum atarix_decision {
    ATARIX_DECISION_ALLOW = 0,
    ATARIX_DECISION_DENY = 1,
    ATARIX_DECISION_RESTRICT = 2,
    ATARIX_DECISION_RECOVERY_ONLY = 3
} atarix_decision_t;

typedef enum atarix_capability_reason {
    ATARIX_CAPABILITY_REASON_NONE = 0,
    ATARIX_CAPABILITY_REASON_TRUST = 1,
    ATARIX_CAPABILITY_REASON_RING = 2,
    ATARIX_CAPABILITY_REASON_NO_MATCH = 3,
    ATARIX_CAPABILITY_REASON_INVALID_CONTEXT = 4,
    ATARIX_CAPABILITY_REASON_INVALID_RECORD = 5,
    ATARIX_CAPABILITY_REASON_NEEDS_POLICY = 6
} atarix_capability_reason_t;

typedef struct atarix_capability_request {
    atarix_discovery_handle_t target_handle;
    uint32_t operation_id;
    atarix_ring_t requester_ring;
    atarix_trust_level_t trust_level;
    uint32_t request_flags;
} atarix_capability_request_t;

typedef struct atarix_capability_evaluation {
    atarix_decision_t decision;
    const atarix_capability_record_v1_t *matched_capability;
    uint32_t reason_code;
} atarix_capability_evaluation_t;

/*
 * Find the record that applies to a request and screen it.
 *
 * This is a candidate filter, not an authorization. The request carries no
 * owner, issuer, time or revocation state, so ALLOW means only that nothing
 * known here rules the record out. Before acting, pass the matched record to
 * atarix_policy_evaluate(), which makes the authority decision.
 */
int atarix_capability_evaluate(
    const atarix_capability_record_v1_t *capabilities,
    size_t capability_count,
    const atarix_capability_request_t *request,
    atarix_capability_evaluation_t *evaluation);

#ifdef __cplusplus
}
#endif

#endif /* ATARIX_CAPABILITY_ENGINE_H */
