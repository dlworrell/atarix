/* SW02: known records have their full size, END is last, and a failed parse adds nothing. */
#include <stdint.h>
#include <stdio.h>

#include "atarix/discovery_parser.h"
#include "discovery_test_utils.h"

static int expect(const char *name, int got, int expected) {
    if (got != expected) {
        printf("%s: got %d expected %d\n", name, got, expected);
        return 1;
    }
    return 0;
}

static atarix_discovery_record_header_v1_t *put_record(uint8_t *image, size_t *offset,
                                                       uint16_t type, uint32_t length) {
    atarix_discovery_record_header_v1_t *record =
        (atarix_discovery_record_header_v1_t *)(image + *offset);
    record->type = type;
    record->version = 1;
    record->length = length;
    *offset += length;
    return record;
}

static int validate_one(uint8_t *image, uint16_t type, uint32_t length, uint32_t name_length) {
    size_t offset = ATARIX_DISCOVERY_HEADER_SIZE_V1;
    atarix_discovery_record_header_v1_t *record;

    test_init_header(image, 0, 2);
    record = put_record(image, &offset, type, length);
    if (type == ATARIX_DISCOVERY_RECORD_PROVIDER &&
        length >= sizeof(atarix_discovery_provider_record_fixed_v1_t)) {
        ((atarix_discovery_provider_record_fixed_v1_t *)record)->name_length = name_length;
    }
    put_record(image, &offset, ATARIX_DISCOVERY_RECORD_END, 8u);
    ((atarix_discovery_header_v1_t *)image)->total_length = (uint32_t)offset;
    test_patch_discovery_crc(image, offset);
    return atarix_discovery_validate(image, offset);
}

static int test_lengths(uint8_t *image) {
    static const uint16_t fixed[] = {
        ATARIX_DISCOVERY_RECORD_RESOURCE, ATARIX_DISCOVERY_RECORD_SERVICE,
        ATARIX_DISCOVERY_RECORD_DEPENDENCY, ATARIX_DISCOVERY_RECORD_INSTRUMENTATION};
    int failures = 0;
    size_t i;

    for (i = 0; i < sizeof(fixed) / sizeof(fixed[0]); ++i) {
        failures += expect("header-only record", validate_one(image, fixed[i], 8u, 0),
                           ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
        failures += expect("record one step short", validate_one(image, fixed[i], 24u, 0),
                           ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
        failures += expect("exact record", validate_one(image, fixed[i], 32u, 0),
                           ATARIX_DISCOVERY_OK);
        failures += expect("record with later additions", validate_one(image, fixed[i], 40u, 0),
                           ATARIX_DISCOVERY_OK);
    }

    failures += expect("short provider", validate_one(image, ATARIX_DISCOVERY_RECORD_PROVIDER, 16u, 0),
                       ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
    failures += expect("provider without a name",
                       validate_one(image, ATARIX_DISCOVERY_RECORD_PROVIDER, 24u, 0), ATARIX_DISCOVERY_OK);
    failures += expect("provider name fills the record",
                       validate_one(image, ATARIX_DISCOVERY_RECORD_PROVIDER, 32u, 8u), ATARIX_DISCOVERY_OK);
    failures += expect("provider name past the record",
                       validate_one(image, ATARIX_DISCOVERY_RECORD_PROVIDER, 32u, 9u),
                       ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
    failures += expect("provider name length wraps",
                       validate_one(image, ATARIX_DISCOVERY_RECORD_PROVIDER, 32u, 0xFFFFFFF0u),
                       ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
    failures += expect("unknown record of any size", validate_one(image, 0x0100u, 8u, 0),
                       ATARIX_DISCOVERY_OK);
    return failures;
}

static int test_end(uint8_t *image) {
    size_t offset = ATARIX_DISCOVERY_HEADER_SIZE_V1;
    int failures = 0;

    test_init_header(image, 48u, 1);
    put_record(image, &offset, ATARIX_DISCOVERY_RECORD_END, 16u);
    test_patch_discovery_crc(image, offset);
    failures += expect("END longer than 8 bytes", atarix_discovery_validate(image, offset),
                       ATARIX_DISCOVERY_ERROR_BAD_LENGTH);

    offset = ATARIX_DISCOVERY_HEADER_SIZE_V1;
    test_init_header(image, 72u, 1);
    put_record(image, &offset, ATARIX_DISCOVERY_RECORD_END, 8u);
    put_record(image, &offset, ATARIX_DISCOVERY_RECORD_RESOURCE, 32u);
    test_patch_discovery_crc(image, offset);
    failures += expect("record hidden after END", atarix_discovery_validate(image, offset),
                       ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
    return failures;
}

static int test_failed_parse_adds_nothing(uint8_t *image) {
    atarix_resource_entry_t resources[4];
    atarix_service_entry_t services[4];
    atarix_discovery_database_t db;
    atarix_discovery_service_record_v1_t *service;
    size_t total = test_make_cpu_discovery(image);
    int failures = 0;

    atarix_discovery_database_init(&db);
    db.resources = resources;
    db.resource_capacity = 4;
    db.services = services;
    db.service_capacity = 4;

    /* The service reuses the resource's handle, so parsing fails half-way. */
    service = (atarix_discovery_service_record_v1_t *)(image + 64u);
    service->service_handle = atarix_discovery_make_handle(3, ATARIX_RESOURCE_CPU, 1);
    test_patch_discovery_crc(image, total);
    failures += expect("duplicate handle", atarix_discovery_parse(image, total, &db),
                       ATARIX_DISCOVERY_ERROR_DUPLICATE_HANDLE);
    failures += expect("resources after a failed parse", (int)db.resource_count, 0);
    failures += expect("services after a failed parse", (int)db.service_count, 0);

    /* Entries from an earlier image survive, and a corrected image then parses. */
    total = test_make_cpu_discovery(image);
    failures += expect("good image", atarix_discovery_parse(image, total, &db), ATARIX_DISCOVERY_OK);
    failures += expect("same image again", atarix_discovery_parse(image, total, &db),
                       ATARIX_DISCOVERY_ERROR_DUPLICATE_HANDLE);
    failures += expect("resources kept", (int)db.resource_count, 1);
    failures += expect("services kept", (int)db.service_count, 1);
    return failures;
}

int main(void) {
    _Alignas(8) uint8_t image[ATARIX_TEST_IMAGE_SIZE];
    int failures = test_lengths(image);

    failures += test_end(image);
    failures += test_failed_parse_adds_nothing(image);
    return failures ? 1 : 0;
}
