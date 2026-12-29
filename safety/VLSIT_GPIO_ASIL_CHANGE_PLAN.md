# VLSIT_GPIO: RTL change plan for ASIL B and ASIL D

| Item | Value |
|---|---|
| Version / date | 0.2 / 2026-12-28 |
| Status | **Approved by the user on 2026-12-28, with the proposals for D-1 to D-5.** Implementation on branch `feature/gpio-safety-rtl` |
| Input | Safety analysis v0.2 (in the history of this folder, commit `5e2bec2`; the folders `asil_b` and `asil_d` hold v0.3 for the built RTL), RTL `rtl_v2/` at commit `b279336` |
| Scope | Only the repository `024_GPIO`. `000_Common` is used but not changed; `rtl/` and `verification/` (release 1.x) are not touched |

## Tóm tắt tiếng Việt

- Thêm tham số `PARA_ASIL_TARGET`: 0 = hành vi như hiện tại, 1 = ASIL B, 2 = ASIL D.
- ASIL B thêm: bản sao chạy trễ 2 chu kỳ cho khối thanh ghi, điều khiển và capture; bản sao cho khối lọc/debounce/wake-up; synchronizer kép; bộ kiểm tra ngõ ra pad; khối cảnh báo hai dây.
- ASIL D thêm nữa: bản sao logic bus, đường safe-state thứ hai, bộ kiểm tra ngõ vào chức năng phụ.
- Khi thiết kế chi tiết, phát hiện một điểm mới: các bộ kiểm tra có lọc sẽ báo động giả trên chân có tín hiệu nhanh, nên cần một thanh ghi chọn chân an toàn (mục 7, D-1).
- Diện tích ước lượng cao hơn số trong bản phân tích: khoảng +130 % (ASIL B) và +135 % (ASIL D). Sẽ đo lại và cập nhật FMEDA.
- Người dùng đã duyệt kế hoạch và 5 đề xuất ở mục 7 ngày 2026-12-28.

## 1. What each level builds

| Mechanism | 0 (default) | 1 = ASIL B | 2 = ASIL D | Change |
|---|---|---|---|---|
| SM-01 to SM-05: bus parity, configuration parity, loopback, lock, safe state | by their own parameters | always | always | CH-1 |
| SM-07 lockstep of registers, control and capture | - | yes | yes | CH-3 |
| SM-08 lockstep of filter, debounce and wake-up | - | yes | yes | CH-4 |
| SM-11 duplicate synchronizers | - | yes | yes | CH-2 |
| SM-09 pad output monitor | - | yes | yes | CH-5 |
| SM-10 alarm block and error injection | - | yes | yes | CH-6 |
| SM-12 second bus logic | - | - | yes | CH-7 |
| SM-13 second safe-state path | - | - | yes | CH-8 |
| SM-17 alternate input check | - | - | yes | CH-5 |

A level above 0 switches on `PARA_SAFE_EN`, `PARA_OCHK_EN`, `PARA_APB_PAR_EN`, `PARA_CFG_CHK_EN` and `PARA_LOCK_EN`, whatever the integrator sets, so a safety build cannot miss one of them. `gpio_hwcfg` reports the options really built. Wake-up, debounce, capture, DMA, counters and pattern match stay optional; an absent option is absent in both copies.

## 2. New structure

Six new modules. The three existing logic modules keep their function.

| Module | Content | Instances at level 0 / 1 / 2 |
|---|---|---|
| `m_gpio_core` | `u_csr`, `u_ctrl` and `u_cap` with the wiring that is in the top today | 1 / 2 / 2 |
| `m_gpio_sync` | One bank of synchronizers, with an optional second channel | 3 / 3 / 3 |
| `m_gpio_dcls` | Delay of two clocks, comparator, error injection | 0 / 2 / 2 |
| `m_gpio_bus` | Bus parity and response logic, today `gen_par` in the top (`m_gpio_top.sv:959`) | 1 / 1 / 2 |
| `m_gpio_mon` | Expected pad level and alternate input, filtered compare | 0 / 1 / 1 |
| `m_gpio_alarm` | Sticky alarms, two-wire output, injection control | 0 / 1 / 1 |

Copies get instance names that start with `u_dont_touch_`, as the tie cells have today, so that synthesis does not merge them. The integrator must check this in the netlist.

## 3. Changes

### CH-1 Parameter, ports and status

- `PARA_ASIL_TARGET` (0, 1, 2; default 0) in `m_gpio_top`.
- Two new outputs `o_safety_alarm_p` and `o_safety_alarm_n`. No alarm is 0 and 1; at level 0 they are constant at these values.
- `gpio_hwcfg[29:28]` shows the level. These bits read 0 today.

### CH-2 Synchronizers out of the logic, and doubled (SM-11)

