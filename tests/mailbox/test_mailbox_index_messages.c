/* SW06: the ATX-SPEC-020 message types are accepted, and their bytes are fixed. */
#include <stddef.h>
#include <stdio.h>
#include <string.h>

#include "atarix/index.h"
#include "atarix/mailbox.h"

#define CHECK(condition) \
    do { \
        if (!(condition)) { \
            printf("line %d: %s\n", __LINE__, #condition); \
            failures++; \
        } \
    } while (0)

int main(void) {
    static const uint8_t query_bytes[ATARIX_INDEX_QUERY_PAYLOAD_SIZE_V1] = {
        0x04, 0x03, 0x02, 0x01, 0x14, 0x13, 0x12, 0x11,
        0x24, 0x23, 0x22, 0x21, 0x00, 0x10, 0x03, 0x00};
    static const uint8_t reply_bytes[ATARIX_INDEX_REPLY_PAYLOAD_SIZE_V1] = {
        0x34, 0x33, 0x32, 0x31, 0x44, 0x43, 0x42, 0x41,
        0x0F, 0x09, 0x52, 0x51, 0x00, 0x00, 0x00, 0x00};
    atarix_payload_index_query_v1_t query;
    atarix_payload_index_reply_v1_t reply;
    atarix_mailbox_header_v1_t header;
    int failures = 0;
    uint16_t type;

    for (type = 0x0020u; type <= 0x0023u; ++type) {
        CHECK(atarix_mailbox_message_type_known(type));
    }
    CHECK(!atarix_mailbox_message_type_known(0x001Fu));
    CHECK(!atarix_mailbox_message_type_known(0x0024u));

    query = (atarix_payload_index_query_v1_t){0};
    query.registry_id = 0x01020304u;
    query.key_hash = 0x11121314u;
    query.expected_generation = 0x21222324u;
    query.query_type = ATARIX_INDEX_QUERY_EXACT;
    query.probe_limit = 16u;
    query.projection_flags = ATARIX_INDEX_PROJECTION_AUDIT_WINDOW |
                             ATARIX_INDEX_PROJECTION_HUMAN_READABLE;
    CHECK(memcmp(&query, query_bytes, sizeof(query_bytes)) == 0);

    reply = (atarix_payload_index_reply_v1_t){0};
    reply.resolved_id = 0x31323334u;
    reply.resolved_generation = 0x41424344u;
    reply.status = ATARIX_MAILBOX_STATUS_GENERATION_MISMATCH;
    reply.match_offset = 9u;
    reply.audit_window_id = 0x5152u;
    CHECK(memcmp(&reply, reply_bytes, sizeof(reply_bytes)) == 0);

    CHECK(atarix_mailbox_build_header(&header, ATARIX_MAILBOX_MESSAGE_INDEX_QUERY, 1u,
                                      &query, sizeof(query)) == ATARIX_MAILBOX_STATUS_OK);
    CHECK(atarix_mailbox_validate_header(&header, &query, sizeof(query)) == ATARIX_MAILBOX_STATUS_OK);
    query.key_hash ^= 1u;
    CHECK(atarix_mailbox_validate_header(&header, &query, sizeof(query)) ==
          ATARIX_MAILBOX_STATUS_CRC_MISMATCH);

    /* A known type is not authority: the ring rules still decide. */
    CHECK(atarix_mailbox_ring_authorize(ATARIX_RING_APPLICATION, ATARIX_RING_FABRIC,
                                        ATARIX_MAILBOX_MESSAGE_INDEX_QUERY) ==
          ATARIX_MAILBOX_STATUS_RING_DENIED);

    CHECK(atarix_index_query_type_known(ATARIX_INDEX_QUERY_ORDERED));
    CHECK(!atarix_index_query_type_known(5u));
    CHECK(atarix_index_projection_flags_valid(0x07u));
    CHECK(!atarix_index_projection_flags_valid(0x08u));

    return failures ? 1 : 0;
}
