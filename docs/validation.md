# Validation record

## Actual portable unit simulations — PASSED

Executed in Verilator 5.54 with timing simulation enabled:

```text
PASS tb_phase_ctrl
PASS tb_tx_pattern
PASS tb_rx_checker
PASS tb_duplex_control
PASS tb_rx_monitor
```

The first three use the original RTL/testbenches, compiled again
from this new package.

tb_duplex_control simulates both arbiters and both TX burst engines on
independent clocks (100 ns and approximately 100.26 ns periods).
It checks:
- Z7 to S7 and S7 to Z7 ownership sequences;
- local payload never occurs without active ownership and clock request;
- no simultaneous output-enables in the tested transactions;
- both simultaneous send commands complete;
- revocation by resetting Z7 while S7 owns the bus;
- S7 reset while it owns the grant, release, then successful retry.

tb_rx_monitor uses a burst RX clock that stops at HIGH and an
independent always-running debug clock. A correct frame and a corrupted
frame both produce coherent snapshots with correct counters and the
expected good-frame payload. The snapshot remains readable after
RX clock stops.

Portable test repeat examples (from extracted lab root):

```sh
verilator --binary --timing --top-module tb_duplex_control -Irtl/common \
 rtl/link/link_arbiter.v rtl/link/burst_tx.v rtl/common/tx_pattern.v sim/tb_duplex_control.v
./obj_dir/Vtb_duplex_control

verilator --binary --timing --top-module tb_rx_monitor -Irtl/common \
 rtl/link/rx_monitor.v rtl/common/rx_checker.v sim/tb_rx_monitor.v
./obj_dir/Vtb_rx_monitor
```

The same tests can be run with XSim after selecting the testbench top.

## Additional checks performed

- Slang 12.3 parsed/elaborated all authored Verilog, with unavailable
  vendor primitive and debug IP definitions ignored. No errors/warnings.
- Tcl dry run with stand-in Vivado procedures verified the source
  paths, project/part names, debug IP configuration dictionaries and
  hardware helper command construction.
- Each board XDC maps all 18 top-level port bits exactly once, with
  unique package pins. Physical pin assignments checked against the
  Digilent master XDC and S7 Reference Manual table 8.1.
- Reviewed OSERDESE2 BUF tristate mode and ODDR SET/INIT behavior
  against AMD 7-series documentation.

These are not tests of the real Xilinx clocking/I/O implementation.

## Must still be run on your PC

Vivado was not available in the authoring environment. The XPR
and IPs are generated using Tcl on the user's machine, not supplied
as unverified XPR binaries. No .bit or .ltx is claimed built.

1. Regenerate the two projects with Vivado 2022.2.
2. Run tb_duplex_link with the real UNISIM models: MMCM lock and auto
   centering, high-parked clocks, input reset preamble, actual
   OSERDES/IOBUF/IDDR and receive captures, both directions, post-shift
   successful transmission. A failed test must be investigated rather
   than hidden by replacing the vendor models.
3. Build synthesis/implementation, check the IO placement and
   timing/DRC, inspect CDC paths. The nominal input delay constraints
   are assumptions, not a board timing signoff.
4. Bring up each board independently and verify power-up/reset,
   clock park, and disabled output enable. Only then connect the five
   shared wires with series resistors and try both directions.
5. Scope both clock pins and at least one data pin; arm local ILA
   triggers before sending. Check counters and actual phase margin.

No physical mutual-exclusion guarantee, analog signal-integrity
qualification, formal verification, or complete reset/power-fault
validation has been performed. Use the hardware safety and
troubleshooting instructions in README.
