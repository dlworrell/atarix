`timescale 1ns / 1ps
/*
 * ATX-SPEC-020 interface-contract testbench.
 *
 * Drives the system wrapper (accelerator + audit window) the way an
 * independent bus master would. It covers behaviour that a testbench which
 * holds every input still and waits for ready cannot see:
 *
 *   - the audit window records exactly one entry per request
 *   - a request held until ready is executed once
 *   - request fields are sampled only when the request is accepted
 *   - the table view is sampled only when the lookup is valid
 *   - the probe limit bounds the number of groups compared
 *   - a pinned generation is enforced
 *   - reset in the middle of a request leaves nothing behind
 */

module atx_spec_020_contract_tb;
    localparam STATUS_OK                  = 8'h00;
    localparam STATUS_SEQUENCE_ERROR      = 8'h05;
    localparam STATUS_RING_DENIED         = 8'h09;
    localparam STATUS_GENERATION_MISMATCH = 8'h0F;

    localparam BASE = 32'h00002000;

    reg clk = 0;
    reg rst_n = 0;
    reg req_valid = 0;
    wire req_ready;
    reg [31:0] req_sequence = 0;
    reg [15:0] req_type = 16'h0020;
    reg req_crc_ok = 1;
    reg req_ring_ok = 1;
    reg req_capability_ok = 1;
    reg req_policy_ok = 1;
    reg [31:0] req_registry_id = 32'h00001000;
    reg [31:0] req_key_hash = 32'h0000002a;
    reg [31:0] req_expected_generation = 0;
    reg [7:0] req_probe_limit = 4;
    reg [31:0] table_generation = 5;
    reg table_lookup_valid = 1;
    wire resp_valid;
    reg resp_ready = 1;
    wire [7:0] resp_status;
    wire [31:0] resp_resolved_id;
    wire [31:0] resp_resolved_generation;
    wire [3:0] resp_match_offset;
    wire [31:0] resp_cycles;
    reg [7:0] audit_read_addr = 0;
    wire [7:0] audit_read_data;

    /* The only matching group is hit_probe steps along the probe sequence. */
    integer hit_probe = 1;
    integer hit_lane = 5;
    reg [31:0] hit_addr;
    wire [127:0] table_control_bytes;
    assign table_control_bytes = (dut.probe_addr == hit_addr) ?
        (128'h80 | {121'h0, req_key_hash[6:0]}) << (hit_lane * 8) : 128'h0;

    integer tests_run = 0;
    integer tests_failed = 0;
    integer responses = 0;
    integer accepts = 0;
    integer audits = 0;
    integer probes = 0;
    integer waited;
    integer k;
    reg [7:0] last_status;
    reg [31:0] last_resolved;
    reg [31:0] last_generation;
    integer responses_before;
    integer audits_before;
    integer probes_before;
    integer accepts_before;
    reg [7:0] head_before;

    atx_spec_020_system_wrapper dut (
        .clk(clk), .rst_n(rst_n),
        .req_valid(req_valid), .req_ready(req_ready),
        .req_sequence(req_sequence), .req_type(req_type),
        .req_source_ring(16'h0001), .req_target_ring(16'h0002),
        .req_crc_ok(req_crc_ok), .req_ring_ok(req_ring_ok),
        .req_capability_ok(req_capability_ok), .req_policy_ok(req_policy_ok),
        .req_registry_id(req_registry_id), .req_key_hash(req_key_hash),
        .req_expected_generation(req_expected_generation),
        .req_query_type(8'h00), .req_probe_limit(req_probe_limit),
        .req_projection_flags(8'h03),
        .table_control_bytes(table_control_bytes),
        .table_generation(table_generation),
        .table_base_resolved_id(BASE),
        .table_lookup_valid(table_lookup_valid),
        .resp_valid(resp_valid), .resp_ready(resp_ready),
        .resp_status(resp_status), .resp_resolved_id(resp_resolved_id),
        .resp_resolved_generation(resp_resolved_generation),
        .resp_match_offset(resp_match_offset), .resp_cycles(resp_cycles),
        .audit_read_addr(audit_read_addr), .audit_read_data(audit_read_data)
    );

    always #5 clk = ~clk;

    /* Stimulus changes on the falling edge, so every sample here is settled. */
    always @(posedge clk) if (rst_n) begin
        if (req_valid && req_ready) accepts = accepts + 1;
        if (dut.audit_byte_valid) audits = audits + 1;
        if (dut.probe_valid) probes = probes + 1;
        if (resp_valid && resp_ready) begin
            responses = responses + 1;
            last_status = resp_status;
            last_resolved = resp_resolved_id;
            last_generation = resp_resolved_generation;
        end
    end

    task check;
        input condition;
        input [8*72-1:0] what;
        begin
            tests_run = tests_run + 1;
            if (condition === 1'b1) $display("PASS %0s", what);
            else begin
                tests_failed = tests_failed + 1;
                $display("FAIL %0s", what);
            end
        end
    endtask

    task place_hit;
        input integer probe_number;
        input integer lane;
        begin
            hit_probe = probe_number;
            hit_lane = lane;
            hit_addr = BASE;
            for (k = 1; k < probe_number; k = k + 1)
                hit_addr = hit_addr + ((k * k + k) / 2);
        end
    endtask

    task snapshot;
        begin
            responses_before = responses;
            audits_before = audits;
            probes_before = probes;
            accepts_before = accepts;
            head_before = dut.audit_window_head;
        end
    endtask

    /* Present a request, hold it until accepted, then withdraw it. */
    task offer;
        begin
            req_sequence = req_sequence + 1;
            req_valid = 1;
            waited = 0;
            @(negedge clk);
            while (accepts == accepts_before && waited < 40) begin
                @(negedge clk);
                waited = waited + 1;
            end
            req_valid = 0;
        end
    endtask

    task settle;
        begin
            waited = 0;
            while (responses == responses_before && waited < 2000) begin
                @(negedge clk);
                waited = waited + 1;
            end
            repeat (6) @(negedge clk);
        end
    endtask

    task query;
        begin
            snapshot();
            offer();
            settle();
        end
    endtask

    initial begin
        place_hit(1, 5);
        repeat (4) @(negedge clk);
        rst_n = 1;
        repeat (2) @(negedge clk);
        $display("ATX-SPEC-020 Interface Contract Simulation");

        query();
        check(last_status == STATUS_OK, "wrapper returns an authorized hit");
        check(audits - audits_before == 1, "audit window is written once per request");
        check(dut.audit_window_head == head_before + 8'd1, "audit window head advances by one");

        /* Two requests, valid never dropped between them. */
        snapshot();
        req_valid = 1;
        waited = 0;
        while (accepts - accepts_before < 2 && waited < 80) begin
            @(negedge clk);
            waited = waited + 1;
        end
        req_valid = 0;
        repeat (20) @(negedge clk);
        check(accepts - accepts_before == 2, "back-to-back requests are each acknowledged");
        check(responses - responses_before == 2, "back-to-back requests each respond once");

        /* Authorization decided at acceptance cannot be changed afterwards. */
        req_ring_ok = 0;
        snapshot();
        offer();
        req_ring_ok = 1;
        settle();
        check(last_status == STATUS_RING_DENIED, "late ring_ok cannot authorize a denied request");
        check(probes == probes_before, "denied request issues no probe");

        /* The table view is only meaningful while the lookup is valid. */
        snapshot();
        offer();
        waited = 0;
        while (!dut.probe_valid && waited < 20) begin
            @(negedge clk);
            waited = waited + 1;
        end
        @(posedge clk);
        #1 table_generation = 9;
        settle();
        check(last_generation == 5, "response reports the generation that was looked up");
        table_generation = 5;

        for (k = 0; k < 4; k = k + 1) begin : limits
            integer limit;
            integer saved_k;
            case (k)
                0: limit = 0;
                1: limit = 1;
                2: limit = 15;
                default: limit = 16;
            endcase
            saved_k = k;
            req_probe_limit = limit;
            place_hit(250, 0);
            query();
            check(last_status == STATUS_SEQUENCE_ERROR && probes - probes_before == limit,
                  "a miss compares exactly probe_limit groups");
            if (limit > 0) begin
                place_hit(limit, 15);
                query();
                check(last_status == STATUS_OK && last_resolved == hit_addr + 15,
                      "a hit in the last permitted group is found");
            end
            place_hit(limit + 1, 0);
            query();
            check(last_status == STATUS_SEQUENCE_ERROR,
                  "a hit beyond the probe limit is not reported");
            k = saved_k;
        end
        req_probe_limit = 8'hff;
        place_hit(255, 3);
        query();
        check(last_status == STATUS_OK && last_resolved == hit_addr + 3,
              "probe limit 255 reaches the 255th group");
        req_probe_limit = 4;
        place_hit(1, 5);

        req_expected_generation = 4;
        query();
        check(last_status == STATUS_GENERATION_MISMATCH, "stale pinned generation is refused");
        check(last_resolved == 32'hffffffff && last_generation == 0,
              "generation mismatch resolves nothing");
        check(audits - audits_before == 1, "generation mismatch is audited");
        req_expected_generation = 5;
        query();
        check(last_status == STATUS_OK, "matching pinned generation succeeds");
        req_expected_generation = 0;
        query();
        check(last_status == STATUS_OK, "expected generation 0 accepts any generation");

        /* Reset part-way through, at every point of a request's life. */
        for (k = 1; k <= 12; k = k + 1) begin : resets
            integer saved;
            saved = k;
            req_probe_limit = 4;
            place_hit(3, 5);
            snapshot();
            offer();
            repeat (saved) @(negedge clk);
            rst_n = 0;
            #1;
            if (resp_valid !== 0 || dut.audit_valid !== 0 || dut.probe_valid !== 0 || req_ready !== 1)
                check(0, "outputs are idle during a mid-request reset");
            repeat (2) @(negedge clk);
            rst_n = 1;
            snapshot();
            repeat (30) @(negedge clk);
            if (responses != responses_before || audits != audits_before || probes != probes_before)
                check(0, "nothing is emitted after a mid-request reset");
            query();
            if (last_status != STATUS_OK || responses - responses_before != 1)
                check(0, "a request succeeds after a mid-request reset");
            k = saved;
        end
        check(1, "reset swept across 12 points of a request");

        $display("ATX020 CONTRACT SUMMARY tests_run=%0d tests_failed=%0d", tests_run, tests_failed);
        if (tests_failed == 0) $display("ATX020 CONTRACT RESULT PASS");
        else $display("ATX020 CONTRACT RESULT FAIL");
        $finish;
    end
endmodule
