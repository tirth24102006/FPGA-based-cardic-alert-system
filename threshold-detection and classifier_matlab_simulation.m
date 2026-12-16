%% Bit-accurate MATLAB model of pan_tompkins_processor.v
%  Stage 1: 401-tap symmetric FIR band-pass 0.5-40 Hz (Q15, folded MAC)
%  Stage 2: 5-point derivative  2x(n)+x(n-1)-x(n-3)-2x(n-4)   (no /8)
%  Stage 3: squaring
%  Stage 4: moving-window integrator N=54, >> SCALE_SHIFT, saturated to int32
clear; clc;

hexDataStr = [
"0407 046A 0472 048B 048C 0435 0449 03D1 0444 058F";
"0535 0547 04A2 03D6 04F3 0522 053D 04CA 04BD 0459";
"04A1 049A 0587 04FE 0569 051C 0443 05AF 04EF 0522";
"052C 054A 046E 0416 0359 03D9 0561 0790 0C8D 1320";
"1E0B 2BD7 3CC0 4CC4 5867 5CAF 58DA 4D07 3BFE 2C33";
"1CE0 128D 0BA2 0763 048E 038F 03AB 03D3 047D 07BD";
"05A5 0512 04CA 04AD 04C2 0534 0570 062D 03A4 0582";
"0593 05FE 06E5 06EB 0744 0793 072D 080A 0863 091C";
"09B9 0ABF 0B48 0B57 0B68 0B93 0D82 0E33 0F06 1051";
"108E 105E 1184 1274 140A 1406 1533 1598 1656 15CE";
"15C4 1712 1846 18B6 18E3 1810 175E 17EE 17C2 17BF";
"178C 174F 15A0 14B8 1474 1418 137E 12E2 1261 118B";
"1033 0F5B 0F0B 0D85 0D28 0C9A 0B5D 0A67 0A08 092D";
"094D 06E6 0858 0863 06EE 06B1 06A8 0650 06BE 0668";
"0614 0507 0459 0474 04D9 057B 053A 04D9 0476 0492";
"03F6 04FA 045B 04B6 0506 047F 03AA 03DE 03EB 04D7";
"04F1 0461 0465 03C0 03BC 03FD 0425 04C1 04B5 0454";
"041C 0352 02D6 0347 039B 03AA 046D 0651 0A16 1170";
"1C3A 2B5A 3AFB 49AA 544B 5844 54D9 49B3 39D2 2A59";
"1C17 1108 0970 04E7 0385 02D4 0260 02FD 02DE 0345";
"0355 02E7 03C9 0416 0392 0319 037C 037E 0385 034C";
"04BA 04C2 0495 04A2 0466 0568 05EB 0676 0748 0768";
"06FD 07BB 083B 08B8 0A22 0B5C 0B88 0C98 0D20 0D27";
"0E82 102E 105C 10CF 115A 115C 11EE 1354 1412 1517";
"1595 1530 154D 1552 157B 15D9 168A 164B 15F9 1586";
"14F0 13DC 13CF 13D1 1371 12D7 1114 1042 0FC8 0FB0";
"0F5A 0DE9 0D42 0BE8 0B69 0A78 09AA 091D 08C5 081B";
"06B3 06DF 08B8 0CE6 1466 1EC8 2CE0 3BFE 4B93 56C5";
"59BC 5641 4B9F 3B8B 2A1D 1C46 101B 09DD 0548 0383";
"031A 02C3 02C4 02B0 02B1 03AC 03F0 0407 03E2 037E";
"0343 017A 03EB 044D 0508 04A9 04C2 04C8 0440 0513";
"067B 0634 0751 06A7 0744 071A 07FC 090B 09F1 0B30";
"0B8B 0BE2 0C2B 0D8B 0E78 0F5E 0FC7 10F0 114C 1190";
"1287 138C 142E 153A 157E 158B 155D 1594 1647 1743";
"17D9 16C1 1606 15B3 1521 1521 155D 14AC 1499 13B6";
"12E9 1224 1147 1158 0FEB 0F72 0E58 0D45 0C7C 0B5F";
"0BBB 0B3F 0A5F 0990 0814 06B9 0718 08AE 0704 0655";
"060A 061E 0527 04D5 0492 0524 0566 04F9 0416 03DF";
"0348 03A5 044E 0426 0432 046F 037B 03A2 036E 0387";
"0443 042F 0358 0340 0351 041B 03C5 0458 04B4 0462";
"03CB 0440 042F 0337 04CF 04DC 04DE 0432 0427 0487";
"04C1 0532 0530 0510 04BA 03AB 04C5 044D 04BF 04F8";
"0513 03DC 044F 03A2 03E9 03FF 0462 053B 0495 0454";
"0416 03D9 045F 048A 04FA 0416 0455 0481 04A3 04EC";
"0507 048F 04DE 0419 037C 0308 04AB 0778 0B77 11B8";
"1B8C 27FA 36AF 452C 4F94 537A 4FC0 44B3 3615 2787";
"1A39 1112 09F6 0740 04A9 0437 027B 030B 04B6 04D3";
"051E 04ED 049E 0489 041A 04CD 05CA 05AD 055B 055F";
"058C 0545 05C7 06A7 0748 07B4 071F 074D 07DA 077E";
"0915 09FD 0A50 0A4E 0B0A 0BBF 0C1E 0D0E 0E2F 0F8F";
"0FE6 0FD0 0FE8 10A9 120A 130F 13FE 13DC 145A 14C8";
"1475 1687 1697 16F2 1644 1608 1665 1635 1524 1688";
"1648 15BE 1451 13ED 12F4 12FC 132F 125F 11C5 1041";
"0EDA 0E37 0DD4 0D65 0C4A 0BE2 0B9C 0C62 1093 1785";
"21E8 3003 3F2B 4E78 5944 5C33 5802 4CCA 3D12 2D20";
"1E25 1414 0B79 06B3 04B0 0551 0514 0506 043A 044C";
"0410 0529 0506 0633 05B6 0526 056C 0423 04DC 0587";
"0686 06BF 066C 0585 0601 0635 07BC 07E0 08C1 096C";
"08D8 095D 0995 0AA9 0BAD 0C80 0D0C 0D38 0E6D 0E41";
"0F9B 1090 10DA 129E 12B6 1278 133C 13C0 155B 1691";
"16D4 15F8 15B4 1684 1732 1706 17A2 16A8 1698 1614";
"1529 14DD 1503 1453 13A8 135A 120E 1096 1058 0F87";
"0F8A 0EAE 0DA0 0C4C 0B8F 0AB5 0AF7 0A02 0924 09A3";
"0746 07B0 0637 06CA 0639 0664 05D7 052A 04BC 03EC";
"0445 03EB 0435 042E 03EC 03E2 02D9 02DE 0312 03A1";
"0407 034E 030A 02A2 02E3 0275 03BF 0406 033B 031D";
"027D 0320 0346 0477 039A 0344 030C 026A 02D4 0318";
"03B4 03CD 037B 03C1 031F 030A 0280 0300 0363 0382";
"0298 0362 02A8 0320 0374 040F"
];
tokens      = split(join(hexDataStr));
ecg_one     = hex2dec(tokens)';               % one 686-sample block
NLOOPS      = 12;                             % block repeated like the testbench (the detector needs >1500 samples to lock; 1 = single block)
ecg_stream  = repmat(ecg_one, 1, NLOOPS);
n_data      = length(ecg_stream);             % real samples (before padding)
FLUSH       = 300;                            % > FIR group delay (200) so the last beats come out
ecg_stream  = [ecg_stream, zeros(1, FLUSH)];  % zero-pad to flush the pipeline
num_samples = length(ecg_stream);

