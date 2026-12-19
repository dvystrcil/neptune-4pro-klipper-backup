# Neptune 4 Pro: Kalico v2026.12 + eddy-ng + phase correction (drafted 2026-12-18)

Nothing in this folder is active. No file here is included by printer.cfg.

## State before the upgrade

- Config snapshot: tag `pre-kalico-2026.12` (commit d541f4f) in the backup repo.
- Kalico v2026.10.00, eddy-ng v0.1-80, eddy `calibration_version 5`.
- March eddy values (reference after recalibration): drive currents 15 (homing) / 16 (tap),
  tap_threshold 400, tap_samples_stddev 0.030, tap_max_samples 7, tap_start_z 2.5,
  tap_target_z -0.3, tap_speed 2.0, offsets X -53.36 Y -2, PRINT_START tap_adjust 0.175.
- MCU firmware: main/nhk/eddy Kalico v0.12.0-743, Awd_Sync v0.12.0-116,
  PICO_MMU Kalico v2026.03.00 (Katapult), chamber EBB42 BTT stock v0.10.0 (2022; Katapult + Kalico v2026.03.00 since 2026-12-18).

## Why Kalico and eddy-ng go together

Kalico v2026.12 includes PR #1052 (HomingMove takes the command). eddy-ng v0.1-80 calls it
the old way, so taps and Z homing fail on the new Kalico. Do not update one alone.

## Files

| File | Purpose |
|---|---|
| `../firmware/<board>.config` | Saved build config per MCU (main, nhk, eddy, awd_sync, pico_mmu, chamber) |
| `../firmware/build-all.sh` | Builds every board into `~/firmware-builds/<board>/`. Never flashes |
| `../firmware/katapult/g0b1-usb.config` | Katapult config for the stm32g0b1 boards (from ~/katapult/.config) |
| `config-changes.diff` | Proposed edits: eddy-ng.cfg, macros.cfg, homing.cfg, printer.cfg |
| `phase-correction.cfg` | Draft `[phase_correction]` section |

Test build on Kalico v2026.10 (2026-12-18): all six boards compiled.

## Procedure

### 1. Update the software

1. Make sure the printer is idle.
2. In Fluidd, update Kalico and eddy-ng.
3. Run `cd ~/eddy-ng && ./install.sh`. The plugin link must move to `~/eddy-ng/probe_eddy_ng`.
4. Expect Kalico to report out-of-date MCU firmware. This is normal until step 3.

### 2. Build the firmware

1. Run `~/printer_data/config/firmware/build-all.sh`.
2. Check that all six boards report `OK`.

### 3. Flash the firmware

CAUTION: Stop Klipper before you flash: `sudo systemctl stop klipper`.

CAUTION: The nhk (Nitehawk-36) has the LDO Katapult bootloader (app at 0x10004000). `nhk.config` uses RPXXXX_FLASH_START_4000 since 2026-12-18.
Flash the nhk with flashtool.py `-f ~/firmware-builds/nhk/klipper.bin`, like the Pico MMU. A 0x0100 build does not boot.

rp2040 boards without a bootloader (eddy, awd_sync). Add `NOSUDO=1` (udev rule 99-rp2040-boot.rules). Repeat for each board:

    cd ~/klipper
    make KCONFIG_CONFIG=~/printer_data/config/firmware/eddy.config OUT=$HOME/firmware-builds/eddy/ \
         flash FLASH_DEVICE=/dev/serial/by-id/usb-Klipper_rp2040_45474E621B0483CA-if00

| Board | by-id serial |
|---|---|
| eddy | usb-Klipper_rp2040_45474E621B0483CA-if00 |
| awd_sync | usb-Klipper_rp2040_E66368254F3F4F24-if00 |

Pico MMU (has Katapult):

    python3 ~/katapult/scripts/flashtool.py \
      -d /dev/serial/by-id/usb-Klipper_stm32g0b1xx_4600390008504D4D35383820-if00 \
      -f ~/firmware-builds/pico_mmu/klipper.bin

