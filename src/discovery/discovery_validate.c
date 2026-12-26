#include <stddef.h>
#include <stdint.h>
#include "atarix/discovery_parser.h"

static int atarix_offset_aligned8(size_t offset) {
    return (offset & 7u) == 0u;
}

static uint32_t crc32_update(uint32_t crc, const uint8_t *data, size_t length) {
    size_t i;

    for (i = 0; i < length; ++i) {
        int bit;
        crc ^= data[i];
        for (bit = 0; bit < 8; ++bit) {
            uint32_t mask = 0u - (crc & 1u);
            crc = (crc >> 1) ^ (0xEDB88320u & mask);
        }
    }

    return crc;
}

/*
 * CRC-32/ISO-HDLC over length bytes, reading the bytes from zero_from up to
 * the end of the header as zero. The CRC fields are the header's last bytes.
 */
static uint32_t crc32_with_zeroed_fields(const uint8_t *image, size_t zero_from, size_t length) {
    static const uint8_t zeros[2u * sizeof(uint32_t)] = {0};
    uint32_t crc = crc32_update(0xFFFFFFFFu, image, zero_from);

    crc = crc32_update(crc, zeros, ATARIX_DISCOVERY_HEADER_SIZE_V1 - zero_from);
    crc = crc32_update(crc, image + ATARIX_DISCOVERY_HEADER_SIZE_V1,
                       length - ATARIX_DISCOVERY_HEADER_SIZE_V1);
    return ~crc;
}

/* The caller has checked that total_length covers the header and fits the buffer. */
static int atarix_discovery_crc_valid(const atarix_discovery_header_v1_t *header) {
    const uint8_t *image = (const uint8_t *)header;

    return crc32_with_zeroed_fields(image,
                                    offsetof(atarix_discovery_header_v1_t, header_crc32),
                                    ATARIX_DISCOVERY_HEADER_SIZE_V1) == header->header_crc32 &&
           crc32_with_zeroed_fields(image,
                                    offsetof(atarix_discovery_header_v1_t, image_crc32),
                                    header->total_length) == header->image_crc32;
}

/*
 * A record of a known type must hold every field its v1 layout defines. It may
 * be longer, because a later minor version may add fields. Unknown types are
 * skipped by length, so only the common header is required of them.
 */
static int record_length_valid(const atarix_discovery_record_header_v1_t *record) {
    const atarix_discovery_provider_record_fixed_v1_t *provider;

    switch (record->type) {
    case ATARIX_DISCOVERY_RECORD_RESOURCE:
        return record->length >= sizeof(atarix_discovery_resource_record_v1_t);
    case ATARIX_DISCOVERY_RECORD_SERVICE:
        return record->length >= sizeof(atarix_discovery_service_record_v1_t);
    case ATARIX_DISCOVERY_RECORD_DEPENDENCY:
        return record->length >= sizeof(atarix_discovery_dependency_record_v1_t);
    case ATARIX_DISCOVERY_RECORD_INSTRUMENTATION:
        return record->length >= sizeof(atarix_discovery_instrumentation_record_v1_t);
    case ATARIX_DISCOVERY_RECORD_PROVIDER:
        if (record->length < sizeof(*provider)) {
            return 0;
        }
        provider = (const atarix_discovery_provider_record_fixed_v1_t *)record;
        return provider->name_length <= record->length - sizeof(*provider);
    case ATARIX_DISCOVERY_RECORD_END:
        return record->length == ATARIX_DISCOVERY_RECORD_HEADER_SIZE_V1;
    default:
        return 1;
    }
}

int atarix_discovery_validate(const void *image, size_t image_size) {
    const atarix_discovery_header_v1_t *header;
    const atarix_discovery_record_header_v1_t *record;
    const uint8_t *base;
    size_t offset;
    uint32_t records_seen;
    int saw_end;

    if (!image) {
        return ATARIX_DISCOVERY_ERROR_NULL;
    }

    if (image_size < ATARIX_DISCOVERY_HEADER_SIZE_V1) {
        return ATARIX_DISCOVERY_ERROR_TOO_SMALL;
    }

    header = (const atarix_discovery_header_v1_t *)image;
    base = (const uint8_t *)image;

    if (!atarix_discovery_magic_is_valid(header->magic)) {
        return ATARIX_DISCOVERY_ERROR_BAD_MAGIC;
    }

    if (header->version_major != ATARIX_DISCOVERY_VERSION_MAJOR_V1) {
        return ATARIX_DISCOVERY_ERROR_UNSUPPORTED_VERSION;
    }

    if (header->total_length < ATARIX_DISCOVERY_HEADER_SIZE_V1 ||
        header->total_length > image_size ||
        !atarix_offset_aligned8(header->total_length)) {
        return ATARIX_DISCOVERY_ERROR_BAD_LENGTH;
    }

    if (!atarix_discovery_crc_valid(header)) {
        return ATARIX_DISCOVERY_ERROR_BAD_CRC;
    }

    offset = ATARIX_DISCOVERY_HEADER_SIZE_V1;
    records_seen = 0;
    saw_end = 0;

    while (offset < header->total_length) {
        if (!atarix_offset_aligned8(offset)) {
            return ATARIX_DISCOVERY_ERROR_BAD_ALIGNMENT;
        }

        if (header->total_length - offset < ATARIX_DISCOVERY_RECORD_HEADER_SIZE_V1) {
            return ATARIX_DISCOVERY_ERROR_TRUNCATED_RECORD;
        }

        record = (const atarix_discovery_record_header_v1_t *)(base + offset);

        if (record->length < ATARIX_DISCOVERY_RECORD_HEADER_SIZE_V1 ||
            !atarix_offset_aligned8(record->length)) {
            return ATARIX_DISCOVERY_ERROR_BAD_LENGTH;
        }

        if (record->length > header->total_length - offset) {
            return ATARIX_DISCOVERY_ERROR_TRUNCATED_RECORD;
        }

        if (!record_length_valid(record)) {
            return ATARIX_DISCOVERY_ERROR_BAD_LENGTH;
        }

        ++records_seen;

        if (record->type == ATARIX_DISCOVERY_RECORD_END) {
            /* Nothing may follow END inside the declared length. */
            if (offset + record->length != header->total_length) {
                return ATARIX_DISCOVERY_ERROR_BAD_LENGTH;
            }
            saw_end = 1;
            break;
        }

        offset += record->length;
    }

    if (!saw_end) {
        return ATARIX_DISCOVERY_ERROR_MISSING_END;
    }

    if (header->record_count != 0 && records_seen != header->record_count) {
        return ATARIX_DISCOVERY_ERROR_BAD_LENGTH;
    }

    return ATARIX_DISCOVERY_OK;
}
