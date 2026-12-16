// Adaptive threshold / R-peak detector, fs = 360 Hz.
// Implements the Pan-Tompkins rules:
//   SPKI = 0.125*PEAK + 0.875*SPKI   (signal peak)       NPKI = 0.125*PEAK + 0.875*NPKI   (noise peak)
//   THRESHOLD_I1 = NPKI + 0.25*(SPKI - NPKI)
// Start-up (scale independent, so it works for 16-bit full-scale ROM data and for 11-bit MIT-BIH data):
//   1) WARMUP samples are ignored (filter start-up transient)
//   2) the rest of the TRAIN_SAMPLES window learns the largest MWI hump -> SPKI = max/2, NPKI = 0
// Peak finding: a hump is a peak once the MWI has fallen 12.5 % below its running maximum,
// so tiny ripples on the rising slope are not mistaken for peaks.
//
// CHANGED vs. old version (only because the 401-tap FIR has a 401-sample start-up transient):
//   WARMUP        100 -> 480    (> 401 FIR + 5 derivative + 54 MWI samples)
//   TRAIN_SAMPLES 720 -> 1500   (leaves 1020 samples = 2.8 s of training after the warm-up)
//   idx           [9:0] -> [10:0]   (TRAIN_SAMPLES must be <= 2047)
// The detection algorithm itself is unchanged.
module adaptive_threshold (clk, rst_n, mwi_in, valid_in, r_peak_pulse);
parameter REFRACTORY    = 72;     // 200 ms * 360 Hz
parameter WARMUP        = 480;    // > FIR(401) + derivative(5) + MWI(54)
parameter TRAIN_SAMPLES = 1500;   // 4.2 s * 360 Hz  (must be <= 2047)

input clk, rst_n, valid_in;
input signed [31:0] mwi_in;
output reg r_peak_pulse;          // exactly one clk wide

reg [31:0] spki, npki, threshold_i1, train_max;
reg [7:0]  refractory_cnt;
reg [10:0] idx;                   // samples since reset (saturates at TRAIN_SAMPLES)
reg        locked;                // training finished
reg        tracking;              // following a hump of the MWI
reg [31:0] pk, m1;

wire [31:0] x       = mwi_in[31] ? 32'd0 : mwi_in[31:0];   // MWI is never negative
wire        falling = x < (pk - (pk >> 3));                 // 12.5 % below the maximum -> peak confirmed
wire        warm    = (idx < WARMUP);

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        spki <= 0; npki <= 0; threshold_i1 <= 32'hFFFFFFFF; train_max <= 0;
        refractory_cnt <= 0; idx <= 0; locked <= 0; tracking <= 0; pk <= 0; m1 <= 0;
        r_peak_pulse <= 0;
    end else begin
        r_peak_pulse <= 0;                                  // default: 1-clk pulse
        if (valid_in) begin
            m1 <= x;
            if (idx != TRAIN_SAMPLES)  idx <= idx + 1;
            if (refractory_cnt != 0)   refractory_cnt <= refractory_cnt - 1;

            // ---------- hump tracking ----------
            if (warm) tracking <= 0;
            else if (!tracking) begin
                if (x > m1) begin tracking <= 1; pk <= x; end      // signal started rising
            end else if (x >= pk) begin
                pk <= x;                                           // still climbing
            end else if (falling) begin                            // peak confirmed, value = pk
                tracking <= 0;
                if (!locked) begin
                    if (pk > train_max) train_max <= pk;           // training: remember biggest hump
                end else if (refractory_cnt == 0) begin
                    if (pk > threshold_i1) begin                   // QRS (signal peak)
                        r_peak_pulse   <= 1;
                        refractory_cnt <= REFRACTORY;
                        spki <= (spki - (spki >> 3)) + (pk >> 3);
                    end else begin                                 // noise peak
                        npki <= (npki - (npki >> 3)) + (pk >> 3);
                    end
                end                                                // inside refractory: ignored
            end

            // ---------- thresholds ----------
            if (locked)
                threshold_i1 <= (spki > npki) ? npki + ((spki - npki) >> 2) : npki;
            else if (idx == TRAIN_SAMPLES && train_max != 0) begin // end of training
                locked       <= 1;
                spki         <= train_max >> 1;
                npki         <= 0;
                threshold_i1 <= train_max >> 3;
            end
        end
    end
end
endmodule
