module dds_channel #(
    parameter int PHASE_W = 24,
    parameter int AMP_W   = 12,
    parameter int LUT_AW  = 10,
    parameter bit PULSE_FROM_START = 1'b0
)(
    input  logic               clk,
    input  logic               rst_n,
    input  logic               start,
    input  logic [PHASE_W-1:0] ftw,
    input  logic [AMP_W-1:0]   amp,
    input  logic [31:0]        delay_ticks,
    input  logic [31:0]        pulse_len_ticks,
    input  logic [31:0]        pause_len_ticks,
    input  logic [15:0]        pulse_count,

    output logic [AMP_W-1:0]   dac_out,
    output logic               active,
    output logic               done
);

    typedef enum logic [2:0] {
        S_IDLE, S_DELAY, S_ACTIVE, S_PAUSE, S_DONE
    } state_t;
    state_t state;

    logic [PHASE_W-1:0] acc;
    logic [31:0]        delay_cnt;
    logic [31:0]        pulse_cnt;
    logic [31:0]        pause_cnt;
    logic [15:0]        pulses_left;

    logic [AMP_W-1:0] sin_val;
    sin_lut #(.AW(LUT_AW), .DW(AMP_W)) u_lut (
        .clk  (clk),
        .addr (acc[PHASE_W-1 -: LUT_AW]),
        .data (sin_val)
    );

    logic signed [AMP_W:0]   signed_sin;
    logic signed [2*AMP_W:0] prod;
    logic signed [AMP_W:0]   scaled;
    logic [AMP_W-1:0]        out_val;

    always_comb begin
        signed_sin = $signed({1'b0, sin_val}) - (1 <<< (AMP_W-1));
        prod       = signed_sin * $signed({1'b0, amp});
        scaled     = prod >>> AMP_W;
        out_val    = (1 <<< (AMP_W-1)) + scaled;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= S_IDLE;
            acc         <= '0;
            delay_cnt   <= '0;
            pulse_cnt   <= '0;
            pause_cnt   <= '0;
            pulses_left <= '0;
        end else begin
            case (state)
                S_IDLE: begin
                    acc <= '0;
                    if (start) begin
                        delay_cnt   <= delay_ticks;
                        pulse_cnt   <= '0;
                        pause_cnt   <= '0;
                        pulses_left <= pulse_count;
                        state       <= (delay_ticks == 0) ? S_ACTIVE : S_DELAY;
                    end
                end

                S_DELAY: begin
    if (delay_cnt <= 1) begin
        state <= S_ACTIVE;
        $display("[%0t] %m: S_DELAY -> S_ACTIVE (delay_cnt was %0d)", $time, delay_cnt);
    end else begin
        delay_cnt <= delay_cnt - 1'b1;
    end
end

                S_ACTIVE: begin
                    acc       <= acc + ftw;
                    pulse_cnt <= pulse_cnt + 1'b1;

                    if (PULSE_FROM_START) begin
                        if ((pulse_cnt + delay_ticks) >= pulse_len_ticks - 1'b1) begin
                            pulse_cnt <= '0;
                            if (pulse_count != 0 && pulses_left <= 1) begin
                                state <= S_DONE;
                            end else begin
                                if (pulse_count != 0) pulses_left <= pulses_left - 1'b1;
                                pause_cnt <= '0;
                                state     <= S_PAUSE;
                            end
                        end
                    end else begin
                        if (pulse_cnt >= pulse_len_ticks - 1'b1) begin
                            pulse_cnt <= '0;
                            if (pulse_count != 0 && pulses_left <= 1) begin
                                state <= S_DONE;
                            end else begin
                                if (pulse_count != 0) pulses_left <= pulses_left - 1'b1;
                                pause_cnt <= '0;
                                state     <= S_PAUSE;
                            end
                        end
                    end
                end

                S_PAUSE: begin
                    if (pause_cnt >= pause_len_ticks - 1'b1) begin
                        acc   <= '0;   // каждый импульс с нулевой фазы
                        state <= S_ACTIVE;
                    end else begin
                        pause_cnt <= pause_cnt + 1'b1;
                    end
                end

                S_DONE: begin
                    if (start) begin
                        state       <= S_DELAY;
                        delay_cnt   <= delay_ticks;
                        pulse_cnt   <= '0;
                        pause_cnt   <= '0;
                        pulses_left <= pulse_count;
                        acc         <= '0;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dac_out <= '0;
        else if (state == S_ACTIVE && amp != 0)
            dac_out <= out_val;
        else
            dac_out <= '0;
    end

    assign active = (state == S_ACTIVE);
    assign done   = (state == S_DONE);
endmodule