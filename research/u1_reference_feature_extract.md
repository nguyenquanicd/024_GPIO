# Reference U1: notable GPIO features and functions (extract)

Reference U1 is a licensed, user-supplied databook of a commercial APB GPIO IP. At the user's request, this extract records only the notable, useful and distinctive features and functions. It leaves out the document's origin, vendor, product name, revision, links, people and any personal information, and it reproduces no text, tables or figures. U1 is context evidence only: it is not counted in the corpus occurrence rates of the research report, and the file itself is not stored in this repository.

Extract date: 2026-12-22. Every row is a paraphrase. "Use for 024_GPIO" compares against spec v2.7 and RTL d0f5880 of 024_GPIO.

## 1. Port and data path

| # | Feature / function | What it does | Use for 024_GPIO |
|---|---|---|---|
| U1-01 | Scalable pin count | Up to 128 pins, split into up to four ports. Each port has its own width and options. | 024_GPIO has 8 fixed pins. A width parameter would cover more SoCs. |
| U1-02 | Per-pin data and direction registers | One output-data register and one direction register per port. Each bit is controlled independently. | 024_GPIO has no output or direction function: it is input/event-only. This is a gap if output pins are wanted. |
| U1-03 | Hardware/software control select per pin | A control register picks, per pin or per port, either software (bus registers) or an auxiliary hardware source. The hardware source has its own data-out, direction and data-in signals. In software mode the auxiliary data-in is forced low. | This is a pin-mux hook that lets another peripheral borrow a pin. Useful if 024_GPIO ever drives outputs. |
| U1-04 | External-port read register | A read-only register returns the live pin value, optionally synchronised to the bus clock. The synchroniser is a per-port configuration choice. | 024_GPIO already reads pins through its synchronisers. A build-time option to bypass them would save flops on synchronous inputs. |
| U1-05 | Configurable output reset values | The reset value of the data and direction outputs is a build parameter. | This gives safe pad states at reset. |

## 2. Interrupts

| # | Feature / function | What it does | Use for 024_GPIO |
|---|---|---|---|
| U1-06 | Interrupt on one port only | Only the first port can generate interrupts. The other ports are plain I/O. | This saves area. 024_GPIO has an interrupt on every pin. |
| U1-07 | Per-pin type, polarity and both-edge | Each pin has an edge/level select and a high/low polarity. With a build option it can also interrupt on both edges, enabled per pin. | 024_GPIO has 4 modes (rising, falling, high, low) but no both-edge mode, which is review finding F-018. U1 is direct prior art for adding it. |
| U1-08 | Enable, mask, raw status and masked status | There are separate registers for enable, mask, raw status (before the mask) and masked status. | 024_GPIO has RAW_INT and INT_EN only. A separate mask, distinct from enable, keeps a pin detecting while its interrupt line is silenced. |
| U1-09 | Edge clear register (end-of-interrupt) | Writing a clear register clears an edge interrupt. It has no effect on a level interrupt, which follows the pin. | This matches the 024_GPIO W1C RAW_INT behaviour for edges. The level-mode rule is worth stating in the 024_GPIO spec. |
| U1-10 | Individual and combined interrupt outputs | The IP has one interrupt line per pin and one combined line that ORs all of them. Both come in active-high and active-low versions. The combined line has no mask bit of its own. | 024_GPIO has per-pin and OR outputs. An output polarity option is cheap to add. |
| U1-11 | Optional synchronisation of level interrupts | A per-port register chooses whether level interrupts are synchronised to a free-running interrupt clock before they leave the IP. | A sleep-mode wake path: an unsynchronised level line can wake a system whose bus clock is gated. |
| U1-12 | Separate free-running interrupt clock | The interrupt logic runs on its own free-running copy of the bus clock, so the bus clock can be gated while interrupts are still detected. | This is relevant to the 024_GPIO OSC domain design and to clock-gating integration. |
| U1-13 | Programming-order guidance | Type, polarity and both-edge must be set before the interrupt is enabled, to avoid spurious pulses. | The same rule belongs in the 024_GPIO programming chapter. |
| U1-14 | Unused-register read-back zero | When the interrupt feature is not built, all interrupt registers read back as 0. Unused addresses also read 0, with no bus error. | This is a clean convention for configurable builds. |

## 3. Debounce and input filtering

| # | Feature / function | What it does | Use for 024_GPIO |
|---|---|---|---|
| U1-15 | Optional debounce per pin | A per-pin enable register turns on a debounce filter, clocked by a separate slow debounce clock with its own reset. It removes glitches shorter than one debounce-clock period. | 024_GPIO filters with S0 == S1 in the OSC domain, which is one clock of filtering. A programmable debounce length, or a separate slow debounce clock, would cover switch bounce of several milliseconds. |
| U1-16 | Polarity before debounce | The input is inverted for falling-edge or active-low modes, so one debounce circuit serves all modes. | This is an area-saving structure. |
| U1-17 | Scan bypass of the debounce clock | In scan mode the debounce clock and reset are bypassed by the scan clock and reset. | This is a design-for-test (DFT) rule. 024_GPIO should state how its OSC domain is handled in scan. |

## 4. Functional safety

| # | Feature / function | What it does | Use for 024_GPIO |
|---|---|---|---|
| U1-18 | Bus parity protection | Optional parity on the APB address, the write data and the read data. Errors are reported by an interrupt, a safety status bit and an error response (PSLVERR). A register access with a parity error is ignored. | Needed for automotive or safety (ISO 26262) targets. 024_GPIO has none. |
| U1-19 | Duplicated debounce with comparator | The debounce block is duplicated; a mismatch raises a dedicated safety interrupt. | Protects the input filter against single-event upsets (SEU). |
| U1-20 | Lock-step control logic | The control and bus logic is duplicated with a two-cycle delay; a monitor flags any mismatch through a level interrupt with its own clear. | A high-integrity option; it costs about twice the control area. |
| U1-21 | Error injection | Hardware error-injection points exist for the parity, debounce and lock-step checkers. | This lets software test the safety mechanisms in the field. |
| U1-22 | Safety interrupt status register | One register gathers all safety error flags. | This simplifies the safety software. |

## 5. Identification, integration and verification

| # | Feature / function | What it does | Use for 024_GPIO |
|---|---|---|---|
| U1-23 | Version and ID registers | Read-only component version and ID registers, plus configuration registers that report the build parameters to software. | Lets one driver handle every build. 024_GPIO has no version register. |
| U1-24 | Bus-width adaptation | Works on 8-, 16- and 32-bit APB buses, with documented register access rules for each width. | This is an integration convenience. |
| U1-25 | Delivered timing constraints and exceptions | The IP comes with top-level constraints and documented timing exceptions for the asynchronous inputs and the debounce clock. | This matches review finding F-002: 024_GPIO has no SDC. |
| U1-26 | Packaged testbench and DFT figures | The deliverables include a reference testbench and synthesis results with gate count, power and stuck-at/transition coverage for several configurations. | A model for the 024_GPIO verification and sign-off evidence. |

## 6. Distinctive points to consider for 024_GPIO

1. Both-edge interrupt, per pin and behind a build option (U1-07). This closes F-018.
2. A mask register separate from enable, plus masked and raw status (U1-08).
3. A programmable or slow-clock debounce (U1-15), instead of the fixed one-OSC-cycle filter.
4. A free-running interrupt clock and unsynchronised level wake (U1-11, U1-12) for clock-gated systems.
5. A version and configuration register (U1-23), and a delivered SDC (U1-25).
6. An optional safety set: parity, duplicated debounce and error injection (U1-18 to U1-21), for safety-rated SoCs.
