// Pan-Tompkins style front end for fs = 360 Hz (MIT-BIH)
//
//   Stage 1  FIR band-pass 0.5 - 40 Hz  : NTAPS = 401 taps, SYMMETRIC coefficients (linear phase),
//                                         group delay 200 samples, DC gain = 0.
//                                         Plain parallel form: (x[n-k] + x[n-400+k]) * h[k], summed with +.
//                                         The sum is captured FIR_WAIT+1 clocks after valid_in (multicycle path, see .xdc).
//   Stage 2  5-point derivative         : y(n) = 2x(n) + x(n-1) - x(n-3) - 2x(n-4)   (the /8 of the old design
//                                         is dropped to keep resolution; it is absorbed in SCALE_SHIFT)
//   Stage 3  squaring
//   Stage 4  moving-window integrator   : N = 54 samples = 150 ms @ 360 Hz,  mwi_out = sum >> SCALE_SHIFT (saturated)
//
// Interface is identical to the old module.  valid_in must not come faster than every FIR_WAIT+4 clocks (4 clocks in simulation, 20 in hardware).
module pan_tompkins_processor (clk, rst_n, ecg_in, valid_in, mwi_out, valid_out);
input clk, rst_n, valid_in;
input signed [15:0] ecg_in;
output reg signed [31:0] mwi_out;
output reg valid_out;

parameter N           = 54;    // MWI length: 150 ms * 360 Hz
parameter SCALE_SHIFT = 6;     // mwi_out = (window sum) >> SCALE_SHIFT
parameter NTAPS       = 401;   // must match fir_coef_rom.v (odd)
`ifdef SIMULATION
parameter FIR_WAIT    = 1;     // simulation: 4 clocks per sample, so capture the FIR sum almost immediately
`else
parameter FIR_WAIT    = 16;    // hardware: the combinational FIR sum gets 16 clocks to settle (multicycle path in the .xdc)
`endif
localparam HALF       = (NTAPS-1)/2;
localparam COEF_SHIFT = 15;    // Q15 coefficients

integer i, k_i, j;

// =====================================================================================
// Stage 1 : symmetric FIR band-pass, plain parallel form (simple * and +)
//   y(n) = ( sum_{k=0}^{HALF-1} h[k] * ( x(n-k) + x(n-(NTAPS-1)+k) )  +  h[HALF] * x(n-HALF)  +  2^14 ) >>> 15
//   Because h[k] = h[NTAPS-1-k], the two mirror samples are added first -> HALF+1 multipliers instead of NTAPS.
// =====================================================================================
wire [16*(HALF+1)-1:0] h_flat;
fir_coef_rom u_coef (.coefs(h_flat));

reg signed [15:0] xs [0:NTAPS-1];        // xs[k] = x(n-k)
reg               fir_start;
reg               waiting;
reg        [5:0]  wcnt;
reg signed [23:0] fir_out;
reg               fir_done;
reg signed [39:0] s;                     // blocking temporary (combinational sum)
integer q;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < NTAPS; i = i + 1) xs[i] <= 0;
        fir_start <= 0; waiting <= 0; wcnt <= 0; fir_out <= 0; fir_done <= 0;
    end else begin
        fir_start <= 1'b0;
        fir_done  <= fir_start;
        // the xs[] registers change only when valid_in is 1; the sum is captured FIR_WAIT+1 clocks later
        if (valid_in) begin waiting <= 1'b1; wcnt <= 6'd1; end
        else if (waiting) begin
            if (wcnt == FIR_WAIT) begin fir_start <= 1'b1; waiting <= 1'b0; end
            else wcnt <= wcnt + 1'b1;
        end
        if (valid_in) begin
            for (i = NTAPS-1; i > 0; i = i - 1) xs[i] <= xs[i-1];
            xs[0] <= ecg_in;
        end
        if (fir_start) begin             // xs[] now holds x(n) ... x(n-NTAPS+1)
            s = 40'sd1 <<< (COEF_SHIFT-1);                                  // rounding offset
            for (q = 0; q < HALF; q = q + 1)
                s = s + $signed(h_flat[16*q +: 16]) * (xs[q] + xs[NTAPS-1-q]);
            s = s + $signed(h_flat[16*HALF +: 16]) * xs[HALF];
            fir_out <= s >>> COEF_SHIFT;
        end
    end
end

// =====================================================================================
// Stage 2 : derivative   (runs once per finished FIR output)
// =====================================================================================
reg signed [23:0] fd [0:3];              // fd[m] = y(n-1-m)
reg signed [23:0] diff_out;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        for (k_i = 0; k_i <= 3; k_i = k_i + 1) fd[k_i] <= 0;
        diff_out <= 0;
    end else if (fir_done) begin
        for (k_i = 3; k_i > 0; k_i = k_i - 1) fd[k_i] <= fd[k_i-1];
        fd[0]    <= fir_out;
        diff_out <= (fir_out <<< 1) + fd[0] - fd[2] - (fd[3] <<< 1);
    end
end

// =====================================================================================
// Stage 3 : squaring
// =====================================================================================
reg signed [47:0] squared_out;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) squared_out <= 0;
    else if (fir_done) squared_out <= diff_out * diff_out;
end

// =====================================================================================
// Stage 4 : moving-window integrator
// =====================================================================================
reg signed [47:0] delay_line [0:N-1];
reg signed [55:0] accumulator;
wire signed [55:0] scaled = accumulator >>> SCALE_SHIFT;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        accumulator <= 0;
        for (j = 0; j < N; j = j + 1) delay_line[j] <= 0;
        mwi_out   <= 0;
        valid_out <= 0;
    end else if (fir_done) begin
        accumulator <= accumulator + squared_out - delay_line[N-1];
        for (j = N-1; j > 0; j = j - 1) delay_line[j] <= delay_line[j-1];
        delay_line[0] <= squared_out;
        // saturate instead of wrapping
        mwi_out   <= (scaled > 56'sd2147483647) ? 32'sh7FFFFFFF : scaled[31:0];
        valid_out <= 1;
    end else begin
        valid_out <= 0;
    end
end
endmodule
