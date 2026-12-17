# FPGA-Based ECG Arrhythmia Detection System

Real-time ECG arrhythmia detection and classification in **Verilog HDL** on a **Nexys A7-100T (Artix-7 XC7A100T)** FPGA.
The design uses a **401-tap linear-phase FIR band-pass filter (0.5-40 Hz)**, the **Pan-Tompkins** QRS detection chain, an **adaptive threshold** R-peak detector and an **RR-interval classifier**. It labels the rhythm as **Tachycardia, Bradycardia, Irregular or Normal** and shows the result on the board LEDs. The design was tested on all 48 records of the **MIT-BIH Arrhythmia Database** (360 Hz).

> **Disclaimer:** this is an academic prototype for learning and screening-style alerts. It is **not a medical device** and must not be used for diagnosis.

--- 

## Table of contents
1. [Key features](#key-features)
2. [Results](#results)
3. [System architecture](#system-architecture)
4. [How each block works](#how-each-block-works)
5. [Repository structure](#repository-structure)
6. [Requirements](#requirements)
7. [How to simulate](#how-to-simulate)
8. [How to run on the FPGA board](#how-to-run-on-the-fpga-board)
9. [Using your own ECG data](#using-your-own-ecg-data)
10. [How the results were verified](#how-the-results-were-verified)
11. [Future work](#future-work)
12. [References](#references)
13. [Author](#author)

---

## Key features
- Fully hardware pipeline, **no PC, CPU or cloud needed** at run time.
- **Linear-phase (symmetric) FIR band-pass filter**, 401 taps, 0.5-40 Hz, Q15 coefficients: removes baseline wander and high-frequency noise without distorting the QRS shape.
- Pan-Tompkins chain: derivative, squaring, 150 ms moving-window integrator (MWI).
- **Adaptive threshold** (SPKI / NPKI) that follows changes in signal amplitude.
- **RR-interval classifier** using the last 3 RR intervals (4 heartbeats).
- Four LEDs, one per class; two switches select the test signal; one button resets the system.
- MATLAB models of the pipeline, Verilog testbenches, and a ready-to-use XDC for the Nexys A7-100T.

## Results
Tested on **all 48 records of the MIT-BIH Arrhythmia Database** (about 30 minutes each, 108,888 heartbeats). The first 10 s of each record are excluded (filter and threshold start-up).

**Patient-level result (arrhythmia or not)**

| | With arrhythmia | Without arrhythmia | Total |
|---|---|---|---|
| Correctly identified | 41 / 42 | 5 / 6 | 46 / 48 |
| Accuracy | 97.6 % | 83.3 % | **95.8 %** |

## System architecture

```mermaid
flowchart LR
  A["ECG samples<br/>MIT-BIH, 360 Hz<br/>(Block RAM)"] --> B["FIR band-pass<br/>401 taps, 0.5-40 Hz"]
  B --> C["Differentiator"]
  C --> D["Squaring"]
  D --> E["Moving window<br/>integrator (MWI)"]
  E --> F["Adaptive threshold<br/>R-peak detector"]
  F --> G["RR-interval<br/>classifier"]
  G --> H["LEDs:<br/>Tachy / Brady /<br/>Irregular / Normal"]
```

Module hierarchy:

```
nexys_top                      board wrapper (BTNC = reset)
└── top_pt_system              ECG ROM select + 360 Hz sample tick + glue
    ├── sim_bram               ECG sample memory (loads data2.mem)
    ├── pan_tompkins_processor FIR -> derivative -> squaring -> MWI
    │   └── fir_coef_rom       symmetric FIR coefficients (constants)
    ├── adaptive_threshold     SPKI / NPKI threshold, R-peak pulse
    └── arrhythmia_classifier  RR intervals -> 4 class flags
```

Sample timing: a 100 MHz clock is divided by 277,778 to give one 360 Hz sample tick (`sample_en`). In simulation (`SIMULATION` defined) a much faster tick is used so that runs finish quickly.

## How each block works

### 1. Input ECG samples (`sim_bram.v`, `data2.mem`)
`data2.mem` holds **4 blocks of 686 samples** (16-bit hex words, 2744 words in total). Each block is replayed in a loop:

| Switch SW1:SW0 | Block | Signal | LED lit |
|---|---|---|---|
| 00 | 0 | Tachycardia | LED0 |
| 01 | 1 | Bradycardia | LED1 |
| 10 | 2 | Irregular | LED2 |
| 11 | 3 | Normal | LED3 |

### 2. FIR band-pass filter (`pan_tompkins_processor.v`, `fir_coff_rom.v`)
- 401 taps, symmetric: `h[k] = h[400-k]`, so the phase is linear and the QRS shape is preserved. Sum of coefficients = 0 (no DC).
- Q15 coefficients. Group delay = 200 samples (0.56 s).
- Folded form: the two mirror samples are added first, then multiplied once, so only **201 multipliers** are needed instead of 401. It is written with plain `*` and `+`.
- The sum is captured `FIR_WAIT + 1` clocks after each new sample (16 in hardware, 1 in simulation). Samples arrive 277,778 clocks apart, so this is a **multicycle path** (set in `pins.xdc`).
- Response: about -32 dB at 0.1 Hz, -8 dB at 0.5 Hz (-6 dB at 0.59 Hz), flat (+-0.4 dB) from 1 to 30 Hz, -6 dB at 40 Hz and below -50 dB from 50 Hz.
- `fir_coff_rom.v` contains the module `fir_coef_rom` (file name and module name differ; this is fine for Vivado).

### 3. Differentiator, squaring, MWI
- Derivative: `y(n) = 2x(n) + x(n-1) - x(n-3) - 2x(n-4)` (emphasises the steep QRS slope).
- Squaring makes every value positive and enlarges large slopes.
- Moving-window integrator: `N = 54` samples (150 ms at 360 Hz), output scaled by `>> 6` and saturated to 32 bit.

### 4. Adaptive threshold and R-peak detector (`adaptive_threshold.v`)
The MWI output has one hump per heartbeat and smaller humps from T-waves and noise. Two running averages are kept:

- **SPKI**: average height of peaks accepted as heartbeats.
- **NPKI**: average height of peaks rejected as noise.

```
Threshold = NPKI + 0.25 * (SPKI - NPKI)

peak >  Threshold  ->  heartbeat (R-peak pulse):  SPKI = 0.875*SPKI + 0.125*peak
peak <= Threshold  ->  noise:                      NPKI = 0.875*NPKI + 0.125*peak
```

- A peak is confirmed when the MWI falls 12.5 % below its maximum.
- After a heartbeat, 200 ms (72 samples) are ignored (refractory period).
- Start-up: the first 480 samples are ignored (filter settling), then the biggest hump seen until sample 1500 (4.2 s) sets `SPKI = max/2`, `NPKI = 0`, `Threshold = max/8`. This is why the LEDs stay off for the first few seconds after reset.

### 5. RR-interval classifier (`arrhythmia_classifier.v`)
RR intervals are counted in samples between two R-peaks. The decision uses the last 3 RR intervals (RR_mean is their average). Heart rate: `HR (BPM) = 60 x 360 / RR (samples)`.

| Class | Condition (checked in this order) | Heart rate |
|---|---|---|
| Irregular | (RR_max - RR_min) > 25 % of RR_mean | varies |
| Tachycardia | RR_mean < 216 samples (0.6 s) | > 100 BPM |
| Bradycardia | RR_mean > 360 samples (1.0 s) | < 60 BPM |
| Normal | otherwise | 60-100 BPM |

The 25 % test is done without division as `(RR_max - RR_min) * 12 > RR1 + RR2 + RR3`. The decision logic is pipelined in 4 register stages so that it meets 100 MHz timing.

### 6. Board wrapper (`nexys_top.v`, `pins.xdc`)
BTNC is the reset (asserted at once, released synchronously). The classifier result drives LED0-LED3 continuously. `pins.xdc` also contains the multicycle-path constraints for the FIR and the squarer.

## Repository structure

| File | Description |
|---|---|
| `README.md` | This file |
| `A_Real_Time_QRS_Detection_Algorithm.pdf` | Reference paper: Pan and Tompkins (1985) |
| `ECG_Arrhythmia_Detection_using_Verilog_HDL_...pdf` | Reference paper: ECG arrhythmia detection using Verilog HDL |
| `FPGA-Based_Real-Time_Heart_Rate_Monitoring...pdf` | Reference paper: FPGA-based real-time heart rate monitoring |
| `ipfinalposter.pdf` | Project poster |
| `nexys_top.v` | Board top module (BTNC reset, LED outputs) |
| `top_pt_system.v` | System top: ECG ROM select, sample tick, module connections |
| `sim_bram.v` | ECG sample memory, loads `data2.mem` |
| `pan_tompkins_processor.v` | FIR band-pass, derivative, squaring, MWI |
| `fir_coff_rom.v` | FIR coefficients (module `fir_coef_rom`) |
| `adaptive_threshold.v` | SPKI / NPKI adaptive threshold and R-peak pulse |
| `arrhythmia_classifier.v` | RR-interval classifier, 4 class flags |
| `tb_top_system.v` | Testbench for `top_pt_system` (runs 4 modes, logs R-peaks, checks LEDs) |
| `tb_nexys_top.v` | Testbench for `nexys_top` (switches, reset, LEDs) |
| `pins.xdc` | Pin assignments, clock, multicycle constraints (Nexys A7-100T) |
| `data2.mem` | ECG samples used by the design (4 blocks x 686 samples) |
| `data.mem` | Alternative ECG sample file (the design loads `data2.mem` by default) |
| `waveform.vcd` | Waveform dump from the testbench simulation |
| `pan-tompkins_matlab_simulation.m` | MATLAB bit-accurate model: FIR, derivative, squaring, MWI, threshold, plots |
| `threshold-detection and classifier_matlab_simulation.m` | MATLAB model of threshold detection and classification |

## Requirements
- **Vivado 2019.1 or newer** (tested with 2019.1), for simulation and for building the bitstream.
- **Nexys A7-100T** board (device `xc7a100tcsg324-1`), USB cable.
- **MATLAB R2018b or newer** with the Signal Processing Toolbox (uses `freqz`, `xline`, `yline`).
- Optional: **Icarus Verilog** and **GTKWave** for command-line simulation and for viewing `waveform.vcd`.

## How to simulate

### A. Vivado simulation
1. Create a new RTL project for part `xc7a100tcsg324-1`.
2. **Design sources:** add `nexys_top.v`, `top_pt_system.v`, `sim_bram.v`, `pan_tompkins_processor.v`, `fir_coff_rom.v`, `adaptive_threshold.v`, `arrhythmia_classifier.v` and **`data2.mem`**. (The memory file must be a project source or in the simulation directory, otherwise the ROM stays empty.)
3. **Simulation sources:** add `tb_top_system.v` (and `tb_nexys_top.v` if you want the board-level test).
4. **Settings > Simulation > Verilog options:** add the define **`SIMULATION`**. This turns on the fast sample tick. (Never define it for synthesis.)
5. Set the testbench as the simulation top and run **Run Simulation > Run Behavioral Simulation**, then run until the testbench finishes (`run all`).
6. Expected result: the console prints every detected R-peak with its RR interval, then for each mode the LED state and `PASS`, ending with `TOTAL FAILS = 0`.

| Mode (SW1 SW0) | Expected LED |
|---|---|
| 00 | tachycardia |
| 01 | bradycardia |
| 10 | irregular |
| 11 | normal |

### B. Icarus Verilog + GTKWave (command line)
Put `data2.mem` in the folder you run from, then:

```bash
iverilog -DSIMULATION -o sim tb_top_system.v top_pt_system.v sim_bram.v \
         pan_tompkins_processor.v fir_coff_rom.v adaptive_threshold.v arrhythmia_classifier.v
vvp sim
gtkwave waveform.vcd
```

`waveform.vcd` in this repository was produced by the testbench. Open it with GTKWave (GitHub cannot display it) and add the signals `sample_en`, `mwi_to_threshold`, `r_peak_detected` and the four LEDs.

### C. MATLAB
1. Open `pan-tompkins_matlab_simulation.m` in MATLAB and press **Run** in the editor. (The file name contains hyphens, so do not call it by typing the name in the command window.)
2. It prints the filter gain, plots the frequency response, every pipeline stage, and a figure with `mwi_out`, the threshold line, SPKI / NPKI and the `r_peak_pulse`.
3. `NLOOPS` (default 12) repeats the 686-sample block; the detector needs more than 1500 samples to lock. The x-axis is the sample number (time in seconds = sample / 360).
4. Run `threshold-detection and classifier_matlab_simulation.m` the same way for the threshold and classification model.

## How to run on the FPGA board
1. Create a Vivado project for `xc7a100tcsg324-1` and add the design sources and `data2.mem` (as in the simulation steps, but **do not** define `SIMULATION`).
2. Set **`nexys_top`** as the top module.
3. Add **`pins.xdc`** as the constraints file.
4. Run **Synthesis**, **Implementation** and **Generate Bitstream**.
5. Check the timing summary: the worst negative slack (WNS) should be **0 or higher**.
6. Connect the board, open **Hardware Manager**, and program the device.
7. Using the board:

| Control | Function |
|---|---|
| **BTNC** | Reset |
| **SW1, SW0** | Select the ECG block: 00 tachycardia, 01 bradycardia, 10 irregular, 11 normal |
| **LED0** | Tachycardia |
| **LED1** | Bradycardia |
| **LED2** | Irregular |
| **LED3** | Normal |

- After a reset the LEDs stay off for roughly **5-10 seconds** (the detector first trains for 4.2 s, then needs 4 heartbeats).
- **After changing the switches, press BTNC** so the detector learns the new signal.

Pin map used in `pins.xdc`: clock E3, BTNC N17, SW0 J15, SW1 L16, LED0 H17, LED1 K15, LED2 J13, LED3 N14.

## Using your own ECG data
`sim_bram.v` loads `data2.mem`, which must contain **4 blocks of 686 samples**, one 16-bit hexadecimal value per line (4 hex digits). The values are raw ECG ADC samples (MIT-BIH uses 0-2047 with the baseline near 1024). The block order is tachycardia, bradycardia, irregular, normal. Each block is replayed in a loop, so choose segments whose end and start have similar levels.

To use a different block length, change the `686` constants and the base addresses in `top_pt_system.v` and the memory size in `sim_bram.v`. The MATLAB model reads its ECG data from the hexadecimal table at the top of the file, so replace that table with your own samples to test other signals.

The MIT-BIH database itself is **not** included in this repository; it can be downloaded from PhysioNet.

## How the results were verified
- **Verilog simulation:** the testbenches run all four modes, log every detected R-peak with its RR interval and check that the correct LED is lit (`TOTAL FAILS = 0`).
- **MATLAB model:** the whole chain (FIR band-pass, derivative, squaring, MWI, adaptive threshold) is modelled bit-accurately in MATLAB and plots every stage. Its detected R-peaks were checked against the Verilog simulation.
- **Full database:** the Verilog simulation output (`mwi_out` and the detected R-peaks) was compared sample by sample with a bit-accurate software model of the same design and was identical. That model was then run on all 48 MIT-BIH records, using the MIT-BIH annotations as ground truth, to obtain the accuracy numbers above.
- **Hardware:** the design was programmed to the Nexys A7-100T and each of the four modes gives the expected LED.

## Future work
- Accept a patient's ECG report as an image, extract the waveform with image processing, convert it to digital samples and run the same pipeline.
- Live ECG input (analog front end and ADC) instead of stored samples.
- A larger number of patients and a held-out test set.

## References
1. J. Pan and W. J. Tompkins, "A real-time QRS detection algorithm," *IEEE Trans. Biomed. Eng.*, vol. BME-32, no. 3, pp. 230-236, Mar. 1985.
2. E. V. N. Lakshmi, M. Niharika, K. Pooja, and B. Tejaswini, "ECG arrhythmia detection using Verilog HDL and Pan-Tompkins algorithm," *IJEDR*, vol. 14, no. 2, Apr. 2026.
3. P. A. Rani, T. Keerthi, M. C. Chinnaaiah, S. Varsha, S. Pragna, and Lokesh, "FPGA-based real-time heart rate monitoring and arrhythmia detection using Verilog," in *Proc. 2025 Global Conf. Inf. Technol. Commun. Netw. (GITCON)*, Belagavi, India, Aug. 2025, doi: 10.1109/GITCON65266.2025.11376850.

The three papers are included as PDF files in this repository.

## Author
**Tirth Andhariya** (202404001), Dhirubhai Ambani University
Mentor: Prof. Yash Agarwal
