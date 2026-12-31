# Arty Z7 + Arty S7 DDR Lab, version 2: half-duplex

**Vivado 2022.2 | Arty Z7-10 and Arty S7-25 | 10 MHz burst clock | 4 shared data bits**

This is a new, stand-alone project pair. Either board can send the fixed
32-symbol pattern to the other. When a board is not sending, **its own
dedicated forwarded-clock output is actively held high**. Each board
owns only its own clock output. The other FPGA never drives that pin.
Both clocks are high in idle.

This is the safe electrical interpretation of "master holds the slave
clock high": the master transmits while the slave parks its own clock.
If your real hardware instead has the active master directly driving
another clock wire, that is a different electrical topology.

The data and VALID lines are a common bidirectional bus. An explicit
request/grant handshake ensures that only the selected sender enables
its output drivers. There is no payload FIFO, CPU, bidirectional PLL
lock, CRC, or automatic retraining. These are deliberate simplifications.

## Important correction to version 1

The earlier unidirectional lab XDC correctly used S7 package pins N15
and P16, but its written physical Pmod labels were wrong: **N15 is
physical JB9 and P16 is physical JB10**, not JB7/JB8. For the previous
project only, Z7 JA7 (outgoing clock) goes to S7 **JB9** and Z7 JA8 (VALID)
goes to S7 **JB10**. The other four data wires are unchanged.

This enhanced version has a NEW pin map and MUST NOT be mixed with
the previous project's wiring or bitstreams. See the table below.

## 1. Architecture

```text
          Arty Z7-10                             Arty S7-25
       125 MHz oscillator                       12 MHz oscillator
              |                                       |
         local MMCM                              local MMCM
         20/10/10 MHz                            20/10/10 MHz
              |                                       |
       phase FSM / ILA / VIO                    phase FSM / ILA / VIO
              |                                       |
        burst ODDR   ----- Z7 clock ----------> RX IBUF/BUFG
        RX IBUF/BUFG <---- S7 clock ----------- burst ODDR
              |                                       |
    5 x IOBUF + OSERDES <== DATA[3:0],VALID ==> 5 x IOBUF + OSERDES
          + IDDR                                  + IDDR
              |                                       |
          coordinator ---- GRANT -------------> requester
                      <--- REQUEST ------------ requester
```

The Z7 is the permanent **bus arbiter**, not the permanent sender.
Pressing BTN0 on either board requests one packet. Z7 accepts its own
command when idle, or grants S7 ownership when S7 requests it.

| Bus situation | Z7 clock | S7 clock | DATA and VALID driver |
|---|---|---|---|
| Idle | HIGH | HIGH | Neither (high impedance) |
| Z7 sends | 10 MHz burst | HIGH | Z7 only |
| S7 sends | HIGH | 10 MHz burst | S7 only |

An optional single pending-command latch remembers a button command
while the peer owns the bus. This is not a payload FIFO. Additional
commands while pending or locally active are rejected.

## 2. Generate Vivado projects

Extract the archive so its root is, for example,
`C:/FPGA/ddr_half_duplex_lab`.

In Vivado 2022.2 Tcl console:

```tcl
source C:/FPGA/ddr_half_duplex_lab/scripts/create_z7.tcl
```

Creates `projects/arty_z7_duplex/arty_z7_duplex.xpr`, part
xc7z010clg400-1.

Run the portable simulations first (below). When ready, use the usual
Run Synthesis, Run Implementation, Generate Bitstream sequence, or:

```tcl
source C:/FPGA/ddr_half_duplex_lab/scripts/build_current.tcl
```

Then create the other project:

```tcl
source C:/FPGA/ddr_half_duplex_lab/scripts/create_s7.tcl
```

Creates `projects/arty_s7_duplex/arty_s7_duplex.xpr`, part
xc7s25csga324-1. Build it the same way.

The Tcl recipes generate the XPR and corresponding VIO/ILA IP on
your PC. They do not overwrite an existing project. Open the XPR on
subsequent visits. `build_current.tcl` exports .bit, .ltx and reports
under `output/<project>/`. `build_all.tcl` builds both in batch mode.
Review timing and DRC reports; there are no supplied compiled bitstreams.
Reset existing Vivado runs before rebuilding if necessary.

## 3. First simulate

In either XPR, set simulation top to the test you want, e.g.:

```tcl
set_property top tb_duplex_control [get_filesets sim_1]
launch_simulation
```

Simulation starts at 0 ns. Add relevant waves, then `run all`.
Close simulation before changing top (avoid the Vivado restart issue).