%% ---------------- Parameters (same as the Verilog module) ----------------
FS          = 360;
N           = 54;      % MWI length
SCALE_SHIFT = 6;
NTAPS       = 401;
HALF        = (NTAPS-1)/2;   % 200
COEF_SHIFT  = 15;            % Q15
% adaptive_threshold.v parameters
REFRACTORY    = 72;          % 200 ms
WARMUP        = 480;
TRAIN_SAMPLES = 1500;

%% ---------------- FIR coefficients (exact copy of fir_coef_rom.v, Q15) ----------------
% rom(k+1) = ROM[k] for k = 0..200.  h[k] = h[400-k], h[200] is the centre tap.
rom = [ ...
    -53 -54 -55 -57 -58 -59 -58 -56 -55 -55 ...
    -56 -58 -61 -63 -63 -61 -59 -56 -56 -58 ...
    -62 -66 -68 -68 -65 -61 -58 -57 -59 -65 ...
    -70 -74 -73 -69 -63 -58 -57 -60 -68 -75 ...
    -80 -79 -73 -65 -58 -56 -61 -70 -80 -86 ...
    -85 -77 -66 -57 -55 -61 -73 -86 -94 -92 ...
    -82 -67 -55 -52 -60 -76 -92 -102 -100 -86 ...
    -68 -53 -49 -59 -78 -99 -111 -108 -91 -68 ...
    -49 -44 -56 -81 -107 -121 -118 -96 -67 -44 ...
    -37 -53 -83 -115 -133 -128 -102 -66 -37 -29 ...
    -48 -85 -124 -146 -140 -108 -64 -28 -19 -42 ...
    -87 -135 -162 -154 -115 -61 -17 -6 -33 -89 ...
    -147 -180 -171 -123 -56 -3 11 -23 -90 -161 ...
    -202 -191 -131 -50 15 32 -9 -92 -179 -228 ...
    -215 -142 -42 39 61 10 -93 -201 -263 -246 ...
    -156 -30 71 99 35 -94 -231 -310 -289 -174 ...
    -13 118 154 73 -95 -274 -378 -353 -201 13 ...
    191 242 133 -96 -344 -493 -460 -247 62 323 ...
    406 250 -96 -484 -729 -691 -349 175 650 831 ...
    570 -97 -932 -1560 -1599 -809 794 2913 5038 6607 ...
    7184 ];
