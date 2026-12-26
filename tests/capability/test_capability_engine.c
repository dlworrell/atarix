/* SW05: the candidate filter fails closed and never allows what policy would refuse. */
#include <stdio.h>

#include "atarix/capability_engine.h"
#include "atarix/capability_policy.h"
#include "atarix/operations.h"

static atarix_capability_record_v1_t capability;
static atarix_capability_request_t request;

static void reset_case(void) {
    capability = (atarix_capability_record_v1_t){0};
    capability.capability_id = 7u;
    capability.operation_id = ATARIX_OPERATION_READ;
    capability.target_handle = atarix_discovery_make_handle(3u, 1u, 1u);
    capability.minimum_ring = ATARIX_RING_WIRE_KERNEL;
    capability.maximum_ring = ATARIX_RING_WIRE_APPLICATION;
    capability.flags = ATARIX_CAPABILITY_FLAG_READ_ALLOWED;
    capability.issuer_handle = atarix_discovery_make_handle(1u, 1u, 1u);
    capability.trust_requirement = ATARIX_TRUST_IDENTIFIED;

    request = (atarix_capability_request_t){0};
    request.target_handle = capability.target_handle;
    request.operation_id = ATARIX_OPERATION_READ;
    request.requester_ring = ATARIX_RING_SERVICE;
    request.trust_level = ATARIX_TRUST_TRUSTED;
}

static int expect(const char *name, atarix_decision_t expected) {
    atarix_capability_evaluation_t evaluation;

    if (atarix_capability_evaluate(&capability, 1u, &request, &evaluation) != 0 ||
        evaluation.decision != expected) {
        printf("%s: got decision %d expected %d\n", name, (int)evaluation.decision, (int)expected);
        return 1;
    }
    return 0;
}

/* Whatever the filter allows, policy allows for the same facts. */
static int compare_with_policy(void) {
    static const uint16_t rings[] = {0xFFFEu, 0xFFFFu, 0u, 1u, 2u, 3u, 4u, 9u};
    int failures = 0;
    int allowed = 0;
    size_t low;
    size_t high;
    int ring;
    int trust;
    unsigned int flags;

    for (low = 0; low < 8u; ++low)
    for (high = 0; high < 8u; ++high)
    for (ring = -4; ring <= 6; ++ring)
    for (trust = 0; trust <= 8; ++trust)
    for (flags = 0; flags < 1024u; flags += 32u) {
        atarix_capability_evaluation_t evaluation;
        atarix_policy_request_t policy;
        atarix_policy_result_t result;

        reset_case();
        capability.minimum_ring = rings[low];
        capability.maximum_ring = rings[high];
        capability.flags |= flags;
        request.requester_ring = (atarix_ring_t)ring;
        request.trust_level = (atarix_trust_level_t)trust;
        (void)atarix_capability_evaluate(&capability, 1u, &request, &evaluation);
        if (evaluation.decision != ATARIX_DECISION_ALLOW) {
            continue;
        }
        allowed++;

        policy = (atarix_policy_request_t){0};
        policy.caller_ring = request.requester_ring;
        policy.issuer_trust = request.trust_level;
        policy.owner_trust = request.trust_level;
        policy.target_handle = request.target_handle;
        policy.operation_id = request.operation_id;
        policy.capability = &capability;
        if (atarix_policy_evaluate(&policy, &result) != ATARIX_POLICY_STATUS_OK) {
            printf("filter allows what policy refuses: rings %04x-%04x ring %d trust %d flags %03x status %d\n",
                   (unsigned)rings[low], (unsigned)rings[high], ring, trust,
                   (unsigned)capability.flags, (int)result.status);
            if (++failures > 5) {
                return failures;
            }
        }
    }
    if (allowed == 0) {
        puts("the comparison never reached an allowed case");
        failures++;
    }
    return failures;
}

/* A record for the fabric ring is for that ring alone. */
static int fabric_ring_is_not_open_to_the_supervisor(void) {
    atarix_capability_evaluation_t evaluation;
    int failures = 0;

    reset_case();
    capability.minimum_ring = ATARIX_RING_WIRE_FABRIC;
    capability.maximum_ring = ATARIX_RING_WIRE_FABRIC;
    request.requester_ring = ATARIX_RING_SUPERVISOR;
    failures += expect("supervisor on a fabric record", ATARIX_DECISION_DENY);
    if (atarix_capability_evaluate(&capability, 1u, &request, &evaluation) != 0 ||
        evaluation.reason_code != ATARIX_CAPABILITY_REASON_RING) {
        puts("supervisor on a fabric record: the ring is not given as the reason");
        failures++;
    }

    request.requester_ring = ATARIX_RING_FABRIC;
    failures += expect("fabric on a fabric record", ATARIX_DECISION_ALLOW);
    return failures;
}

int main(void) {
    static const int bad_rings[] = {-100, -3, ATARIX_RING_QUARANTINE, 5, 99};
    static const int bad_trust[] = {0, 5, 6, 7, 8, 99};
    int failures = 0;
    size_t i;

    reset_case();
    failures += expect("valid candidate", ATARIX_DECISION_ALLOW);

    for (i = 0; i < sizeof(bad_rings) / sizeof(bad_rings[0]); ++i) {
        reset_case();
        request.requester_ring = (atarix_ring_t)bad_rings[i];
        failures += expect("ring without authority", ATARIX_DECISION_DENY);
    }
    for (i = 0; i < sizeof(bad_trust) / sizeof(bad_trust[0]); ++i) {
        reset_case();
        request.trust_level = (atarix_trust_level_t)bad_trust[i];
        failures += expect("unusable trust", ATARIX_DECISION_DENY);
    }

    reset_case();
    capability.trust_requirement = ATARIX_TRUST_PRIVILEGED;
    failures += expect("trust below the requirement", ATARIX_DECISION_RESTRICT);
    reset_case();
    capability.issuer_handle = 0u;
    failures += expect("invalid record", ATARIX_DECISION_DENY);
    reset_case();
    capability.flags = 0u;
    failures += expect("operation not granted", ATARIX_DECISION_DENY);
    reset_case();
    capability.flags |= ATARIX_CAPABILITY_FLAG_RECOVERY_ONLY;
    failures += expect("recovery only", ATARIX_DECISION_RECOVERY_ONLY);
    reset_case();
    capability.flags |= ATARIX_CAPABILITY_FLAG_TIME_LIMITED;
    failures += expect("expiry the filter cannot check", ATARIX_DECISION_RESTRICT);
    reset_case();
    capability.flags |= ATARIX_CAPABILITY_FLAG_REQUIRES_SUPERVISOR_APPROVAL;
    failures += expect("approval the filter cannot check", ATARIX_DECISION_RESTRICT);
    reset_case();
    request.target_handle++;
    failures += expect("no matching record", ATARIX_DECISION_DENY);

    failures += fabric_ring_is_not_open_to_the_supervisor();
    failures += compare_with_policy();
    return failures ? 1 : 0;
}
