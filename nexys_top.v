// Board top for Nexys A7-100T (xc7a100tcsg324-1).  Set THIS as the top module in Vivado.
//   BTNC           = reset (press = reset, release = start)
//   SW1:SW0        = data block / mode :  00 tachy, 01 brady, 10 irregular, 11 normal
//   LED0 tachy, LED1 brady, LED2 irregular, LED3 normal   (the classifier result is shown continuously)
// Wrapper only - top_pt_system.v and all other files are unchanged.
module nexys_top (CLK100MHZ, btnc, sw0, sw1, led0, led1, led2, led3);
input  CLK100MHZ, btnc, sw0, sw1;
output led0, led1, led2, led3;

// reset: asserted immediately by the button, released synchronously to the clock
reg [1:0] rst_sync;
always @(posedge CLK100MHZ or posedge btnc) begin
    if (btnc) rst_sync <= 2'b00;
    else      rst_sync <= {rst_sync[0], 1'b1};
end
wire rst_n = rst_sync[1];

top_pt_system core (
    .clk(CLK100MHZ), .rst_n(rst_n),
    .btnc(1'b1),                         // old "latch LEDs" button: always latched -> LEDs follow the classifier
    .sw0(sw0), .sw1(sw1),
    .led_tachy(led0), .led_brady(led1), .led_irregular(led2), .led_normal(led3));
endmodule