assert(numel(rom) == HALF+1, 'ROM must have 201 entries');

hq   = [rom, fliplr(rom(1:end-1))];  % full 401 symmetric taps (integers, Q15)
coef = int64(rom);                   % coef(k+1) = h[k], used by the folded MAC
fprintf('sum(h) = %d  (DC gain = %.6f)\n', sum(hq), sum(hq)/2^COEF_SHIFT);

%% ---------------- Frequency response of the 401-tap FIR ----------------
hq_d   = double(hq) / 2^COEF_SHIFT;
[H, f] = freqz(hq_d, 1, 2^16, FS);               % f in Hz, 0 .. FS/2
magdB  = 20*log10(abs(H) + eps);

pk      = max(magdB);
in3     = find(magdB >= pk - 3);
in6     = find(magdB >= pk - 6);
fprintf('Peak gain: %.2f dB at %.2f Hz\n', pk, f(find(magdB == pk, 1)));
fprintf('-3 dB band: %.2f Hz to %.2f Hz\n', f(in3(1)), f(in3(end)));
fprintf('-6 dB band: %.2f Hz to %.2f Hz\n', f(in6(1)), f(in6(end)));

figure('Position', [200, 200, 900, 700]);
subplot(3,1,1);
plot(f, magdB, 'LineWidth', 1.3); grid on; xlim([0 FS/2]); ylim([-100 5]);
yline(pk-3, 'r--', '-3 dB'); yline(pk-6, 'm--', '-6 dB');
xline(0.5, 'k:'); xline(40, 'k:');
title('Magnitude response (dB), 401-tap FIR'); xlabel('Frequency (Hz)'); ylabel('dB');

subplot(3,1,2);
plot(f, abs(H), 'LineWidth', 1.3); grid on; xlim([0 80]);
yline(max(abs(H))/sqrt(2), 'r--', '-3 dB'); xline(40, 'k:');
title('Linear magnitude, 0-80 Hz (high cutoff)'); xlabel('Frequency (Hz)'); ylabel('|H|');

subplot(3,1,3);
plot(f, abs(H), 'LineWidth', 1.3); grid on; xlim([0 5]);
yline(max(abs(H))/sqrt(2), 'r--', '-3 dB'); xline(0.5, 'k:');
title('Linear magnitude, 0-5 Hz (low cutoff)'); xlabel('Frequency (Hz)'); ylabel('|H|');

%% ---------------- State ----------------
xhist       = zeros(1, NTAPS, 'int64');   % xhist(1)=x[n], xhist(k+1)=x[n-k]; zeros = initial state
fd          = zeros(1, 4,  'int64');      % fd(m+1) = y(n-1-m)
diff_out    = int64(0);
squared_out = int64(0);
accumulator = int64(0);
delay_line  = zeros(1, N, 'int64');
mwi_out     = int64(0);

history_fir    = zeros(1, num_samples);
history_diff   = zeros(1, num_samples);
history_square = zeros(1, num_samples);
history_mwi    = zeros(1, num_samples);

kk = 0:HALF;                          % tap index k

% adaptive_threshold state (same names as the Verilog)
spki = int64(0); npki = int64(0); thr = int64(4294967295); tmax = int64(0);
refc = int64(0); idx = int64(0); locked = false; trk = false; pk = int64(0); m1 = int64(0);
history_thr    = nan(1, num_samples);   % threshold_i1 (shown only after the detector has locked)
history_spki   = nan(1, num_samples);
history_npki   = nan(1, num_samples);
history_pulse  = zeros(1, num_samples); % r_peak_pulse (1 at the sample where it fires)