- All synchronizers move out of `m_gpio_ctrl` (lines 1368, 1404, 1723), `m_gpio_cap` (`u_sync_strb`) and `m_gpio_aon` (`u_sync_pad`, `u_sync_cfg`, `u_sync_mask`) into banks of `m_gpio_sync`. Without this step the lockstep copies would hold synchronizers, and the two copies could sample an input differently.
- There is one bank for CLK-APB, one for the level path of CLK-AON with its delayed reset, and one for the other CLK-AON bits.
- At level 1 and 2 every bit has two synchronizers. Both results go to the main logic and to the copy. Each of them takes a new level only when both agree, otherwise it keeps the old one. The agreement logic is therefore covered by the lockstep, and one upset in a synchronizer creates no false event.
- **Latency:** the later of two synchronizers decides. That is never later than the worst case of one synchronizer today, so the limits in the specification stay valid.
- A difference of 4 cycles in a row is an alarm. Settings and flags are always checked, the capture strobe only while capture is on, pins as in D-1.
- **Direct readback** (`gpio_sync_en` = 0): the flop that samples the raw pin moves outside the copies too. The select flop and mux stay inside. The path keeps its one-cycle latency. At level 0 the present single flop stays.

### CH-3 Lockstep in CLK-APB (SM-07)

- A second `m_gpio_core` gets all inputs two cycles late. The main outputs are used without delay; a delayed copy of them is compared. The comparator result is registered.
- Compared: bus response, pad data and enables, selection, safe settings, interrupts, events, DMA requests and all settings that go to CLK-AON.
- **Reset of the copy.** The copy has its own reset synchronizer. Two independent synchronizers can release one cycle apart, and the copies would then differ for ever. So the copy is released exactly two cycles after the main logic, but only its own synchronizer can reset it. An unwanted reset of the main logic alone is therefore seen as a difference. The two synchronizer outputs are compared; 4 cycles of difference are an alarm.
- The compare starts 8 cycles after the release.

### CH-4 Lockstep in CLK-AON (SM-08)

- A second `m_gpio_aon` with the same scheme, its own reset synchronizer and its own `m_gpio_rst_lvl`.
- `o_clr_rdy` falls without a clock when CLK-APB is reset (DEC-029), in both copies at the same time. This one bit gets a compare with a filter of 4 cycles; without it every bus reset would raise a false alarm.
- The alarm flag is a flop in CLK-AON. It drives the alarm output and the safe level directly, so both work while CLK-APB is stopped in sleep.

### CH-5 Pad output and alternate input monitor (SM-09, SM-17)

- `m_gpio_mon` computes the expected level and enable of each pin from the settings of the copy, and compares them with `o_pad_out` and `o_pad_oe`. At level 2 it does the same for `o_alt0_in` and `o_alt1_in`.
- A difference of 4 cycles in a row is an alarm. The copy is 2 cycles late, so each change of a pin gives 2 cycles of difference. The shortest APB write takes 3 cycles, so even back-to-back toggles never reach 4.
- An alternate function on a safety pin must hold each level for at least 8 APB cycles. Faster signals can hide a fault or cause a false alarm. This becomes a new assumption of use.

### CH-6 Alarm block and error injection (SM-10)

- One sticky bit for each detector. No enable exists, so software cannot mask it. Each wire has its own flops, so one fault cannot switch off both.
- An alarm puts the pins with `gpio_safe_en` = 1 to their safe level, until software clears the alarm.
- **After a real lockstep alarm the domain needs a reset**, because the two copies can stay different; a clear alone brings the alarm back. An injected error acts only at the comparator, so a clear is enough.
- Injection is accepted only as the next write after the key, for one detector. It acts once and is off after reset. The pin reaction is real: software runs the test before the pins are in use.

| New register | Address | Content |
|---|---|---|
| `gpio_sfty_pin` | 0x190 | Safety pins (D-1); a write needs the key |
| `gpio_sfty_sts` | 0x194 | Alarm bits and the armed flag, read only |
| `gpio_sfty_clr` | 0x198 | Clears alarm bits; a write needs the key |
| `gpio_sfty_key` | 0x19C | Key for the next write |
| `gpio_sfty_inj` | 0x1A0 | Selects one detector |

The registers come from the workbook and the generator, never from a hand edit of `rtl_v2/csr`.

### CH-7 Second bus logic (SM-12, level 2)

A second `m_gpio_bus` gets the delayed bus inputs and drives the register copy. Its response is compared by the comparator of CH-3.

### CH-8 Second safe-state path (SM-13, level 2)

- A second request synchronizer, hold flag and override stage in `m_gpio_pad`, after the present one (`m_gpio_pad.sv:129-131`). The second stage uses the safe settings of the register copy. Either path alone sets the safe level, still without a clock.
- A release needs both synchronized requests at 0. Otherwise a release write in the same cycle as a falling request could clear only one hold flag.
- A difference of 4 cycles in a row is an alarm.

