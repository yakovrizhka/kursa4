`timescale 1ns/1ps

module tb_dds;

    localparam int N_CH    = 32;
    localparam int AMP_W   = 12;
    localparam int PHASE_W = 24;
    localparam real FCLK   = 12.1e6;
    localparam real TCLK_NS = 1.0e9 / FCLK;   // 82.645 ns

    logic clk = 0;
    always #(TCLK_NS/2.0) clk = ~clk;

    logic rst_n;
    logic cfg_we;
    logic [11:0] cfg_addr;
    logic [31:0] cfg_wdata;
    logic [31:0] cfg_rdata;
    logic [N_CH-1:0][AMP_W-1:0] dac_out;

    dds_top #(
        .N_CH(N_CH), .PHASE_W(PHASE_W), .AMP_W(AMP_W), .LUT_AW(10)
    ) dut (
        .clk(clk), .rst_n(rst_n),
        .cfg_we(cfg_we), .cfg_addr(cfg_addr),
        .cfg_wdata(cfg_wdata), .cfg_rdata(cfg_rdata),
        .dac_out(dac_out)
    );

    task automatic wr(input logic [11:0] a, input logic [31:0] d);
        @(posedge clk);
        cfg_we    <= 1'b1;
        cfg_addr  <= a;
        cfg_wdata <= d;
        @(posedge clk);
        cfg_we    <= 1'b0;
    endtask

    string  csv_file = "verilog_params.csv";
    integer fd, n;
    string  header;
    int     elem, cnt;
    real    amp_V, delay_s, freq_Hz, dur_s, int_s;

    real    amp_max;
    longint ftw;
    longint pulse_len_t, pause_len_t;
    longint delay_t [0:N_CH-1];
    int     amp_c   [0:N_CH-1];
    real    amp_tmp [0:N_CH-1];
    real    delay_tmp [0:N_CH-1];

    initial begin
        fd = $fopen(csv_file, "r");
        if (fd == 0) begin
            $display("ERROR: cannot open %s", csv_file);
            $finish;
        end
        n = $fgets(header, fd);

        amp_max = 0.0;
        for (int i = 0; i < N_CH; i++) begin
            n = $fscanf(fd, "%d,%f,%f,%f,%f,%f,%d\n",
                        elem, amp_V, delay_s, freq_Hz, dur_s, int_s, cnt);
            if (n != 7) begin
                $display("ERROR parse line %0d n=%0d", i, n);
                $finish;
            end
            amp_tmp[elem-1]   = amp_V;
            delay_tmp[elem-1] = delay_s;
            if (amp_V > amp_max) amp_max = amp_V;
        end
        $fclose(fd);

        ftw         = $rtoi(freq_Hz * (2.0**PHASE_W) / FCLK + 0.5);
        pulse_len_t = $rtoi(dur_s * FCLK + 0.5);
        pause_len_t = $rtoi(int_s * FCLK + 0.5);

        $display("FTW=%0d  PULSE_LEN=%0d  PAUSE_LEN=%0d  COUNT=%0d  AMP_MAX=%0.2f",
                 ftw, pulse_len_t, pause_len_t, cnt, amp_max);

        for (int i = 0; i < N_CH; i++) begin
            amp_c[i]   = (amp_max > 0) ? $rtoi(amp_tmp[i] / amp_max * 4095.0 + 0.5) : 0;
            delay_t[i] = $rtoi(delay_tmp[i] * FCLK + 0.5);
            $display("CH %2d: amp=%4d  delay=%0d taktov", i+1, amp_c[i], delay_t[i]);
        end

        rst_n     = 0;
        cfg_we    = 0;
        cfg_addr  = 0;
        cfg_wdata = 0;
        repeat (10) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);

        wr(12'h004, ftw[31:0]);
        wr(12'h008, pulse_len_t[31:0]);
        wr(12'h00C, pause_len_t[31:0]);
        wr(12'h010, cnt);
        for (int i = 0; i < N_CH; i++) begin
            wr(12'h100 + 8*i, amp_c[i]);
            wr(12'h104 + 8*i, delay_t[i][31:0]);
        end

        wr(12'h000, 1);



        // proverka na otladke
$display("DEBUG: delay_tick[20] = %0d", dut.delay_tick[20]);
$display("DEBUG: amp[20]        = %0d", dut.amp[20]);
$display("DEBUG: ftw            = %0d", dut.ftw);
$display("DEBUG: pulse_len      = %0d", dut.pulse_len);
$display("DEBUG: pulse_count    = %0d", dut.pulse_count);
for (int k = 0; k < N_CH; k++)
    $display("DEBUG: ch%0d delay_tick=%0d amp=%0d", k+1, dut.delay_tick[k], dut.amp[k]);



        // zhdem done ili timeout
        fork
            begin
                wait (|dut.ch_done);
                $display("DONE at %0t", $time);
            end
            begin
                #(real'(cnt) * (dur_s + int_s) * 1.0e9 + 1.0e9);
                $display("TIMEOUT");
            end
        join_any
        disable fork;

        repeat (100) @(posedge clk);
        $finish;
    end

    // dump pervyh 3000 taktov
    integer fout;
    longint tick_cnt = 0;
    initial fout = $fopen("dac_out.csv", "w");
    always @(posedge clk) begin
        if (tick_cnt < 3000) begin
            $fwrite(fout, "%0d", tick_cnt);
            for (int i = 0; i < N_CH; i++)
                $fwrite(fout, ",%0d", dac_out[i]);
            $fwrite(fout, "\n");
        end
        tick_cnt <= tick_cnt + 1;
    end

  //zdes ostanovilas
initial begin
    $dumpfile("dds_ch21.vcd");
    $dumpvars(0, tb_dds.dut.gen_ch[20].u_ch);
end
endmodule