# How we derived the half-duplex design

## 1. Separate ownership from data transmission

The previous lab had one permanent sender and a continuously forwarded
clock. Returning a response requires reversing the data bus direction,
but it does not make sense to electrically reverse the local MMCM
output. We introduce two dedicated clock wires and define a common set
of DATA[3:0], VALID inout signals.

Each chip has one local transmitter and one receiver running concurrently.
It can take turns sending. The direction is not implicit in the pattern
data itself: it is determined by a simple sideband ownership protocol.

We select Z7 as the fixed coordinator to avoid a collision when two
buttons are pressed simultaneously. It is only the arbitration role,
not the data role. S7 can send any time it has the grant. Both FPGA
oscillators are independent, so the sideband inputs use 2-flop
synchronizers.

### Protocol timing

```text
Z7 sends first:
REQUEST  ______________________________________________
GRANT    ______________________________________________
Z7 OE    ____|=======================|_________________
Z7 CLK   ‾‾‾‾‾\_/‾\_/‾\_/‾\_/‾\_/‾\_/‾‾‾‾‾‾‾‾‾‾
S7 CLK   ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
S7 OE    ______________________________________________
VALID    __________|===========|_______________________

S7 sends (arbitrated):
REQUEST  ___|================================|__________
GRANT    ______|================================|_______
S7 OE    ___________|====================|_____________
S7 CLK   ‾‾‾‾‾‾‾‾‾‾‾‾\_/‾\_/‾\_/‾\_/‾\_/‾‾‾‾‾‾‾‾‾
Z7 CLK   ‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
Z7 OE    ______________________________________________
VALID    ________________|=========|____________________

VALID drawn low during idle represents high-Z with a weak pull-down.
Pulse count and lengths in this sketch are illustrative.
```

The key ordering is S7 releases its OE first, then drops REQUEST.
Z7 drops GRANT and waits a guard interval before beginning local TX.
When Z7 is already transmitting, S7 may raise REQUEST but cannot drive
anything until GRANT. When a grant is lost, S7's output-enable logic
is forced off by the raw grant input even before the synchronized copy
updates. S7 then aborts its engine and eventually deasserts REQUEST.
This is a fail-safe digital protocol, not absolute protection against
bad wiring, power faults, or hardware damage.

### Coordinator (Z7) arbiter state machine

| State | Behavior |
|---|---|
| GUARD (0) | Hold grant low; wait 32 local cycles after reset or turn-around. |
| IDLE (1) | If peer request is synchronized high, grant it. Otherwise start a pending local packet. |
| LOCAL (2) | Local TX owns data; never grant S7 until local engine done. |
| REMOTE (3) | Grant high; wait for synchronized request low, then lower grant and enter GUARD. |

### Requester (S7) state machine

| State | Behavior |
|---|---|
| GUARD (0) | Request low; wait guard interval. |
| IDLE (1) | Wait for pending local command and grant low. Then raise REQUEST. |
| WAIT_GRANT (4) | Stay high impedance; wait for synchronized grant high. |
| LOCAL (2) | Run TX engine; keep REQUEST high. When engine releases bus, deassert request. |
| WAIT_LOW (5) | Wait for grant to return low, then guard before IDLE. |
| ABORT (6) | If grant revoked, release driver immediately and allow clock to park before dropping REQUEST. |

If the two commands arrive at once while idle the actual first packet
depends on synchronizer timing. The coordinator favors a peer request
already visible in IDLE. Both pending commands can complete; the
testbench checks completion, not arbitrary fixed ordering.

A pending command bit is a one-deep command latch, not a data FIFO.
A second button/VIO command is rejected when a local packet is active
or a command is already pending. No automatic retransmission.

## 2. Derive the burst TX state machine

A naive implementation pulses a clock and data immediately. That
will lose the first few symbols because the incoming reset synchronizer
and IDDR pipeline need edges. Likewise, parking the clock just after
the final symbol can leave the checker unable to observe VALID going
low. We need multiple phases:

| State | Actions |
|---|---|
| IDLE (0) | OE=0, clock_run=0. Await ownership and TX start. |
| PRE (1) | OE=1; request clock running. Send idle VALID=0 for at least 16 word cycles. |
| WAIT_BUSY (2) | Pulse the original pattern generator start and wait for busy. |
| PAYLOAD (3) | Pattern generator outputs 16 pairs of nibbles, then its internal drain gap. |
| TAIL (4) | Keep clock running, VALID=0 for at least 16 more word cycles. |
| PARK (5) | Request clock held high, wait at least 8 word cycles, then release OE and pulse done. |

