# Neptune 4 Pro — Klipper Config Backup

Automated backup powered by [Klipper-Backup](https://github.com/Staubgeborener/klipper-backup).

**Printer:** Elegoo Neptune 4 Pro
**Firmware:** [Kalico](https://github.com/KalicoCrew/kalico) (Klipper fork)
**Host:** Rockchip RK3328 (ZNP-K1 board)

---

## Config Structure

The configuration is split into modular include files for easier debugging. Any include can be commented out in `printer.cfg` to isolate a subsystem.

### `printer.cfg`
The main entry point. Contains only:
- All `[include ...]` directives (organized by category)
- Core base config: `[mcu]`, `[printer]`, `[danger_options]`, `[virtual_sdcard]`, `[exclude_object]`, `[skew_correction]`, `[force_move]`, `[idle_timeout]`, `[display_status]`, `[gcode_arcs]`
- Auto-generated `SAVE_CONFIG` block (bed mesh, PID values, probe calibration)

### Include File Reference

#### Core Hardware
| File | Contents |
|---|---|
| `steppers.cfg` | X/Y/Z stepper motors + TMC2209 UART drivers |
| `th-nitehawk.cfg` | LDO Nitehawk-36 toolboard MCU, part cooling fan, heatbreak fan, toolhead LEDs, ADXL345 |
| `extruder.cfg` | Extruder tuning (rotation_distance, pressure_advance), verify_heater, firmware_retraction, M109 override |
| `bed.cfg` | Dual-zone bed heaters (inner + outer), verify_heaters, M140/M190 overrides for dual-zone control |
| `fans.cfg` | Bentobox filtration fan, controller temperature fan, M106 override (routes P3 to Bentobox) |
| `temperature_sensors.cfg` | Rockchip host, STM32 MCU, and chamber temperature sensors |
| `chamber-ebb42.cfg` | BTT EBB42 (STM32G0B1) chamber controller — circulation fan (PA0) + SSR-triggered chamber heater (PA1) using existing chamber thermistor via `temperature_combined`, plus `M141`/`M191` overrides |

#### Motion & Probing
| File | Contents |
|---|---|
| `eddy-ng.cfg` | BTT Eddy probe (eddy-ng fork) configuration |
| `homing.cfg` | `[bed_mesh]`, `[adxl345_probe]`, `[homing_override]`, `[z_tilt]`, `[screws_tilt_adjust]`, `[axis_twist_compensation]`, plus homing/leveling macros: `FULL_HOME`, `GET_BED_MESH`, `TEST_ZERO`, `Bed_Level_Screws_Tune`, `Auto_Full_Bed_Level` |
| `awd-sync.cfg` | AWD dual-Y motor synchronization |
| `input_shaper.cfg` | Input shaper values (MZV, X/Y tuned frequencies + damping ratios), commented `[resonance_tester]` block |

#### Macros
| File | Contents |
|---|---|
| `macros.cfg` | `PRINT_START`, `PRINT_END`, `PAUSE`, `RESUME`, `CANCEL_PRINT`, `_CLIENT_EXTRUDE`, parking macros (`PARK_TOOLHEAD`, `PARK_CENTER`), PID tuning macros |
| `led-control.cfg` | Frame and part lighting via GPIO shell commands |
| `squiggly_purge.cfg` | Squiggly purge line macro (replaces straight purge line) |
| `sp_mmu.cfg` + `sp_mmu_code.cfg` | [LH Stinger Pico MMU](https://github.com/lhndo/LH-Stinger/wiki/Pico-MMU) settings and logic — **must load last** |
| `moonraker_obico_macros.cfg` | Obico (The Spaghetti Detective) integration macros — **must load last** |

#### Calibration
| File | Contents |
|---|---|
| `calibration.cfg` | `FORCE_SET_POS`, `Z_ENDSTOP_CALIBRATE` |
| `reshelper.cfg` | Resonance helper utility |
| `motion-test.cfg` | Motion testing macros |

#### Utilities
| File | Contents |
|---|---|
| `klipper-backup.cfg` | `update_git` macro to trigger this backup |
| `klipper-maintenance.cfg` | KlipperMaintenance integration, plus `UPDATE_MAINT` helper macro (validates NAME against tracked `[maintain ...]` components, lists them when called blank, optional `HOURS=` passthrough) |
| `crowsnest.conf` | Crowsnest webcam service config |
| `moonraker.conf` | Moonraker API server config |

#### Optional / Debug (commented out by default)
| File | Contents |
|---|---|
| `chopper_tune.cfg` | TMC chopper tuning results |
| `klipper-tmc-autotune.cfg` | TMC autotune plugin config |
| `adxlmcu.cfg` | Standalone ADXL345 MCU (used for resonance testing without toolboard) |
| `vibrations-profiler.cfg` | Vibrations profiler config |
| `phase-correction.cfg` | (draft, in `upgrade-2026-12/`) klipper-phase-correction: X via `adxl345 nhk`, AWD Y via the bed-top `adxl345 kusba`; never the `awdsync` chip |

### MCU firmware (`firmware/`)

Saved Kalico build config per MCU, so a Kalico update needs no `menuconfig` from memory.

| File | Board | Flash method |
|---|---|---|
| `main.config` | ZNP-K1 STM32F401, 32 KiB bootloader, USART1 | microSD (`X_4.bin` + `elegoo_k1.bin`) |
| `nhk.config` | Nitehawk-36 RP2040, `INITIAL_PINS=!gpio8`, LDO Katapult at 0x10004000 | Katapult `flashtool.py -f` |
| `eddy.config` | BTT Eddy RP2040, eddy-ng firmware extra | `make flash` |
| `awd_sync.config` | AWD sync RP2040, `INITIAL_PINS=gpio8` | `make flash` |
| `pico_mmu.config` | Pico MMU STM32G0B1, Katapult at 0x8002000 | Katapult `flashtool.py` |
| `chamber.config` | EBB42 STM32G0B1, Katapult at 0x8002000 | Katapult (installed 2026-12-18 over DFU) |

RP2040 boards without a bootloader (eddy, awd_sync) flash without sudo: `make ... NOSUDO=1 flash`. This needs `/etc/udev/rules.d/99-rp2040-boot.rules` (`2e8a:0003`, `MODE=0660`, `GROUP=plugdev`), added 2026-12-18. STM32 DFU has `99-stm32-dfu.rules`.
| `katapult/g0b1-usb.config` | Katapult for the STM32G0B1 boards | DFU |

`firmware/build-all.sh` builds every board into `~/firmware-builds/<board>/` (outside the Kalico tree). It never flashes.
`upgrade-2026-12/RUNBOOK.md` is the procedure for the Kalico v2026.12 + eddy-ng upgrade.

---

## Hardware Summary

| Component | Detail |
|---|---|
| Mainboard | MKS ZNP-K1 (STM32F401) |
| Toolboard | LDO Nitehawk-36 (RP2040) |
| Probe | BTT Eddy (eddy-ng) + ADXL345 tap via Nitehawk |
| Extruder | LDO Orbiter v2.5 |
| Y-axis | AWD (dual stepper_y + stepper_y1) |
| Z-axis | Dual Z with z_tilt |
| MMU | [LH Stinger Pico MMU](https://github.com/lhndo/LH-Stinger/wiki/Pico-MMU) (PICO_MMU — STM32G0B1, Katapult) |
| Chamber controller | BTT EBB42 (STM32G0B1) — circulation fan + SSR chamber heater |
| Enclosure | Bentobox filtration |
| Remote access | Obico (moonraker-obico) |
