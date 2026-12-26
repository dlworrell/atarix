`timescale 1ns / 1ps
/*
 * ATX-SPEC-020 seeded randomized regression.
 *
 * Each case builds a table of probe groups, predicts the outcome with a
 * behavioural reference model that does not share code with the RTL, and
 * compares every response and audit field. The scalar probe core scans the
 * same first group and must agree with the SIMD core.
 *
 * COVER lines carry the stimulus and the measured cycles of each case.
 * scripts/rtl/summarize_atx_spec_020.py turns them into the coverage and
 * measurement summaries, and fails the run if a required bin is empty.
 */

module atx_spec_020_random_tb;
    localparam CASES = 512;
    localparam GROUPS = 18;
    localparam STATUS_OK             = 8'h00;
    localparam STATUS_INVALID_HEADER = 8'h02;
    localparam STATUS_CRC_MISMATCH   = 8'h04;
    localparam STATUS_SEQUENCE_ERROR = 8'h05;
    localparam STATUS_RING_DENIED    = 8'h09;
    localparam STATUS_POLICY_DENIED  = 8'h0a;
    localparam STATUS_CAP_DENIED     = 8'h0b;
    localparam STATUS_TIMEOUT        = 8'h0e;
    localparam STATUS_GENERATION_MISMATCH = 8'h0f;

    reg clk = 0;
    reg rst_n = 0;
    reg req_valid = 0;
    wire req_ready;
    reg [31:0] req_sequence = 0;
    reg [15:0] req_type = 16'h0020;
    reg [15:0] req_source_ring = 1;
    reg [15:0] req_target_ring = 2;
    reg req_crc_ok = 1;
    reg req_ring_ok = 1;
    reg req_capability_ok = 1;
    reg req_policy_ok = 1;
    reg [31:0] req_registry_id = 32'h1000;
    reg [31:0] req_key_hash = 0;
    reg [31:0] req_expected_generation = 5;
    reg [7:0] req_query_type = 0;
    reg [7:0] req_probe_limit = 4;
    reg [7:0] req_projection_flags = 3;
    reg [127:0] groups [0:GROUPS-1];
    reg [31:0] group_address [0:GROUPS-1];
    reg [127:0] table_control_bytes;
    reg [31:0] table_generation = 5;
    reg [31:0] table_base_resolved_id = 32'h2000;
    reg table_lookup_valid = 1;
    wire probe_valid;
    wire [31:0] probe_addr;
    wire [31:0] probe_next_addr;
    wire resp_valid;
    reg resp_ready = 0;
    wire [7:0] resp_status;
    wire [31:0] resp_resolved_id;
    wire [31:0] resp_resolved_generation;
    wire [3:0] resp_match_offset;
    wire [31:0] resp_cycles;
    wire audit_valid;
    reg audit_ready = 0;
    wire [31:0] audit_sequence;
    wire [7:0] audit_status;
    wire [31:0] audit_registry_id;
    wire [31:0] audit_generation;
    wire [7:0] audit_probe_count;
    wire [3:0] audit_match_offset;

    integer seed;
    integer initial_seed;
    integer i;
    integer g;
    integer lane;
    integer tests_failed = 0;
    integer waited;
    integer cycles;
    integer probes_seen;
    integer audit_hold;
    integer resp_hold;
    integer hit_group;
    integer hit_lane;
    integer match_count;
    integer reset_after;
    integer generation_mode;
    reg [7:0] expected_status;
    reg [31:0] expected_resolved;
    reg [31:0] expected_generation;
    reg [3:0] expected_offset;
    reg [7:0] expected_probes;
    reg [6:0] fingerprint;
    reg [6:0] nonmatch_fingerprint;
    reg [31:0] rv;
    reg [107:0] held_response;
    reg [115:0] held_audit;

    reg scalar_start = 0;
    wire scalar_done;
    wire scalar_found;
    wire [3:0] scalar_offset;
    wire [4:0] scalar_cycles;
    wire simd_found;
    wire [3:0] simd_offset;
    wire [15:0] simd_lanes;

    atx_scalar_probe_core scalar_core (
        .clk(clk), .rst_n(rst_n), .start(scalar_start),
        .control_bytes(groups[0]), .target_h2(fingerprint),
        .done(scalar_done), .match_found(scalar_found),
        .match_offset(scalar_offset), .cycles_used(scalar_cycles)
    );
    atx_simd_probe_core simd_core (
        .control_bytes(groups[0]), .target_h2(fingerprint),
        .match_found(simd_found), .match_offset(simd_offset),
        .lane_matches(simd_lanes)
    );

    /* Table memory: answers only for addresses on the expected sequence. */
    always @(*) begin
        table_control_bytes = 128'h0;
        for (g = 0; g < GROUPS; g = g + 1)
            if (probe_addr == group_address[g]) table_control_bytes = groups[g];
    end

    atx_spec_020_accelerator dut (
        .clk(clk), .rst_n(rst_n), .req_valid(req_valid), .req_ready(req_ready),
        .req_sequence(req_sequence), .req_type(req_type),
        .req_source_ring(req_source_ring), .req_target_ring(req_target_ring),
        .req_crc_ok(req_crc_ok), .req_ring_ok(req_ring_ok),
        .req_capability_ok(req_capability_ok), .req_policy_ok(req_policy_ok),
        .req_registry_id(req_registry_id), .req_key_hash(req_key_hash),
        .req_expected_generation(req_expected_generation),
        .req_query_type(req_query_type), .req_probe_limit(req_probe_limit),
        .req_projection_flags(req_projection_flags),
        .table_control_bytes(table_control_bytes), .table_generation(table_generation),
        .table_base_resolved_id(table_base_resolved_id),
        .table_lookup_valid(table_lookup_valid), .probe_valid(probe_valid),
        .probe_addr(probe_addr), .probe_next_addr(probe_next_addr),
        .resp_valid(resp_valid), .resp_ready(resp_ready),
        .resp_status(resp_status), .resp_resolved_id(resp_resolved_id),
        .resp_resolved_generation(resp_resolved_generation),
        .resp_match_offset(resp_match_offset), .resp_cycles(resp_cycles),
        .audit_valid(audit_valid), .audit_ready(audit_ready),
        .audit_sequence(audit_sequence), .audit_status(audit_status),
        .audit_registry_id(audit_registry_id), .audit_generation(audit_generation),
        .audit_probe_count(audit_probe_count), .audit_match_offset(audit_match_offset)
    );

    always #5 clk = ~clk;

    always @(posedge clk)
        if (rst_n && probe_valid) probes_seen = probes_seen + 1;

    task fail_case;
        input [8*80-1:0] reason;
        begin
            tests_failed = tests_failed + 1;
            $display("FAIL random case=%0d seed=%0d reason=%0s type=%04x crc=%0d ring=%0d cap=%0d policy=%0d lookup=%0d expected_gen=%0d table_gen=%0d limit=%0d hit_group=%0d hit_lane=%0d expected=%02x actual=%02x group0=%032x",
                     i, initial_seed, reason, req_type, req_crc_ok, req_ring_ok,
                     req_capability_ok, req_policy_ok, table_lookup_valid,
                     req_expected_generation, table_generation,
                     req_probe_limit, hit_group, hit_lane,
                     expected_status, resp_status, groups[0]);
        end
    endtask

    function one_in;
        input integer n;
        begin
            one_in = ($urandom(seed) % n) == 0;
        end
    endfunction

    task build_stimulus;
        begin
            req_sequence = 32'h80000000 + i;
            req_type = one_in(14) ? 16'h9999 : 16'h0020;
            req_crc_ok = !one_in(14);
            req_ring_ok = !one_in(12);
            req_capability_ok = !one_in(12);
            req_policy_ok = !one_in(12);
            table_lookup_valid = !one_in(12);
            req_probe_limit = $urandom(seed) % 17;
            req_registry_id = $urandom(seed);
            table_generation = 32'h5000 + i;
            generation_mode = $urandom(seed) % 8;
            case (generation_mode)
                0: req_expected_generation = table_generation - 1;
                1, 2, 3: req_expected_generation = table_generation;
                default: req_expected_generation = 0;
            endcase
            table_base_resolved_id = $urandom(seed);
            req_key_hash = $urandom(seed);
            fingerprint = req_key_hash[6:0];

            /* Groups before hit_group hold only near misses. */
            hit_group = $urandom(seed) % 24;
            if (one_in(3)) hit_group = 0;
            /* Aim at the limit: the last permitted group, or the one after it. */
            if (req_probe_limit != 0 && one_in(3))
                hit_group = req_probe_limit - (one_in(2) ? 1 : 0);
            hit_lane = -1;
            match_count = 0;
            for (g = 0; g < GROUPS; g = g + 1) begin
                group_address[g] = (g == 0) ? table_base_resolved_id :
                    group_address[g - 1] + ((g * (g + 1)) / 2);
                for (lane = 0; lane < 16; lane = lane + 1) begin
                    rv = $urandom(seed);
                    nonmatch_fingerprint = fingerprint ^ (7'h01 << (rv[10:8] % 7));
                    case (rv[1:0])
                        /* Right fingerprint in an empty slot: not a match. */
                        2'd0: groups[g][(lane * 8) +: 8] = {1'b0, fingerprint};
                        2'd1: groups[g][(lane * 8) +: 8] = {1'b1, nonmatch_fingerprint};
                        default: groups[g][(lane * 8) +: 8] = 8'h00;
                    endcase
                end
            end
            if (hit_group < GROUPS) begin
                hit_lane = $urandom(seed) % 16;
                for (lane = hit_lane; lane < 16; lane = lane + 1)
                    if (lane == hit_lane || one_in(4)) begin
                        groups[hit_group][(lane * 8) +: 8] = {1'b1, fingerprint};
                        match_count = match_count + 1;
                    end
            end
        end
    endtask

    task build_expected;
        begin
            expected_status = STATUS_OK;
            expected_resolved = 32'hffffffff;
            expected_generation = 0;
            expected_offset = 0;
            expected_probes = 0;
            if (req_type != 16'h0020)
                expected_status = STATUS_INVALID_HEADER;
            else if (!req_crc_ok)
                expected_status = STATUS_CRC_MISMATCH;
            else if (!req_ring_ok)
                expected_status = STATUS_RING_DENIED;
            else if (!req_capability_ok)
                expected_status = STATUS_CAP_DENIED;
            else if (!req_policy_ok)
                expected_status = STATUS_POLICY_DENIED;
            else if (req_probe_limit == 0)
                expected_status = STATUS_SEQUENCE_ERROR;
            else if (!table_lookup_valid)
                expected_status = STATUS_TIMEOUT;
            else if (generation_mode == 0)
                expected_status = STATUS_GENERATION_MISMATCH;
            else if (hit_group < req_probe_limit) begin
                expected_offset = hit_lane[3:0];
                expected_resolved = group_address[hit_group] + hit_lane;
                expected_generation = table_generation;
                expected_probes = hit_group + 1;
            end else begin
                expected_status = STATUS_SEQUENCE_ERROR;
                expected_probes = req_probe_limit;
            end
        end
    endtask

    task run_case;
        begin
            audit_hold = $urandom(seed) % 4;
            resp_hold = $urandom(seed) % 4;
            audit_ready = 0;
            resp_ready = 0;
            probes_seen = 0;
            cycles = 0;

            waited = 0;
            while (!req_ready && waited < 4) begin
                @(negedge clk);
                waited = waited + 1;
            end
            if (!req_ready) fail_case("req_ready low");
            req_valid = 1;
            scalar_start = 1;
            @(negedge clk);
            req_valid = 0;
            scalar_start = 0;

            while (!audit_valid && cycles < 200) begin
                if (resp_valid) fail_case("response offered before audit");
                @(negedge clk);
                cycles = cycles + 1;
            end
            if (!audit_valid) fail_case("audit timeout");
            held_audit = {audit_sequence, audit_status, audit_registry_id, audit_generation,
                          audit_probe_count, audit_match_offset};
            if (held_audit !== {req_sequence, expected_status, req_registry_id,
                                table_generation, expected_probes, expected_offset})
                fail_case("audit mismatch");
            repeat (audit_hold) begin
                @(negedge clk);
                if (!audit_valid ||
                    held_audit !== {audit_sequence, audit_status, audit_registry_id,
                                    audit_generation, audit_probe_count, audit_match_offset})
                    fail_case("audit changed under backpressure");
                if (resp_valid) fail_case("response offered before audit");
            end
            audit_ready = 1;
            @(negedge clk);
            audit_ready = 0;
            cycles = cycles + 1;
            if (audit_valid) fail_case("audit repeated");

            while (!resp_valid && cycles < 200) begin
                @(negedge clk);
                cycles = cycles + 1;
            end
            if (!resp_valid) fail_case("response timeout");
            held_response = {resp_status, resp_resolved_id, resp_resolved_generation,
                             resp_match_offset, resp_cycles};
            if (held_response[107:32] !== {expected_status, expected_resolved,
                                           expected_generation, expected_offset})
                fail_case("response mismatch");
            if (^held_response === 1'bx) fail_case("response contains X/Z");
            repeat (resp_hold) begin
                @(negedge clk);
                if (!resp_valid ||
                    held_response !== {resp_status, resp_resolved_id, resp_resolved_generation,
                                       resp_match_offset, resp_cycles})
                    fail_case("response changed under backpressure");
            end
            resp_ready = 1;
            @(negedge clk);
            resp_ready = 0;
            if (resp_valid) fail_case("response repeated");

            /* A refused request must not have looked anything up. */
            if (probes_seen !== expected_probes +
                ((expected_status == STATUS_TIMEOUT ||
                  expected_status == STATUS_GENERATION_MISMATCH) ? 1 : 0))
                fail_case("unexpected number of table probes");

            waited = 0;
            while (!scalar_done && waited < 20) begin
                @(negedge clk);
                waited = waited + 1;
            end
            if (!scalar_done || scalar_found !== simd_found ||
                (simd_found && scalar_offset !== simd_offset))
                fail_case("scalar and SIMD probes disagree");

            $display("COVER seed=%0d case=%0d status=%0d lane=%0d limit=%0d probes=%0d perm=%b%b%b%b%b matches=%0d gen=%0d audit_hold=%0d resp_hold=%0d cycles=%0d scalar=%0d",
                     initial_seed, i, expected_status,
                     (expected_status == STATUS_OK) ? hit_lane : -1,
                     req_probe_limit, expected_probes,
                     req_type == 16'h0020, req_crc_ok, req_ring_ok, req_capability_ok,
                     req_policy_ok, match_count, generation_mode, audit_hold, resp_hold,
                     cycles, scalar_cycles);
        end
    endtask

    /* Accept a request, then reset at a random point of its life. */
    task run_reset;
        begin
            reset_after = $urandom(seed) % 16;
            while (!req_ready) @(negedge clk);
            req_valid = 1;
            audit_ready = $urandom(seed);
            resp_ready = 0;
            @(negedge clk);
            req_valid = 0;
            repeat (reset_after) @(negedge clk);
            rst_n = 0;
            @(negedge clk);
            if (!req_ready || resp_valid || audit_valid || probe_valid)
                fail_case("outputs not idle in reset");
            rst_n = 1;
            repeat (4) begin
                @(negedge clk);
                if (!req_ready || resp_valid || audit_valid || probe_valid)
                    fail_case("spurious output after reset");
            end
            $display("COVER seed=%0d case=%0d reset_after=%0d", initial_seed, i, reset_after);
        end
    endtask

    initial begin
        seed = 32'h02002026;
        if ($value$plusargs("SEED=%d", seed)) begin end
        initial_seed = seed;
        $display("ATX-SPEC-020 RANDOM seed=%0d cases=%0d", initial_seed, CASES);
        i = 0;
        build_stimulus();
        repeat (4) @(negedge clk);
        rst_n = 1;
        repeat (2) @(negedge clk);

        for (i = 0; i < CASES; i = i + 1) begin
            build_stimulus();
            build_expected();
            if (one_in(12)) run_reset();
            run_case();
        end

        $display("ATX020 RANDOM SUMMARY cases=%0d failed=%0d seed=%0d", CASES, tests_failed, initial_seed);
        if (tests_failed == 0) $display("ATX020 RANDOM RESULT PASS");
        else $display("ATX020 RANDOM RESULT FAIL");
        #20;
        $finish;
    end
endmodule