## 4. What changes at level 0

| Topic | Level 0 after the change |
|---|---|
| Pins, interrupts, DMA, latency | same in every cycle; checked by running old and new RTL side by side |
| Software view | the five new addresses answer without an error; unused registers have no effect. `gpio_version` as decided in D-3 |
| Ports | two new outputs with constant values |
| Area | about 1 to 2 % more, for the new register fields (estimate) |
| Instance paths | `u_csr`, `u_ctrl`, `u_cap` move below `u_core`. Constraints and scripts that use these paths need an update |

## 5. Steps and checks

Work happens on a new branch. Each step ends with its checks passing before the next one starts.

| Step | Work | Checks |
|---|---|---|
| 1 | Restructure only: `m_gpio_core`, `m_gpio_sync`, `m_gpio_bus`, no new function | rule check, lint, full regression (270 runs), old against new RTL cycle by cycle |
| 2 | Workbook, generated registers, parameter, ports | generator verify, register test, elaboration of all legal and illegal configurations |
| 3 | CH-2, CH-3, CH-4, CH-6 | regression at level 0, 1 and 2 with random synchronizer behavior; no alarm without a fault |
| 4 | CH-5, CH-7, CH-8 | as step 3 |
| 5 | New tests: every injection with and without the key, alarm in sleep, reset of one domain, both safe paths alone, maximum pin rates | each new check must fail on a planted fault |
| 6 | Fault injection FI-01 to FI-07 of the safety specification v0.2 (v0.3 numbers its campaigns anew) | measured coverage against the FMEDA value; each fault that is not detected is listed |
| 7 | Formal proofs: reset release distance, no false alarm of the filters, either safe path alone; clock and reset crossing review | all proofs pass |
| 8 | Line and toggle coverage, logic depth, area | at least 95 % coverage; depth at most 30 gate levels |
| 9 | Specification, verification documents, README; safety analysis as v0.3 with measured sizes and coverage | document checks, FMEDA result for both levels |

Existing proofs and tests use instance paths that move (about 60 places), and the approved coverage exclusions name signals of the top. The paths are updated. **Exclusions whose signal moves are proven again and come back to you for approval.**

## 6. Area and risks

**Area.** The analysis says +115.9 % for ASIL B and +119.5 % for ASIL D on 32 pins. This design needs more. All values are estimates:

| Addition that the analysis did not count | Gates |
|---|---|
| Flops that keep the old level in CH-2, in both copies | about 3 800 |
| `gpio_sfty_pin` in CLK-AON, doubled | about 1 300 |
| New registers, in both copies | about 3 000 |
| Filters of the monitor | about 300 |
| Sum, on a base of 65 530 gates | about 8 400, or 13 % |

The expected result is about **+130 % for ASIL B and +135 % for ASIL D**.

| Risk | Answer |
|---|---|
| **ASIL D passes only narrowly** (99.39 % against 99 %). More area and measured coverage can push it below | Step 9 recalculates. A miss is reported, and no value is adjusted to pass |
| False alarm from inputs with metastability | filters, random synchronizer model in step 3, proofs in step 7 |
| Agreement logic makes the event path longer (25 of 30 levels today) | measured in step 8 |
| Same RTL error in both copies | not covered by lockstep; relies on the present verification |

Not part of this work: failure rates from a foundry, synthesis with a real library, timing sign-off, clock and reset monitors and the logic self-test of the SoC.

## 7. Decisions (all proposals approved on 2026-12-28)

| ID | Question | Proposal | Alternative |
|---|---|---|---|
| D-1 | Which pins do the filtered checks watch (pad monitor, alternate input, synchronizer difference)? The analysis assumed all pins. A fast signal, for example a serial clock sampled by a slow CLK-AON, would then give false alarms | New register `gpio_sfty_pin`; only selected pins can raise these alarms. The lockstep always covers all pins. Reset value 0: software must select the pins | All pins, with a rate limit for every pin of the GPIO |
| D-2 | May the hierarchy change? | Yes: `m_gpio_core` around registers, control and capture, built once or twice | Keep the main instances in the top and wire the copy separately: about 1 100 lines of wiring twice |
| D-3 | Where do the safety registers go, and which version? | In the present register block, so that the lockstep covers them; `gpio_version` 2.1 | A second register block only at level 1 and 2: no change at level 0, but extra logic in the bus path |
| D-4 | Do the present checks also raise the alarm? | Loopback (safety pins) and configuration parity: alarm and safe level. Bus parity: alarm only. Lock: interrupt only, because it reports a software write and not a fault | Only the new detectors raise the alarm |
| D-5 | The open recommendations | Build REC-09 (test of the loopback check) and REC-10 (test of the request parity check) as two more injection bits. Leave out REC-08, because SM-07 covers it | Leave out all three |
