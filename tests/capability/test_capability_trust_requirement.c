/* SW03: issuer and owner must both reach the record's trust requirement. */
#include <stdio.h>

#include "atarix/capability_policy.h"
#include "atarix/operations.h"

int main(void) {
    atarix_capability_record_v1_t capability;
    atarix_policy_request_t request;
    atarix_policy_result_t result;
    int failures = 0;
    int required;
    int issuer;
    int owner;

    capability = (atarix_capability_record_v1_t){0};
    capability.capability_id = 7u;
    capability.operation_id = ATARIX_OPERATION_READ;
    capability.target_handle = atarix_discovery_make_handle(3u, 1u, 1u);
    capability.minimum_ring = ATARIX_RING_WIRE_KERNEL;
    capability.maximum_ring = ATARIX_RING_WIRE_APPLICATION;
    capability.flags = ATARIX_CAPABILITY_FLAG_READ_ALLOWED;
    capability.issuer_handle = atarix_discovery_make_handle(1u, 1u, 1u);

    request = (atarix_policy_request_t){0};
    request.caller_principal_id = 42u;
    request.owner_principal_id = 42u;
    request.issuer_principal_id = 1u;
    request.caller_ring = ATARIX_RING_SERVICE;
    request.target_handle = capability.target_handle;
    request.operation_id = ATARIX_OPERATION_READ;
    request.capability = &capability;

    for (required = ATARIX_TRUST_UNTRUSTED; required <= ATARIX_TRUST_PRIVILEGED; ++required) {
        for (issuer = ATARIX_TRUST_IDENTIFIED; issuer <= ATARIX_TRUST_PRIVILEGED; ++issuer) {
            for (owner = ATARIX_TRUST_IDENTIFIED; owner <= ATARIX_TRUST_PRIVILEGED; ++owner) {
                atarix_policy_status_t expected = ATARIX_POLICY_STATUS_OK;

                if (issuer < required) {
                    expected = ATARIX_POLICY_STATUS_UNTRUSTED_ISSUER;
                } else if (owner < required) {
                    expected = ATARIX_POLICY_STATUS_UNTRUSTED_OWNER;
                }

                capability.trust_requirement = (uint32_t)required;
                request.issuer_trust = (atarix_trust_level_t)issuer;
                request.owner_trust = (atarix_trust_level_t)owner;
                if (atarix_policy_evaluate(&request, &result) != expected ||
                    (result.decision == ATARIX_POLICY_DECISION_ALLOW) !=
                        (expected == ATARIX_POLICY_STATUS_OK)) {
                    printf("required %d issuer %d owner %d: got status %d decision %d expected %d\n",
                           required, issuer, owner, (int)result.status, (int)result.decision,
                           (int)expected);
                    failures++;
                }
            }
        }
    }

    return failures ? 1 : 0;
}
