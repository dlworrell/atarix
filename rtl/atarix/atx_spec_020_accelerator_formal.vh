/*
 * ATX-SPEC-020 accelerator safety and handshake properties.
 *
 * Included inside atx_spec_020_accelerator when FORMAL is defined. Every
 * input, reset included, is unconstrained after the first cycle: the
 * environment may change request fields, table data and ready signals on any
 * edge. The f_ registers are an observer that sees only what crossed the
 * interface. The F_INV assertions tie that observer to the state machine so
 * the proof closes by induction; the P assertions are the claims.
 *
 * Run with scripts/rtl/run_atx_spec_020_formal.sh.
 */

    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;
    initial assume (!rst_n);

    wire f_accept = req_valid && req_ready;
    wire f_audit_done = audit_valid && audit_ready;
    wire f_resp_done = resp_valid && resp_ready;

    /* One request at a time: what was accepted, probed and audited. */
    reg        f_busy;
    reg        f_audited;
    reg        f_authorized;
    reg [6:0]  f_fingerprint;
    reg [7:0]  f_limit;
    reg [31:0] f_sequence;
    reg [31:0] f_registry_id;
    reg [31:0] f_expected_generation;
    reg [8:0]  f_probes;
    reg [127:0] f_group;
    reg [31:0] f_group_address;
    reg [31:0] f_group_generation;
    reg [10:0] f_age;
    reg [10:0] f_allowance;
    reg [7:0]  f_audit_status;
    reg [3:0]  f_audit_offset;

    /* Cycles the environment spends holding a valid transfer are not counted. */
    wire f_stalled = (audit_valid && !audit_ready) || (resp_valid && !resp_ready);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            f_busy <= 1'b0;
            f_audited <= 1'b0;
            f_authorized <= 1'b0;
            f_probes <= 9'd0;
            f_age <= 11'd0;
            f_allowance <= 11'd0;
            f_fingerprint <= 7'd0;
            f_limit <= 8'd0;
            f_sequence <= 32'd0;
            f_registry_id <= 32'd0;
            f_expected_generation <= 32'd0;
            f_group <= 128'd0;
            f_group_address <= 32'd0;
            f_group_generation <= 32'd0;
            f_audit_status <= 8'd0;
            f_audit_offset <= 4'd0;
        end else begin
            if (f_accept) begin
                f_busy <= 1'b1;
                f_audited <= 1'b0;
                f_authorized <= (req_type == TYPE_INDEX_QUERY) && req_crc_ok &&
                                req_ring_ok && req_capability_ok && req_policy_ok;
                f_fingerprint <= req_key_hash[6:0];
                f_limit <= req_probe_limit;
                f_sequence <= req_sequence;
                f_registry_id <= req_registry_id;
                f_expected_generation <= req_expected_generation;
                f_probes <= 9'd0;
                f_age <= 11'd0;
                f_allowance <= 11'd5;
            end else if (f_busy && !f_stalled) begin
                f_age <= f_age + 1'b1;
            end
            if (probe_valid) begin
                f_probes <= f_probes + 1'b1;
                f_allowance <= f_allowance + 11'd3;
                f_group <= table_control_bytes;
                f_group_address <= probe_addr;
                f_group_generation <= table_generation;
            end
            if (f_audit_done) begin
                f_audited <= 1'b1;
                f_audit_status <= audit_status;
                f_audit_offset <= audit_match_offset;
            end
            if (f_resp_done) f_busy <= 1'b0;
        end
    end

    wire [7:0] f_lane = f_group[(resp_match_offset * 8) +: 8];

    /*
     * f_allowance is 5 cycles plus 3 for each group probed. With P2_probe_limit
     * this bounds every request at 5 + 3 * probe_limit cycles, not counting
     * cycles in which the environment itself withholds ready.
     */
    wire [10:0] f_spare = f_allowance - f_age;

    always @(posedge clk) if (f_past_valid && rst_n) begin
        /* P1: no unauthorized request returns success or touches the table. */
        P1_success_authorized: assert (!(resp_valid && resp_status == STATUS_OK) || f_authorized);
        P1_probe_authorized: assert (!probe_valid || (f_busy && f_authorized));

        /* P2: success names a real match, inside the limit, in the pinned generation. */
        if (resp_valid && resp_status == STATUS_OK) begin
            P2_lane_matches: assert (f_lane == {1'b1, f_fingerprint});
            P2_within_limit: assert (f_probes != 0 && f_probes <= {1'b0, f_limit});
            P2_resolved_id: assert (resp_resolved_id == f_group_address + {28'd0, resp_match_offset});
            P2_generation: assert (resp_resolved_generation == f_group_generation);
            P2_generation_pinned: assert (f_expected_generation == 0 ||
                                          f_expected_generation == resp_resolved_generation);
        end
        P2_probe_limit: assert (f_probes <= {1'b0, f_limit});
        if (resp_valid && resp_status != STATUS_OK)
            P2_failure_resolves_nothing: assert (resp_resolved_id == 32'hFFFFFFFF &&
                                                 resp_resolved_generation == 0 &&
                                                 resp_match_offset == 0);

        /* P5: one response and one audit entry per request, audit first, bounded. */
        P5_response_has_request: assert (!resp_valid || f_busy);
        P5_audit_has_request: assert (!audit_valid || f_busy);
        P5_audit_before_response: assert (!resp_valid || f_audited);
        P5_audit_once: assert (!audit_valid || !f_audited);
        P5_no_overlap: assert (!req_ready || !f_busy);
        P5_bounded: assert (!f_busy || f_age <= f_allowance);
        if (audit_valid)
            P5_audit_identity: assert (audit_sequence == f_sequence &&
                                       audit_registry_id == f_registry_id &&
                                       audit_status == resp_status &&
                                       audit_match_offset == resp_match_offset);
        if (resp_valid)
            P5_audit_matches_response: assert (f_audit_status == resp_status &&
                                               f_audit_offset == resp_match_offset);
        /* A free accelerator always becomes ready, so a request is never stuck. */
        if ($past(rst_n) && $past(!f_busy && !f_accept))
            P5_ready_when_free: assert (req_ready);

        /* P3, P4: a stalled transfer is held, unchanged. */
        if ($past(rst_n) && $past(resp_valid && !resp_ready))
            P3_response_stable: assert (resp_valid &&
                $stable({resp_status, resp_resolved_id, resp_resolved_generation,
                         resp_match_offset, resp_cycles}));
        if ($past(rst_n) && $past(audit_valid && !audit_ready))
            P4_audit_stable: assert (audit_valid &&
                $stable({audit_sequence, audit_status, audit_registry_id,
                         audit_generation, audit_probe_count, audit_match_offset}));

        /* P6: reset leaves the interface idle. */
        if ($past(!rst_n))
            P6_reset_idle: assert (req_ready && !resp_valid && !audit_valid && !probe_valid);

        /* Helper invariants. */
        F_INV_state: assert (state <= STATE_RESPOND);
        F_INV_allowance: assert (f_allowance == 11'd5 + 11'd3 * f_probes || !f_busy);
        F_INV_busy: assert (f_busy == (state != STATE_IDLE));
        F_INV_ready: assert (!req_ready || state == STATE_IDLE);
        F_INV_probe: assert (probe_valid == (state == STATE_FETCH));
        F_INV_audit: assert (!audit_valid || state == STATE_AUDIT);
        F_INV_resp: assert (!resp_valid || state == STATE_RESPOND);
        if (f_busy) begin
            F_INV_fields: assert (held_sequence == f_sequence &&
                                  held_registry_id == f_registry_id &&
                                  held_probe_limit == f_limit &&
                                  held_expected_generation == f_expected_generation &&
                                  h2_fingerprint == f_fingerprint);
            F_INV_auth: assert (f_authorized == (held_type == TYPE_INDEX_QUERY && held_crc_ok &&
                                held_ring_ok && held_capability_ok && held_policy_ok));
            F_INV_audited: assert (f_audited == (state == STATE_RESPOND));
        end
        case (state)
            STATE_VALIDATE, STATE_AUTH: begin
                F_INV_early: assert (probe_count == 0 && f_probes == 0 &&
                                     f_spare == (state == STATE_AUTH ? 11'd4 : 11'd5));
                if (state == STATE_AUTH)
                    F_INV_header: assert (held_type == TYPE_INDEX_QUERY && held_crc_ok);
            end
            STATE_FETCH: F_INV_fetch: assert (f_authorized && f_probes == probe_count &&
                probe_count < f_limit && f_spare == 11'd3);
            STATE_PROBE: F_INV_match: assert (f_authorized && f_probes == probe_count + 9'd1 &&
                probe_count < f_limit && f_spare == 11'd5 &&
                held_control_bytes == f_group && held_generation == f_group_generation &&
                probe_addr == f_group_address &&
                (f_expected_generation == 0 || f_expected_generation == f_group_generation));
            STATE_STEP: F_INV_step: assert (f_authorized && f_probes == probe_count &&
                probe_count != 0 && probe_count < f_limit && f_spare == 11'd4);
            STATE_AUDIT: F_INV_age_audit: assert (f_spare >= (audit_valid ? 11'd2 : 11'd3) && f_spare <= 11'd6);
            STATE_RESPOND: F_INV_age_respond: assert (f_spare >= (resp_valid ? 11'd0 : 11'd1) && f_spare <= 11'd6);
            default: ;
        endcase
        if (state == STATE_PROBE || state == STATE_FETCH || state == STATE_STEP ||
            state == STATE_VALIDATE || state == STATE_AUTH)
            F_INV_blank: assert (resp_resolved_id == 32'hFFFFFFFF && resp_match_offset == 0 &&
                                 resp_resolved_generation == 0);
        if (state == STATE_AUDIT || state == STATE_RESPOND) begin
            if (resp_status == STATUS_OK)
                F_INV_success: assert (f_authorized && f_lane == {1'b1, f_fingerprint} &&
                    f_probes != 0 && f_probes <= {1'b0, f_limit} &&
                    resp_resolved_id == f_group_address + {28'd0, resp_match_offset} &&
                    resp_resolved_generation == f_group_generation &&
                    (f_expected_generation == 0 ||
                     f_expected_generation == f_group_generation));
            else
                F_INV_failure: assert (resp_resolved_id == 32'hFFFFFFFF && resp_match_offset == 0 &&
                                       resp_resolved_generation == 0);
        end
        if (state == STATE_RESPOND)
            F_INV_audit_copy: assert (f_audit_status == resp_status &&
                                      f_audit_offset == resp_match_offset);
    end