Chamber EBB42 (Katapult installed 2026-12-18 over DFU, then Kalico v2026.03.00).
Flash it like the Pico MMU, with its own serial path:

    python3 ~/katapult/scripts/flashtool.py \
      -d /dev/serial/by-id/usb-Klipper_stm32g0b1xx_4900490008504D4D35383820-if00 \
      -f ~/firmware-builds/chamber/klipper.bin

Stock flash backup (before Katapult): `~/firmware-backups/chamber-ebb42-stock-20261218.bin`.

CAUTION: Always give flashtool.py `-f`. Without `-f`, it flashes `~/klipper/out/klipper.bin`.
Use `-s` for a status check. `-q` is a CAN query, and on USB it flashes too.

Main board (ZNP, SD card, OpenNept4une method):

1. Copy `~/firmware-builds/main/klipper.bin` to a FAT32 microSD as `X_4.bin` and as `elegoo_k1.bin`.
2. Turn off the printer.
3. Insert the microSD.
4. Turn on the printer and wait 2 minutes.

After flashing: `sudo systemctl start klipper`. Check that all six MCUs report v2026.12 in klippy.log.

### 4. Apply the config changes

1. Review `config-changes.diff`.
2. Apply it (Claude can do this over ssh).
3. Restart Klipper.

### 5. Recalibrate eddy-ng

Source: ~/eddy-ng/docs/calibration.md (v0.1-188). Z homing needs the calibration, so do not run a full `G28` first.
Do not use the CALIBRATE_EDDY macro for this: it runs FULL_HOME and `G28 Z` before setup.

1. Clear the bed and clean the nozzle. Filament on the nozzle makes Z=0 too high.
2. Run `G28 X Y`.
3. Heat the bed to 50-60 C and wait.
4. Move the nozzle to the bed center: `G0 X117.5 Y117.5 F6000`.

WARNING: Watch the printer during the first AUTO_SETUP. Be ready to use the e-stop or pull the power.

5. Run `PROBE_EDDY_NG_AUTO_SETUP`. It touches the bed, taps 3 times to measure the threshold, then calibrates.
6. Compare the result with the March values above (drive currents 15/16, tap_threshold 400).
7. Run `SAVE_CONFIG`.
8. Run `CALIBRATE_EDDY_TEST`. Each height must read within +/-0.025 mm.
9. Print a first-layer test before any real print.

Note: `tap_threshold: 400` is set in eddy-ng.cfg, so SAVE_CONFIG cannot save a measured value.
Klipper then says to change the config file. Keep 400 or change it after you compare.
To use 400 directly, run `PROBE_EDDY_NG_AUTO_SETUP THRESHOLD=400`.

### 6. Phase correction (after eddy is good)

1. Install the plugin: `cd ~ && git clone https://github.com/tetsu97/klipper-phase-correction.git && ./klipper-phase-correction/install.sh`.
2. Mount the KUSBA rigidly on top of the bed.
3. Uncomment `[include adxlmcu.cfg]` and `[include phase-correction.cfg]` (copy the draft up one folder first).
4. Restart the Klipper service.
5. Run `ACCELEROMETER_QUERY CHIP=kusba` and check the axes.

WARNING: Calibration moves at up to 280 mm/s motor speed. Clear the whole bed. Secure the KUSBA cable.

6. Run, in this order:

       G28
       SYNC_MOTORS RESTORE_SYNC=1   ; or AWD_SYNC
       PHASE_CORRECTION_CALIBRATE
       PHASE_CORRECTION_VERIFY

Open points:
- PRINT_START runs AWD_SYNC after BRUSH. The plugin checks the Y pair at the end of homing,
  before that sync. Watch for a "mismatch" note; if it shows, add `SYNC_MOTORS RESTORE_SYNC=1`
  right after homing.
- `adxlmcu.cfg` also defines `[resonance_tester]` with kusba for all axes. Check it before
  input shaper runs, because X should use the toolhead chip.