| Testbench | What it exercises |
|---|---|
| tb_phase_ctrl | Original PSEN/PSDONE FSM, timeout/recovery |
| tb_tx_pattern | Original fixed-pattern generator |
| tb_rx_checker | Original packet checker, corruption/length |
| tb_duplex_control | BOTH arbiters and burst-TX engines with independent clocks; both directions, simultaneous commands, reset/revocation and recovery |
| tb_rx_monitor | Receive snapshot CDC while RX clock parks high |
| tb_duplex_link | Complete two-chip simulation with actual MMCM, ODDR, OSERDES, IOBUF and IDDR UNISIM models |

The first five are portable RTL unit tests. The final one requires
Vivado UNISIM. It uses the actual 125 and 12 MHz oscillator rates,
startup phase shifts, shared tri-state nets and both sideband signals,
checks both directions, concurrent sends, phase movement, all counters,
the last captured payload and idle clocks. A 30 ms simulated-time
watchdog allows several milliseconds for the initial fine shifts.

For the control test, inspect zsend, ssend, grant, request, zdrive,
sdrive, zrun, srun, zvalid, svalid, zsent, ssent. Understand the
handshake before looking at the serializers.

## 4. Hardware connection (NEW mapping)

**Keep the new and previous labs separate. Power both boards off before
wiring.** Confirm each physical Pmod pin number from the board markings
and the reference manuals. These are 3.3 V single-ended LVCMOS signals,
not LVDS, 5 V, or a DDR3 memory interface. Use two USB cables to power
the boards independently, and do NOT connect their 3.3 V power pins.

For the first hardware bring-up, insert a series resistor (e.g. 330 ohms)
in each of the five shared DATA/VALID wires to limit possible contention
current while checking the untested bitstreams. This is not a guarantee
against damage. Keep wires short, connect grounds, and inspect edge
quality with a scope; change the resistor/termination only after measuring.
Do not plug wires into a powered board.

| Signal | Arty Z7-10 | Arty S7-25 | Direction |
|---|---|---|---|
| DATA[0] | JA1 / Y18 | JB1 / P17 | bidirectional |
| DATA[1] | JA2 / Y19 | JB2 / P18 | bidirectional |
| DATA[2] | JA3 / Y16 | JB3 / R18 | bidirectional |
| DATA[3] | JA4 / Y17 | JB4 / T18 | bidirectional |
| S7 clock | JA7 / U18 (MRCC input) | JB7 / P14 (output) | S7 to Z7 |
| VALID | JA8 / U19 | JB8 / P15 | bidirectional |
| Z7 clock | JA9 / W18 (output) | JB9 / N15 (MRCC input) | Z7 to S7 |
| GRANT | JA10 / W19 | JB10 / P16 | Z7 to S7 |
| REQUEST | JB1 / W14 | JA1 / L17 | S7 to Z7 |
| Ground | JA5 and JA11 | JB5 and JB11 | common |
| Additional ground | JB5 | JA5 | common |

The first eight signal wires map by identical physical pin number
(Z7 JA to S7 JB). Only REQUEST uses a second Pmod. Do not connect
the power pins 6 or 12. Two dedicated clock wires, never tied together.

```text
                   Z7 JA / S7 JB          (physical pin numbering)
             D0    D1    D2    D3    GND   NC(3V3)
              1     2     3     4     5      6
              7     8     9     10    11     12
           S7CLK  VALID Z7CLK GRANT  GND   NC(3V3)

REQUEST: S7 JA1 ----> Z7 JB1
GND:     S7 JA5 ----- Z7 JB5
```

Before joining the shared wires, program both boards independently,
verify LED0 ready and the OUT clock is sitting at 3.3 V, and inspect
status[8] (drivers disabled). Power off before joining all wires.
Then power/program both with the new projects, wait for both ready.
The input pull-ups help park an unprogrammed peer clock, but the actual
high output guarantee starts only after FPGA configuration. No unsupported
assumption of pin drive during configuration.

## 5. Controls and first two-direction experiment

| Button | Z7 | S7 |
|---|---|---|
| BTN0 | Send one packet | Request and send one packet |
| BTN1 | +56 MMCM steps (~+1 ns) | +40 steps (~+0.992 ns) |
| BTN2 | -56 steps | -40 steps |
| BTN3 | Reset local MMCM/logic, clear local counters, re-center | Same |

Both LED0 = ready; LED1 = local pending/phase/TX busy; LED2 = received
at least one good packet; LED3 = bad packet or phase fault.

