/* SW04: a delegated capability keeps every limit of the capability it came from. */
#include <stdio.h>

#include "atarix/capability_policy.h"
#include "atarix/operations.h"

static atarix_capability_record_v1_t parent;
static atarix_capability_record_v1_t child;

static void reset_case(uint32_t extra_flags) {
    parent = (atarix_capability_record_v1_t){0};
    parent.capability_id = 101u;
    parent.operation_id = ATARIX_OPERATION_READ;
    parent.target_handle = atarix_discovery_make_handle(3u, 1u, 1u);
    parent.minimum_ring = ATARIX_RING_WIRE_KERNEL;
    parent.maximum_ring = ATARIX_RING_WIRE_APPLICATION;
    parent.flags = ATARIX_CAPABILITY_FLAG_READ_ALLOWED |
                   ATARIX_CAPABILITY_FLAG_DELEGATION_ALLOWED | extra_flags;
    parent.issuer_handle = atarix_discovery_make_handle(1u, 1u, 1u);
    parent.trust_requirement = ATARIX_TRUST_VALIDATED;
    child = parent;
    child.capability_id = 102u;
}

static int expect(const char *name, atarix_policy_status_t expected) {
    atarix_policy_status_t status = atarix_capability_delegation_validate(&parent, &child);

    if (status != expected) {
        printf("%s: got status %d expected %d\n", name, (int)status, (int)expected);
        return 1;
    }
    return 0;
}

static int expect_lifetime(const char *name, uint64_t parent_end, uint64_t child_end,
                           atarix_policy_status_t expected) {
    reset_case(ATARIX_CAPABILITY_FLAG_TIME_LIMITED);
    parent.expiration_or_lifetime = parent_end;
    child.expiration_or_lifetime = child_end;
    return expect(name, expected);
}

int main(void) {
    static const uint32_t limits[] = {
        ATARIX_CAPABILITY_FLAG_REVOCATION_SUPPORTED, ATARIX_CAPABILITY_FLAG_DEVELOPMENT_ONLY,
        ATARIX_CAPABILITY_FLAG_RECOVERY_ONLY, ATARIX_CAPABILITY_FLAG_DESTRUCTIVE_OPERATION,
        ATARIX_CAPABILITY_FLAG_REQUIRES_SUPERVISOR_APPROVAL};
    int failures = 0;
    size_t i;

    failures += expect_lifetime("child ends sooner", 100u, 99u, ATARIX_POLICY_STATUS_OK);
    failures += expect_lifetime("child ends together", 100u, 100u, ATARIX_POLICY_STATUS_OK);
    failures += expect_lifetime("child ends later", 100u, 101u, ATARIX_POLICY_STATUS_DELEGATION_DENIED);
    failures += expect_lifetime("child has no end", 100u, 0u, ATARIX_POLICY_STATUS_DELEGATION_DENIED);
    failures += expect_lifetime("parent has no valid end", 0u, 0u, ATARIX_POLICY_STATUS_DELEGATION_DENIED);

    reset_case(ATARIX_CAPABILITY_FLAG_TIME_LIMITED);
    parent.expiration_or_lifetime = child.expiration_or_lifetime = 100u;
    child.flags &= ~(uint32_t)ATARIX_CAPABILITY_FLAG_TIME_LIMITED;
    failures += expect("child drops the time limit", ATARIX_POLICY_STATUS_DELEGATION_DENIED);

    for (i = 0; i < sizeof(limits) / sizeof(limits[0]); ++i) {
        reset_case(limits[i]);
        failures += expect("child keeps the limit", ATARIX_POLICY_STATUS_OK);
        child.flags &= ~limits[i];
        failures += expect("child drops the limit", ATARIX_POLICY_STATUS_DELEGATION_DENIED);
    }

    /* Rights may be given up. */
    reset_case(ATARIX_CAPABILITY_FLAG_WRITE_ALLOWED);
    child.flags = ATARIX_CAPABILITY_FLAG_READ_ALLOWED;
    failures += expect("child gives up rights", ATARIX_POLICY_STATUS_OK);

    reset_case(0u);
    child.trust_requirement = ATARIX_TRUST_TRUSTED;
    failures += expect("child asks for more trust", ATARIX_POLICY_STATUS_OK);
    child.trust_requirement = ATARIX_TRUST_IDENTIFIED;
    failures += expect("child asks for less trust", ATARIX_POLICY_STATUS_DELEGATION_DENIED);

    return failures ? 1 : 0;
}
