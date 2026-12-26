/* SW01: the image CRC covers every byte of the declared length at any size. */
#include <stdint.h>
#include <stdio.h>

#include "atarix/discovery_parser.h"
#include "discovery_test_utils.h"

#define BUFFER_SIZE 4096u

/* One vendor record fills the image between the header and END. */
static void make_image(uint8_t *image, size_t total) {
    atarix_discovery_record_header_v1_t *record;

    size_t i;

    test_init_header(image, total, 2);
    for (i = ATARIX_DISCOVERY_HEADER_SIZE_V1; i < BUFFER_SIZE; ++i) {
        image[i] = 0xA5u;
    }
    record = (atarix_discovery_record_header_v1_t *)(image + ATARIX_DISCOVERY_HEADER_SIZE_V1);
    record->type = ATARIX_DISCOVERY_RECORD_VENDOR_BEGIN;
    record->version = 1;
    record->length = (uint32_t)(total - ATARIX_DISCOVERY_HEADER_SIZE_V1 -
                                ATARIX_DISCOVERY_RECORD_HEADER_SIZE_V1);
    record = (atarix_discovery_record_header_v1_t *)(image + total -
                                                     ATARIX_DISCOVERY_RECORD_HEADER_SIZE_V1);
    record->type = ATARIX_DISCOVERY_RECORD_END;
    record->version = 1;
    record->length = ATARIX_DISCOVERY_RECORD_HEADER_SIZE_V1;
    test_patch_discovery_crc(image, total);
}

static int expect(const char *name, size_t total, int got, int expected) {
    if (got != expected) {
        printf("%s, %zu bytes: got %d expected %d\n", name, total, got, expected);
        return 1;
    }
    return 0;
}

int main(void) {
    static const size_t sizes[] = {48u, 504u, 512u, 520u, 1024u, BUFFER_SIZE};
    _Alignas(8) uint8_t image[BUFFER_SIZE];
    int failures = 0;
    size_t i;

    for (i = 0; i < sizeof(sizes) / sizeof(sizes[0]); ++i) {
        size_t total = sizes[i];
        atarix_discovery_header_v1_t *header = (atarix_discovery_header_v1_t *)image;

        make_image(image, total);
        failures += expect("valid image", total,
                           atarix_discovery_validate(image, total), ATARIX_DISCOVERY_OK);
        /* Bytes past the declared length belong to the buffer, not the image. */
        failures += expect("valid image in a larger buffer", total,
                           atarix_discovery_validate(image, sizeof(image)), ATARIX_DISCOVERY_OK);

        image[total - 9u] ^= 0x01u;
        failures += expect("corrupt body", total,
                           atarix_discovery_validate(image, total), ATARIX_DISCOVERY_ERROR_BAD_CRC);
        failures += expect("corrupt body in a larger buffer", total,
                           atarix_discovery_validate(image, sizeof(image)),
                           ATARIX_DISCOVERY_ERROR_BAD_CRC);
        image[total - 9u] ^= 0x01u;

        header->image_crc32 ^= 0x80000000u;
        failures += expect("corrupt image CRC field", total,
                           atarix_discovery_validate(image, total), ATARIX_DISCOVERY_ERROR_BAD_CRC);
        header->image_crc32 ^= 0x80000000u;

        header->provider_id ^= 1u;
        failures += expect("corrupt header", total,
                           atarix_discovery_validate(image, total), ATARIX_DISCOVERY_ERROR_BAD_CRC);
        header->provider_id ^= 1u;

        failures += expect("buffer shorter than the image", total,
                           atarix_discovery_validate(image, total - 8u),
                           ATARIX_DISCOVERY_ERROR_BAD_LENGTH);
    }

    return failures ? 1 : 0;
}
