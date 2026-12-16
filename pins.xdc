## ===============================================================
##  Nexys A7-100T  (xc7a100tcsg324-1)   -  top module: nexys_top
##  BTNC = reset | SW1:SW0 = mode (00 tachy, 01 brady, 10 irregular, 11 normal)
##  LED0 tachy | LED1 brady | LED2 irregular | LED3 normal
## ===============================================================

## ---- 100 MHz clock ----
set_property -dict { PACKAGE_PIN E3  IOSTANDARD LVCMOS33 } [get_ports CLK100MHZ]
create_clock -period 10.000 -name sys_clk_pin -waveform {0 5} [get_ports CLK100MHZ]

## ---- BTNC = reset ----
set_property -dict { PACKAGE_PIN N17 IOSTANDARD LVCMOS33 } [get_ports btnc]

## ---- Switches (SW0, SW1) ----
set_property -dict { PACKAGE_PIN J15 IOSTANDARD LVCMOS33 } [get_ports sw0]
set_property -dict { PACKAGE_PIN L16 IOSTANDARD LVCMOS33 } [get_ports sw1]

## ---- LEDs ----
set_property -dict { PACKAGE_PIN H17 IOSTANDARD LVCMOS33 } [get_ports led0]   ;# tachy
set_property -dict { PACKAGE_PIN K15 IOSTANDARD LVCMOS33 } [get_ports led1]   ;# brady
set_property -dict { PACKAGE_PIN J13 IOSTANDARD LVCMOS33 } [get_ports led2]   ;# irregular
set_property -dict { PACKAGE_PIN N14 IOSTANDARD LVCMOS33 } [get_ports led3]   ;# normal

## ---- Slow / asynchronous board inputs and outputs: no timing check ----
set_false_path -from [get_ports {btnc sw0 sw1}]
set_false_path -to   [get_ports {led0 led1 led2 led3}]

## ---- Multicycle paths (the design gets one new ECG sample every 277 778 clocks) ----
## FIR: xs[] registers change only when valid_in = 1; the 401-tap sum is captured FIR_WAIT+1 = 17 clocks later.
set_multicycle_path -setup 16 -from [get_cells -hier -filter {NAME =~ *processor_core/xs_reg* && REF_NAME =~ FD*}] -to [get_cells -hier -filter {NAME =~ *processor_core/fir_out_reg* && REF_NAME =~ FD*}]
set_multicycle_path -hold  15 -from [get_cells -hier -filter {NAME =~ *processor_core/xs_reg* && REF_NAME =~ FD*}] -to [get_cells -hier -filter {NAME =~ *processor_core/fir_out_reg* && REF_NAME =~ FD*}]
## Squarer (24x24 multiply): diff_out is stable for the whole sample period.
set_multicycle_path -setup 4  -from [get_cells -hier -filter {NAME =~ *processor_core/diff_out_reg* && REF_NAME =~ FD*}] -to [get_cells -hier -filter {NAME =~ *processor_core/squared_out_reg* && REF_NAME =~ FD*}]
set_multicycle_path -hold  3  -from [get_cells -hier -filter {NAME =~ *processor_core/diff_out_reg* && REF_NAME =~ FD*}] -to [get_cells -hier -filter {NAME =~ *processor_core/squared_out_reg* && REF_NAME =~ FD*}]

## ---- Configuration ----
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