The preamble gives time for:
- request-level synchronization into the dynamically shifted clock domain;
- incoming reset synchronization (3 rising edges);
- coherent IDDR pipeline and an idle VALID sample.

The trailer gives time for IDDR pipeline, frame end detection, the
snapshot toggle and the local debug capture. No incoming-clock edges
are needed after a completed transaction to read the counters.

## 3. Clock output: D1, D2 and ODDR

In parked_clock.v, the ODDR has `D1=1` and `D2=!run_sync[1]`.
The output is on the shifted 10 MHz clock. D1 is sampled for the rising
clock edge and D2 for the falling clock edge (SAME_EDGE loads the pair
on the rising edge).

| Clock run request | D1 | D2 | Output |
|---|---:|---:|---|
| 0 | 1 | 1 | held high |
| 1 | 1 | 0 | 10 MHz square wave |

The run level is synchronized with two FFs to the shifted clock.
An asynchronous SET parks the ODDR high during local reset. During
normal start/stop it changes output only at clock edges, avoiding
the naive combinational gating of a clock. Before the FPGA bitstream
takes control, the output cannot be assumed driven.

## 4. Why T1 matters: OSERDES and IOBUF

ddr_lane.v contains one OSERDESE2 (SDR width 2), one IOBUF and one IDDR.
There are five such lanes, one per data bit and one for VALID.

```text
Parallel TX bits -- D1/D2 --> OSERDESE2 OQ ----> IOBUF.I
output-enable logic -- !OE --> OSERDESE2 T1 --> IOBUF.T (via TQ)
                                                IOBUF.IO <== shared wire
                                                IOBUF.O --> IDDR.D
```

DATA_RATE_TQ=BUF and TRISTATE_WIDTH=1 select the bypass tristate path.
TQ is high to release the wire, low to drive it. T1=1 therefore means
high impedance. INIT_TQ and SRVAL_TQ are configured high. T2..T4 are
unused in this mode. The hardware wrapper additionally gates the
requested OE with reset, lock, ownership and on S7 with the raw grant.

This mirrors the concept you saw at work, where the clock can be
parked high by feeding constant data and a separate T input controls
whether a shared bidirectional pin is actively driven.

IDDR sees the shared data in either direction; when this board is
transmitting its incoming clock is parked so its RX logic is not
sampling its own packet. When the peer transmits, the incoming clock
captures both edges using SAME_EDGE_PIPELINED.

## 5. Two independent MMCMs and phase calculation

| Item | Z7 | S7 |
|---|---:|---:|
| Oscillator input | 125 MHz | 12 MHz |
| MMCM DIVCLK | 1 | 1 |
| CLKFBOUT multiplier | 8 | 60 |
| VCO | 1000 MHz | 720 MHz |
| CLKOUT0 divider (serial) | 50 | 36 |
| CLKOUT1 divider (word / PSCLK) | 100 | 72 |
| CLKOUT2 divider (forwarded, fine PS) | 100 | 72 |
| Fine step | 17.857 ps | 24.802 ps |
| Startup centering | 1400 steps | 1008 steps |
| Button adjustment | 56 steps = 1 ns | 40 steps = 0.992 ns |

Both serial clocks are 20 MHz. Both fixed word clocks are 10 MHz.
Both forwarded clocks are 10 MHz but parked while idle. CLKOUT2 only
participates in dynamic fine phase; serial and parallel clocks are
fixed so OSERDES timing is not altered. Nominal start delay is 25 ns
on both boards, corresponding to a 90-degree phase of 10 MHz.

PSCLK is the fixed local word clock, and the phase controller uses
the same net. It cannot depend on an incoming clock that stops.

The actual MMCM input clocks are independent oscillators and never
phase locked to one another. RX clocks come from the other board's
dedicated burst wire. A transmitter's local phase change alters the
sampling position at the RECEIVER. Phase commands are accepted only
when the local arbiter is idle, no command pending, no transmission in
flight, and no phase command outstanding.

The original controller and pattern generator are intentionally
unchanged. Read their unit tests as in version 1.

## 6. Why a receive snapshot instead of a FIFO?