%% ---------------- Sample loop (one iteration = one valid_in) ----------------
for t = 1:num_samples
    ecg_in = int64(int16(ecg_stream(t)));            % 16-bit signed input

    % ---- Stage 1: folded symmetric FIR ----
    xhist = [ecg_in, xhist(1:end-1)];
    a = xhist(kk + 1);                % x[n-k]
    b = xhist(NTAPS - kk);            % x[n-(NTAPS-1-k)]
    b(end) = 0;                       % centre tap uses the sample only once
    sum_r = a + b;                    % 17-bit fold
    prod  = sum_r .* coef;            % 33-bit products
    acc   = wrap_signed(sum(prod) + bitshift(int64(1), COEF_SHIFT-1), 40);  % rounding offset, 40-bit acc
    fir_out = wrap_signed(idivide(acc, bitshift(int64(1), COEF_SHIFT), 'floor'), 24);  % >>> 15, 24-bit reg

    % ---- Stages 2-4: all registers update on fir_done using OLD values ----
    % Stage 4 (uses old squared_out / old accumulator)
    scaled = idivide(accumulator, bitshift(int64(1), SCALE_SHIFT), 'floor');  % >>> SCALE_SHIFT
    if scaled > int64(2147483647)
        mwi_new = int64(2147483647);                 % saturate
    else
        mwi_new = wrap_signed(scaled, 32);           % scaled[31:0]
    end
    acc_new = wrap_signed(accumulator + squared_out - delay_line(N), 56);
    dl_new  = [squared_out, delay_line(1:N-1)];

    % Stage 3 (uses old diff_out)
    sq_new = wrap_signed(diff_out * diff_out, 48);

    % Stage 2
    diff_new = wrap_signed(2*fir_out + fd(1) - fd(3) - 2*fd(4), 24);
    fd_new   = [fir_out, fd(1:3)];

    % commit (non-blocking assignment semantics)
    mwi_out     = mwi_new;
    accumulator = acc_new;
    delay_line  = dl_new;
    squared_out = sq_new;
    diff_out    = diff_new;
    fd          = fd_new;

    history_fir(t)    = double(fir_out);
    history_diff(t)   = double(diff_out);
    history_square(t) = double(squared_out);
    history_mwi(t)    = double(mwi_out);

    % ---- Adaptive threshold / R-peak detector (copy of adaptive_threshold.v, runs on valid_out) ----
    x       = max(mwi_out, int64(0));
    warm    = idx < WARMUP;
    falling = x < (pk - bitshift(pk, -3));            % 12.5 % below the running maximum
    n_idx = idx;  if idx ~= TRAIN_SAMPLES, n_idx = idx + 1; end
    n_ref = refc; if refc ~= 0,            n_ref = refc - 1; end
    n_trk = trk; n_pk = pk; n_tmax = tmax; n_spki = spki; n_npki = npki; n_thr = thr; n_locked = locked;
    pulse = 0;
    if warm
        n_trk = false;
    elseif ~trk
        if x > m1, n_trk = true; n_pk = x; end        % signal started rising
    elseif x >= pk
        n_pk = x;                                     % still climbing
    elseif falling                                    % peak confirmed, value = pk
        n_trk = false;
        if ~locked
            if pk > tmax, n_tmax = pk; end            % training: remember biggest hump
        elseif refc == 0
            if pk > thr                               % QRS (signal peak)
                pulse  = 1;
                n_ref  = int64(REFRACTORY);
                n_spki = (spki - bitshift(spki, -3)) + bitshift(pk, -3);
            else                                      % noise peak
                n_npki = (npki - bitshift(npki, -3)) + bitshift(pk, -3);
            end
        end
    end
    if locked
        if spki > npki, n_thr = npki + bitshift(spki - npki, -2); else, n_thr = npki; end
    elseif idx == TRAIN_SAMPLES && tmax ~= 0          % end of training
        n_locked = true; n_spki = bitshift(tmax, -1); n_npki = int64(0); n_thr = bitshift(tmax, -3);
    end
    m1 = x; idx = n_idx; refc = n_ref; trk = n_trk; pk = n_pk; tmax = n_tmax;
    spki = n_spki; npki = n_npki; thr = n_thr; locked = n_locked;

    history_pulse(t) = pulse;
    if locked
        history_thr(t) = double(thr); history_spki(t) = double(spki); history_npki(t) = double(npki);
    end
end

peaks = find(history_pulse);
fprintf('R-peak pulses: %d   (first at sample %d)\n', numel(peaks), peaks(1));
fprintf('RR intervals (samples): %s\n', mat2str(diff(peaks)));

