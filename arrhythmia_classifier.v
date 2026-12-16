// RR-interval arrhythmia classifier, fs = 360 Hz (sample_en = 360 Hz tick).
// Uses the last 3 RR intervals:
//   irregular : (max-min) > 25 % of mean RR
//   tachy     : mean RR < 216 samples (> 100 bpm)
//   brady     : mean RR > 360 samples (<  60 bpm)
//   normal    : otherwise
// CHANGED: decision logic pipelined into 4 register stages for 100 MHz timing (same results, 4 clocks later).
module arrhythmia_classifier (clk, rst_n, sample_en, r_peak_pulse, led_normal, led_tachy, led_brady, led_irregular);
parameter TACHY_RR = 216;             // 60/100 bpm * 360
parameter BRADY_RR = 360;             // 60/ 60 bpm * 360

input clk, rst_n, sample_en, r_peak_pulse;
output reg led_normal, led_tachy, led_brady, led_irregular;

reg [15:0] sample_counter;
reg [15:0] rr0, rr1, rr2;             // newest ... oldest
reg [1:0]  rr_cnt;                    // valid RR intervals held (0..3)
reg        seen_first;                // first R-peak only starts the stopwatch
reg        eval;                      // classify one clock after registers update

reg r_peak_pulse_d1;
wire r_peak_edge = r_peak_pulse && !r_peak_pulse_d1;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) r_peak_pulse_d1 <= 0;
    else        r_peak_pulse_d1 <= r_peak_pulse;
end

// stopwatch + RR shift register
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sample_counter <= 0; rr0 <= 0; rr1 <= 0; rr2 <= 0;
        rr_cnt <= 0; seen_first <= 0; eval <= 0;
    end else begin
        eval <= 0;
        if (r_peak_edge) begin
            sample_counter <= sample_en ? 16'd1 : 16'd0;       // don't lose a tick that coincides with the beat
            if (!seen_first) seen_first <= 1;                  // time since reset is not an RR interval
            else begin
                rr2 <= rr1; rr1 <= rr0; rr0 <= sample_counter;
                if (rr_cnt != 2'd3) rr_cnt <= rr_cnt + 1;
                eval <= 1;
            end
        end else if (sample_en && sample_counter != 16'hFFFF)
            sample_counter <= sample_counter + 1;
    end
end

// 3-interval statistics - PIPELINED (the old single-clock path rr -> min/max -> *12 -> compare -> LED was 16 logic
// levels / ~9.3 ns and missed 100 MHz timing).  The rr registers only change at an R-peak, so the result is the same,
// it just appears 4 clocks later.
// stage 1: max / min / sum
reg [15:0] rmax_r, rmin_r;  reg [17:0] rsum_r;  reg e1;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin rmax_r <= 0; rmin_r <= 0; rsum_r <= 0; e1 <= 0; end
    else begin
        rmax_r <= (rr0 > rr1) ? ((rr0 > rr2) ? rr0 : rr2) : ((rr1 > rr2) ? rr1 : rr2);
        rmin_r <= (rr0 < rr1) ? ((rr0 < rr2) ? rr0 : rr2) : ((rr1 < rr2) ? rr1 : rr2);
        rsum_r <= rr0 + rr1 + rr2;
        e1     <= eval;
    end
end
// stage 2: spread = max - min
reg [15:0] diff_r;  reg [17:0] rsum2;  reg e2;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin diff_r <= 0; rsum2 <= 0; e2 <= 0; end
    else begin diff_r <= rmax_r - rmin_r; rsum2 <= rsum_r; e2 <= e1; end
end
// stage 3: spread*12 (spread > sum/12  <=>  spread > 25% of mean RR), tachy / brady comparisons
reg [19:0] spread12;  reg [17:0] rsum3;  reg tachy_c, brady_c;  reg e3;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin spread12 <= 0; rsum3 <= 0; tachy_c <= 0; brady_c <= 0; e3 <= 0; end
    else begin
        spread12 <= diff_r * 12;
        rsum3    <= rsum2;
        tachy_c  <= (rsum2 < 3*TACHY_RR);
        brady_c  <= (rsum2 > 3*BRADY_RR);
        e3       <= e2;
    end
end
// stage 4: irregular comparison
reg irreg_c, tachy_d, brady_d, e4;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin irreg_c <= 0; tachy_d <= 0; brady_d <= 0; e4 <= 0; end
    else begin irreg_c <= (spread12 > rsum3); tachy_d <= tachy_c; brady_d <= brady_c; e4 <= e3; end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        led_normal <= 0; led_tachy <= 0; led_brady <= 0; led_irregular <= 0;
    end else if (e4 && rr_cnt == 2'd3) begin
        led_normal <= 0; led_tachy <= 0; led_brady <= 0; led_irregular <= 0;
        if      (irreg_c)   led_irregular <= 1;
        else if (tachy_d)   led_tachy     <= 1;
        else if (brady_d)   led_brady     <= 1;
        else                led_normal    <= 1;
    end
end
endmodule
