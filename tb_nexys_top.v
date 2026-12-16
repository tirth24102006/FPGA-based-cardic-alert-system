`timescale 1ns/1ps
module tb_nexys;
reg clk=0, btnc=0, sw0=0, sw1=0; always #5 clk=~clk;
wire led0, led1, led2, led3;
nexys_top dut (.CLK100MHZ(clk),.btnc(btnc),.sw0(sw0),.sw1(sw1),.led0(led0),.led1(led1),.led2(led2),.led3(led3));
integer errors=0;
task run(input s1, input s0, input [3:0] expect_leds); // {led3 normal, led2 irregular, led1 brady, led0 tachy}
begin
    sw1=s1; sw0=s0; btnc=1; #200; btnc=0;
    #(686*40*12);
    $display("SW1SW0=%b%b  LED3..0 = %b%b%b%b   %s", s1,s0, led3,led2,led1,led0, ({led3,led2,led1,led0}===expect_leds)?"PASS":"FAIL");
    if ({led3,led2,led1,led0}!==expect_leds) errors=errors+1;
end
endtask
initial begin
    run(0,0,4'b0001);   // tachy      -> LED0
    run(0,1,4'b0010);   // brady      -> LED1
    run(1,0,4'b0100);   // irregular  -> LED2
    run(1,1,4'b1000);   // normal     -> LED3
    $display("TOTAL FAILS = %0d", errors); $finish;
end
endmodule
