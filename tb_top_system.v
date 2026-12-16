`timescale 1ns / 1ps
// Runs all four ECG blocks (sw1:sw0 = 00,01,10,11), prints every detected R-peak with its RR
// interval in samples, then presses BTNC and checks the LED.
// Compile with -DSIMULATION   (add -DDUMP if you want waveform.vcd; it is big).
// CHANGED vs. old version: run time now follows uut.SIM_DIV (clocks per sample) instead of a fixed 40 ns/sample.
module tb_top_system;
reg clk, rst_n, btnc, sw0, sw1;
wire led_normal, led_tachy, led_brady, led_irregular;
top_pt_system uut (.clk(clk),.rst_n(rst_n),.btnc(btnc),.sw0(sw0),.sw1(sw1),
    .led_normal(led_normal),.led_tachy(led_tachy),.led_brady(led_brady),.led_irregular(led_irregular));

initial clk = 1'b0;
always #5 clk = ~clk;                                   // 100 MHz

// R-peak log (time in samples since reset)
integer sample_no, last_peak;
always @(posedge clk) if (!rst_n) begin sample_no <= 0; last_peak <= -1; end
                      else if (uut.sample_en) sample_no <= sample_no + 1;
always @(posedge clk) if (rst_n && uut.r_peak_detected && !uut.classifier_core.r_peak_pulse_d1) begin
    $display("   R-peak at sample %0d  (RR = %0d)", sample_no, (last_peak < 0) ? 0 : sample_no - last_peak);
    last_peak <= sample_no;
end

integer errors;
task run_mode(input s1, input s0, input [8*10-1:0] name, input [3:0] expect_flags); // {tachy,brady,irreg,normal}
begin
    rst_n = 1'b0; btnc = 1'b0; sw1 = s1; sw0 = s0; #100;
    rst_n = 1'b1;
    $display("=== mode sw1sw0=%b%b (%0s) ===", s1, s0, name);
    #(686*uut.SIM_DIV*10*12);                           // 12 loops of the 686-sample block
    btnc = 1'b1; #100; btnc = 1'b0; #100;
    $display("   LEDs: tachy=%b brady=%b irregular=%b normal=%b", led_tachy, led_brady, led_irregular, led_normal);
    if ({led_tachy, led_brady, led_irregular, led_normal} === expect_flags) $display("   PASS");
    else begin $display("   FAIL (expected %b)", expect_flags); errors = errors + 1; end
end
endtask

initial begin
`ifdef DUMP
    $dumpfile("dump.vcd"); $dumpvars(0, tb_top_system);
`endif
    errors = 0; rst_n = 1'b1; btnc = 1'b0; sw0 = 0; sw1 = 0;
    run_mode(0,0,"block0",    4'b1000);
    run_mode(0,1,"block1",    4'b0100);
    run_mode(1,0,"block2",    4'b0010);
    run_mode(1,1,"block3",    4'b0001);
    $display("TOTAL FAILS = %0d", errors);
    $finish;
end
endmodule