%% ---------------- Plots ----------------
figure('Position', [100, 100, 900, 800]);
subplot(5,1,1);
plot(ecg_stream, 'LineWidth', 1.2); title('Raw Input ECG Data (ecg\_in)');
grid on; ylabel('Amp');
subplot(5,1,2);
plot(history_fir, 'Color', [0 0.5 0], 'LineWidth', 1.2); title('Stage 1: FIR Band-Pass 0.5-40 Hz (fir\_out)');
grid on; ylabel('Amp');
subplot(5,1,3);
plot(history_diff, 'Color', [0.7 0.3 0], 'LineWidth', 1.2); title('Stage 2: Differentiator (diff\_out)');
grid on; ylabel('Amp');
subplot(5,1,4);
plot(history_square, 'Color', [0.5 0 0.5], 'LineWidth', 1.2); title('Stage 3: Squaring (squared\_out)');
grid on; ylabel('Amp');
subplot(5,1,5);
plot(history_mwi, 'r', 'LineWidth', 1.5); title('Stage 4: Moving Window Integrator (mwi\_out)');
grid on; ylabel('Amp'); xlabel('Samples (valid\_in events)');

%% ---------------- r_peak_pulse and threshold ----------------
tt = 1:num_samples;
figure('Position', [120, 120, 1000, 650]);
ax1 = subplot(3,1,[1 2]);
plot(tt, history_mwi, 'r', 'LineWidth', 1.3); hold on;
plot(tt, history_thr,  'k--', 'LineWidth', 1.6);
plot(tt, history_spki, ':', 'Color', [0 0.6 0], 'LineWidth', 1.2);
plot(tt, history_npki, ':', 'Color', [0 0 0.8], 'LineWidth', 1.2);
plot(peaks, history_mwi(peaks), 'kv', 'MarkerFaceColor', 'g', 'MarkerSize', 8);
xline(WARMUP, ':', 'warm-up end'); xline(TRAIN_SAMPLES, ':', 'threshold locked');
grid on; legend('mwi\_out', 'threshold\_i1', 'SPKI', 'NPKI', 'R-peak detected', 'Location', 'northoutside', 'Orientation', 'horizontal');
title('MWI output, adaptive threshold and detected R-peaks'); ylabel('Amp');
ax2 = subplot(3,1,3);
stairs(tt, history_pulse, 'b', 'LineWidth', 1.4); hold on;
stem(peaks, ones(size(peaks)), 'b', 'Marker', 'none', 'LineWidth', 1.0);
ylim([-0.1 1.3]); yticks([0 1]); grid on;
title('r\_peak\_pulse (one pulse per detected R-peak)'); ylabel('pulse'); xlabel('Samples (valid\_in events)');
linkaxes([ax1 ax2], 'x');

%% ---------------- Delay-compensated view (outputs aligned with the input) ----------------
GD = (NTAPS-1)/2;                     % FIR group delay = 200 samples
sh = @(v, d) v(d+1:d+n_data);         % drop the first d samples, keep n_data samples
figure('Position', [150, 150, 900, 800]);
subplot(5,1,1);
plot(ecg_stream(1:n_data), 'LineWidth', 1.2); title('Raw Input ECG Data (ecg\_in)');
grid on; ylabel('Amp');
subplot(5,1,2);
plot(sh(history_fir, GD), 'Color', [0 0.5 0], 'LineWidth', 1.2); title('Stage 1: FIR Band-Pass (delay removed)');
grid on; ylabel('Amp');
subplot(5,1,3);
plot(sh(history_diff, GD), 'Color', [0.7 0.3 0], 'LineWidth', 1.2); title('Stage 2: Differentiator (delay removed)');
grid on; ylabel('Amp');
subplot(5,1,4);
plot(sh(history_square, GD+1), 'Color', [0.5 0 0.5], 'LineWidth', 1.2); title('Stage 3: Squaring (delay removed)');
grid on; ylabel('Amp');
subplot(5,1,5);
plot(sh(history_mwi, GD+2), 'r', 'LineWidth', 1.5); title('Stage 4: Moving Window Integrator (delay removed)');
grid on; ylabel('Amp'); xlabel('Sample index of the original ECG');

%% ---------------- Helper ----------------
function y = wrap_signed(x, nbits)
% Two's-complement wrap of an int64 value to an nbits-wide signed register
    m = bitshift(int64(1), nbits);
    y = mod(x, m);
    if y >= bitshift(int64(1), nbits-1)
        y = y - m;
    end
end