1. Wait for LED0 on both boards. Observe both clock pins HIGH.
2. Press Z7 BTN0. Z7 sends a clock burst and 32 symbols; S7 clock
   remains high. S7 LED2 should light. In VIO: Z7 tx_packets = 1,
   S7 rx_good = 1, S7 rx_bad = 0.
3. Press S7 BTN0. S7 raises REQUEST, Z7 asserts GRANT, and S7
   sends while Z7 clock remains high. Z7 LED2 should light.
   S7 tx_packets = 1 and Z7 rx_good = 1.
4. Press both BTN0s (nearly simultaneously). The arbiter serializes
   the two commands. Both counts should increase by one, without
   both boards driving data together.
5. Try BTN1 on the idle Z7 and send Z7 to S7 again. The S7's
   receive timing moves by about 1 ns; its own transmit timing
   is unchanged. Then try the same experiment in the opposite direction.
6. Try a manual phase sweep near a data transition using many packets.
   Compare transmitter count deltas to receiver good+bad deltas,
   not just bad count (a missed VALID can make entire packets disappear).

Resetting a board while receiving/transmitting can intentionally lose
a packet. Compare counters and retry manually. BTN3 resets **local**
counters only; use both BTN3 buttons (idle link) for a clean baseline.

If the S7 is waiting for GRANT and the Z7 is missing/unconfigured,
it will wait rather than drive a shared pin. For this first lab there
is no automatic handshake timeout or link retry; reset the requesting
board, fix the issue, then try again.

## 6. Live VIO/ILA debugging with parked clocks

Both debug cores run from their own fixed, free-running 10 MHz FPGA
clock, not from the incoming burst. This is an important change from
version 1. The local clock must still be running for JTAG debug, so
wait until local MMCM has locked. Set JTAG to 1 MHz (or another
supported value at or below 4 MHz).

VIO outputs: vio_send, vio_plus, vio_minus, vio_steps[15:0]. Set the
step count in hex (Z7 0038 for 56; S7 0028 for 40) before pulsing plus
or minus; default 0 is a no-op. Pulse command bits 0→1→0, committing
each change. VIO inputs: status, phase_position, remaining_steps,
tx_packets, rx_good, rx_bad, rx_errors and rx_payload[127:0].

A good received payload is:

```text
1E2D4B871E2D4B871E2D4B871E2D4B87
```

It remains visible while the incoming clock is parked. No FIFO:
the received frame result is held in a snapshot register and carried
across domains with a toggle. The payload display is meaningful for
a complete good frame; malformed frames may be truncated or corrupted.

The optional Tcl commands from the previous lab work on **either**
device, after sourcing `scripts/hw_commands.tcl`. Identify the
individual hardware device objects (and use their matching .bit/.ltx).

```tcl
source C:/FPGA/ddr_half_duplex_lab/scripts/hw_commands.tcl
get_hw_devices
# Assign $z7 and $s7 using your actual Hardware Manager objects.
lab_send $z7
lab_send $s7
lab_read $z7 rx_good
lab_read $s7 rx_good
lab_shift $z7 + 56
lab_shift $s7 - 40
```

Wait for status[2]=0 (phase idle), status[5]=0 (arbiter/TX idle) and
status[1]=1 (ready) before initiating a new phase movement. If Vivado
exposes different net names use the VIO GUI.

**ILA trigger examples:** status[10] = TX start, status[8] = data OE,
status[6] = grant, status[7] = request, rx_event = newly received
frame snapshot, PSEN = first phase step. Arm before pressing BTN0.
The RX ILA records the coherent frame result in the local debug domain;
it does not sample individual incoming edges directly while idle.
Use the integrated simulation's IDDR Q1/Q2 or scope to inspect
individual bits.

## 7. Validation status and reading order

Portable simulation confirms arbitration, TX state progression, and
snapshot behavior. All RTL parsed/elaborated (unavailable Xilinx/debug
modules ignored) and Tcl was dry-run with stand-in commands. Actual
Vivado IP generation, UNISIM integration simulation, synthesis,
implementation, electrical timing and hardware operation are NOT yet
verified in this environment. See docs/validation.md.

Recommended source reading order:
1. link_arbiter.v — who owns shared wires?
2. burst_tx.v — how does a transaction start and finish?
3. parked_clock.v — why does D1=1, D2=1 park high?
4. ddr_lane.v — how T1/TQ/IOBUF enable bidirectional pins.
5. link_endpoint.v — how the parts are wired together.
6. rx_monitor.v — burst RX clock to a free-running debug clock.
7. link_clocking.v and mmcm_phase_ctrl.v — per-board phase adjustment.

Read docs/design_walkthrough.md for diagrams, FSM tables, clock
parameters, full status bit mapping, design limits and references.
