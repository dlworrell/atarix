/* SW03: rings and trust states outside the defined set never gain authority. */
#include <stdio.h>

#include "atarix/capability_policy.h"
#include "atarix/operations.h"

static atarix_capability_record_v1_t capability;
static atarix_policy_request_t request;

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

    request = (atarix_policy_request_t){0};
    request.caller_principal_id = 42u;
    request.owner_principal_id = 42u;
    request.issuer_principal_id = 1u;
    request.caller_ring = ATARIX_RING_SERVICE;
    request.issuer_trust = ATARIX_TRUST_TRUSTED;
    request.owner_trust = ATARIX_TRUST_TRUSTED;
    request.target_handle = capability.target_handle;
    request.operation_id = ATARIX_OPERATION_READ;
    request.capability = &capability;
}

static int expect(const char *name, int value, atarix_policy_status_t expected) {
    atarix_policy_result_t result;
    atarix_policy_status_t status = atarix_policy_evaluate(&request, &result);
    atarix_policy_decision_t decision = expected == ATARIX_POLICY_STATUS_OK
        ? ATARIX_POLICY_DECISION_ALLOW : ATARIX_POLICY_DECISION_DENY;

    if (status != expected || result.status != expected || result.decision != decision) {
        printf("%s %d: got status %d decision %d expected status %d decision %d\n",
               name, value, (int)status, (int)result.decision, (int)expected, (int)decision);
        return 1;
    }
    return 0;
}

int main(void) {
    static const int bad_rings[] = {-100, -3, 5, 99};
    static const int bad_trust[] = {-1, 0, 5, 6, 7, 8, 99};
    static const unsigned int bad_requirements[] = {5u, 6u, 7u, 8u, 0xFFFFFFFFu};
    int failures = 0;
    int ring;
    size_t i;

    /* Every ring inside the range is still allowed. */
    for (ring = ATARIX_RING_KERNEL; ring <= ATARIX_RING_APPLICATION; ++ring) {
        reset_case();
        request.caller_ring = (atarix_ring_t)ring;
        failures += expect("ring", ring, ATARIX_POLICY_STATUS_OK);
    }

    reset_case();
    request.caller_ring = ATARIX_RING_QUARANTINE;
    failures += expect("quarantine ring", 4, ATARIX_POLICY_STATUS_RING_DENIED);

    for (i = 0; i < sizeof(bad_rings) / sizeof(bad_rings[0]); ++i) {
        reset_case();
        request.caller_ring = (atarix_ring_t)bad_rings[i];
        failures += expect("invalid ring", bad_rings[i], ATARIX_POLICY_STATUS_RING_DENIED);
        if (atarix_ring_to_wire((atarix_ring_t)bad_rings[i]) != ATARIX_RING_WIRE_QUARANTINE) {
            printf("invalid ring %d does not encode as quarantine\n", bad_rings[i]);
            failures++;
        }
    }

    for (i = 0; i < sizeof(bad_trust) / sizeof(bad_trust[0]); ++i) {
        reset_case();
        request.issuer_trust = (atarix_trust_level_t)bad_trust[i];
        failures += expect("issuer trust", bad_trust[i], ATARIX_POLICY_STATUS_UNTRUSTED_ISSUER);
        reset_case();
        request.owner_trust = (atarix_trust_level_t)bad_trust[i];
        failures += expect("owner trust", bad_trust[i], ATARIX_POLICY_STATUS_UNTRUSTED_OWNER);
    }

    for (i = 0; i < sizeof(bad_requirements) / sizeof(bad_requirements[0]); ++i) {
        reset_case();
        capability.trust_requirement = bad_requirements[i];
        failures += expect("trust requirement", (int)bad_requirements[i],
                           ATARIX_POLICY_STATUS_INVALID_CAPABILITY);
    }

    return failures ? 1 : 0;
}
