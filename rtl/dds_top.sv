module dds_top #(
    parameter int N_CH    = 32,
    parameter int PHASE_W = 24,
    parameter int AMP_W   = 12,
    parameter int LUT_AW  = 10
)(
    input  logic                        clk,
    input  logic                        rst_n,
    input  logic                        cfg_we,
    input  logic [11:0]                 cfg_addr,
    input  logic [31:0]                 cfg_wdata,
    output logic [31:0]                 cfg_rdata,
    output logic [N_CH-1:0][AMP_W-1:0]  dac_out
);

    logic [PHASE_W-1:0] ftw;
    logic [31:0]        pulse_len;
    logic [31:0]        pause_len;
    logic [15:0]        pulse_count;
    logic               start_pulse;

    logic [AMP_W-1:0]   amp        [0:N_CH-1];
    logic [31:0]        delay_tick [0:N_CH-1];

    logic [N_CH-1:0]    ch_active;
    logic [N_CH-1:0]    ch_done;
    logic               busy;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ftw         <= '0;
            pulse_len   <= '0;
            pause_len   <= '0;
            pulse_count <= '0;
            start_pulse <= 1'b0;
            for (int k = 0; k < N_CH; k++) begin
                amp[k]        <= '0;
                delay_tick[k] <= '0;
            end
        end else begin
            start_pulse <= 1'b0;
            if (cfg_we) begin
                case (cfg_addr)
                    12'h000: start_pulse <= cfg_wdata[0];
                    12'h004: ftw         <= cfg_wdata[PHASE_W-1:0];
                    12'h008: pulse_len   <= cfg_wdata;
                    12'h00C: pause_len   <= cfg_wdata;
                    12'h010: pulse_count <= cfg_wdata[15:0];
                    default: ;
                endcase
                for (int k = 0; k < N_CH; k++) begin
                    if (cfg_addr == (12'h100 + 8*k)) amp[k]        <= cfg_wdata[AMP_W-1:0];
                    if (cfg_addr == (12'h104 + 8*k)) delay_tick[k] <= cfg_wdata;
                end
            end
        end
    end

    always_comb begin
        cfg_rdata = '0;
        case (cfg_addr)
            12'h004: cfg_rdata = ftw;
            12'h008: cfg_rdata = pulse_len;
            12'h00C: cfg_rdata = pause_len;
            12'h010: cfg_rdata = pulse_count;
            12'h014: cfg_rdata = {30'b0, |ch_done, busy};
            default: ;
        endcase
        for (int k = 0; k < N_CH; k++) begin
            if (cfg_addr == (12'h100 + 8*k)) cfg_rdata = amp[k];
            if (cfg_addr == (12'h104 + 8*k)) cfg_rdata = delay_tick[k];
        end
    end

    genvar g;
    generate
        for (g = 0; g < N_CH; g++) begin : gen_ch
            dds_channel #(
                .PHASE_W (PHASE_W),
                .AMP_W   (AMP_W),
                .LUT_AW  (LUT_AW),
                .PULSE_FROM_START (1'b0)
            ) u_ch (
                .clk             (clk),
                .rst_n           (rst_n),
                .start           (start_pulse),
                .ftw             (ftw),
                .amp             (amp[g]),
                .delay_ticks     (delay_tick[g]),
                .pulse_len_ticks (pulse_len),
                .pause_len_ticks (pause_len),
                .pulse_count     (pulse_count),
                .dac_out         (dac_out[g]),
                .active          (ch_active[g]),
                .done            (ch_done[g])
            );
        end
    endgenerate

    assign busy = |ch_active;

endmodule