At RX, IDDR Q1/Q2 give two nibbles per rising incoming edge.
The checker works in that incoming clock domain. It counts a
good frame only if exactly 32 symbols match the fixed pattern.
On frame_end, rx_monitor copies:
- all three counters (96 bits);
- the last 128-bit received pattern;
- an event toggle.

The bundle holds its value until the next frame. Two data stages and
three toggle synchronization stages on the local always-on 10 MHz
clock permit a coherent result to be latched. The long transaction
gap supplies the required stability assumption; this is a bundled-data
snapshot, not a general clock-domain-crossing FIFO and not suitable
for unbounded back-to-back packets. A physical CDC/timing review is
still needed in Vivado. A future RX FIFO can transfer data continuously
from incoming burst clock into the local clock domain; arbitration
does not need to change.

## 7. Debug probes

status bit map (identical for both FPGAs):

| Bit | Meaning |
|---:|---|
| 0 | local reset released/locked |
| 1 | centered and ready |
| 2 | phase busy or pending |
| 3 | phase timeout fault |
| 4 | send command pending |
| 5 | arbitration or TX busy (includes guard/pending) |
| 6 | GRANT (local on Z7, synchronized incoming on S7) |
| 7 | REQUEST (synchronized incoming on Z7, local on S7) |
| 8 | requested physical data OE |
| 9 | forwarded clock run request |
| 10 | TX start pulse |
| 11 | engine done pulse |
| 12 | new receive snapshot pulse |
| 13 | phase done pulse |
| 14 | command rejected |
| 15 | Z7 coordinator=1 / S7 requester=0 |

ILA indices: 0 status, 1 arbitration_state, 2 tx_state, 3 phase_state,
4 PSEN, 5 PSDONE, 6 PSINCDEC, 7 phase_position, 8 remaining_steps,
9 tx_word, 10 word_valid, 11 tx_packets, 12 rx_good, 13 rx_bad,
14 rx_errors, 15 rx_event, 16 rx_payload.

1024 samples at 10 MHz covers 102.4 us. A short packet transaction fits
easily, including the preamble and trailer. The thousands of startup
phase steps do not fit into one capture, so observe individual steps or
the VIO position/ready state. The local ILA samples TX words and
snapshots, not high-speed individual incoming edges.

## 8. Constraints, limitations and next steps

Incoming clock is declared with its active 100 ns period. The
receiver's XDC input delay 20..30 ns after each edge is an assumed
centered operating point, not a measured board timing budget. The local
oscillator/MMCM family and incoming peer clock belong to separate clock
groups; inspect report_cdc, generated clocks, setup/hold and DRC.
The dynamic phase range and external output setup/hold are not signed
off by positive internal slack. No dedicated clock route override
or DRC waiver is supplied. Check the IO primitives really pack into
the I/O tiles and TQ follows OE.

Use short leads with common ground and contention-limiting series
resistors on the shared wires. Confirm no unexpected driver overlap.
Power off before rewiring. This educational system is not formally
verified for every power-up/independent reset/fault combination.
The Z7 can revoke on reset and S7 can release on reset, but a reset
or missed clock/VALID may lose a packet. No receive ACK/NAK,
link-recovery policy or missing-peer handshake timeout yet.

The control test proves logical mutual exclusion for its tested
scenarios, not a physical contention guarantee. Validate the output
enable and clocks before attaching the five shared wires. If a peer
becomes unavailable, manually reset/retry rather than guessing that
a request was granted. Never connect the two clock outputs together.

Next logical learning steps: (1) verify the two directions on scope,
(2) sweep phase independently, (3) add a register-controlled training
sequence, (4) add an asynchronous receive FIFO. These are deliberately
not implemented now.

## References

- Digilent Arty Z7-10 master XDC:
  https://github.com/Digilent/digilent-xdc/blob/master/Arty-Z7-10-Master.xdc
- Digilent Arty S7-25 master XDC:
  https://github.com/Digilent/digilent-xdc/blob/master/Arty-S7-25-Master.xdc
- Digilent Arty S7 Reference Manual, table 8.1:
  https://www.mouser.com/pdfDocs/arty-s7_rm.pdf
- AMD UG471 7 Series SelectIO Resources User Guide
- AMD UG472 7 Series Clocking Resources User Guide
- AMD UG953 OSERDESE2/ODDR/IDDR/IOBUF/MMCME2_ADV library entries
- AMD UG908 Vivado 2022.2 Programming and Debugging, debug cores clocking guide
