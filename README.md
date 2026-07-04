# 32-bit Non-Linear Hashing Processor
This is my final project for my Digital Integrated Circuits class, where I collaboratd with a group of 4 team members to design, verify, and tapeout an ASIC through the MUSE Semiconductor Multi-Project Wafer (MPW) shuttle. The design was taped out through TSMC's 180nm process, for a final 1mm x 1mm chip.

We designed a specialized hardware accelerator to produce cryptographic hashing using a custom, lightweight Add-Rotate-XOR (ARX) architecture. Inspired by secure hashing algorithms like SHA, this processor is engineered to maximize the avalanch effect with a highly resource-efficient and minimal physical footprint.

By implementing this hashing algorithm in dedicated hardware rather than software, the secure seed/salt remains enclosed entirely within the silicon rather than exposed to system memory, ensuring enhanced security, higher throughput, and optimized power efficiency.

## Complete Design with Seal Ring:
![Complete Design](img/complete_design.png)

## Skills & Tools
* **RTL Design & Architecture:** 
    * SystemVerilog
    * Finite State Machine (FSM) optimization
    * Cryptographic ARX architectures
* **Design Verification:**
    * Directed functional testbench to validate:
        * Intermediate state logic
        * FSM branch coverage
        * Salt injection
        * Non-linearity & reproducibility
    * Waveform analysis
    * Cadence Xcelium & SimVision
* **Synthesis:**
    * RTL to GDSII full flow
    * Cadence Genus Synthesis Solution
* **Design for Test (DFT):**
    * Cadence Modus Automatic Test Pattern Generation (ATPG)
        * Verification test bench covered 98.35% of possible faults
    * Scan Chain Insertion
        * 72 tests
        * 3816 good comparisons
        * 0 miscomparisons
* **Place & Route**
    * Cadence Innovus Implementation
        * Floorplanning
            * I/O pad ring
        * Clock Tree Synthesis (CTS)
        * Routing
* **Sign-off:**
    * Physical Verification via Cadence Virtuoso PVS
        * Design Rule Checking (DRC)
        * Layout Versus Schematic (LVS)
    * Post-Route Timing Optimization (POSTR)
    * Power grid analysis via Cadence Voltus
* **Power & Performance Optimization:**
    * Static/dynamic four corner power analysis 
    * Thermal hotspot localization
    * Leakage power optimization strategies
        * Clock Gating
        * Power Gating

## Results & Key Metrics
### Implementation Snapshot (Innovus Summary of Flow)
The physical implementation flow successfully converged with positive slack and complete routing execution:

| Flow Stage | WNS (ns) | TNS (ns) | Density (%) | Instances | Area ($\mu m^2$) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Logic Synthesis** | 1.199 | 0 | 0.00 | 415 | 228,920 |
| **Floorplan** | - | - | 5.49 | 383 | 8,120 |
| **Clock Tree Synthesis (CTS)** | 0.983 | 0 | 5.54 | 383 | 8,195 |
| **Routing** | 0.831 | 0 | 5.54 | 383 | 8,195 |
| **Signoff Optmization** | 0.805 | 0 | 5.54 | 383 | 8,188 |

The design resulted in a positive slack of 0.805ns, meeting timing constraints.
### Innovus Summary of Flow
![Innovus](img/timing.png)

### Power Dissipation & Consumption Breakdown
| Power Component | Power (mW) | Percentage of Total |
| :--- | :---: | :---: |
| **Internal Power** | 10.56948 | 49.8387% |
| **Switching Power** | 10.63780 | 50.1609% |
| **Dynamic Power (Total)** | 21.20728 | 99.9996% |
| **Leakage (Static) Power** | 0.00008 | 0.0004% |
| **Total Core Power** | 21.20736 | 100.0% |

### Power Report
![Voltus Power Report](img/power_report.png)

## Architecture & Core Design
The ASIC processes a 32-bit input message streaming in one byte at a time to generate a secure 32-bit output hash digest. 

### Finite State Machine (FSM) & Dataflow
The internal architecture relies on a FSM controlled natively by counter values (`io_count`, `loop_count`) and intermediate computational bits, eliminating the need for an external instruction opcode.

* **IDLE:** Waits for start flag to be asserted to begin hashing.
* **INPUT:** Pipelined loading of the 32-bit data word over 4 clock cycles. This is necessary because of limited IO pin counts.
* **HASH_INIT:** Injects a secure internal salt value via a bitwise XOR operation (`32'hA5A55A5A`).
* **HASH_MIX:** Adds a large fractional prime constant (`32'h9E377989`) and rotates bit positions to introduce heavy non-linearity.
* **HASH_XOR:** Folds the data word by XOR-ing the upper 16 bits with the lower 16 bits.
* **HASH_DIFFUSE:** Inverts all bits conditionally to spread changes evenly across the word.
* **HASH_SCRAMBLE:** Scrambles bit positions based on intermediate results to lock in the avalanche effect before outputting the final hash digest.
* **OUTPUT:** Pipelined output of the 32-bit hash digest data over 4 clock cycles.

*The avalanche effect ensures that a small, single-bit variance in the input data yields a completely uncorrelated, unique output hash.*

![FSM](img/fsm.png)

### Architecture Block Diagram 
![Block Diagram 1](img/datapath_1.png)
![Block Diagram 2](img/datapath_2.png)

## Verification & Testbench Strategy
* **Pipelined Input/Output Validation:** 
Verified that byte-by-byte data loading/unloading over multiple cycles correctly assembled into the internal 32-bit registers without losing synchronization.
* **Intermediate Logic Verification:** 
Monitored individual state transitions to ensure that operations (such as salt injection and prime mixing math) matched expected mathematical models.
* **Edge/Corner Coverage:** 
Designed specific data inputs to trigger and test every conditional edge in the FSM transition path, resulting in 100% FSM code coverage.
* **Non-linearity & Reproducibility:** 
Verified that the same input data created the same output hash digest, and that similar input data produces unique and uncorrelated hash digest.

### Example of Waveform Analysis: Input Pipeline
![Input Pipleine Verification](img/pipeline_wave.png)

### Summary of Code Coverage
![Code Coverage](img/code_coverage.png)

### Automatic Test Pattern Generation
![ATPG](img/atpg.png)

## Physical Design & Implementation Flow
The project was brought from RTL to a tape-out ready layout using a standard industry-grade EDA toolchain:

1. **Synthesis & Optimization:** Compiled RTL description into a gate-level netlist using standard cell libraries.
2. **Floorplanning & Placement:** Established core constraints and placed standard cells with a target density optimization.
3. **Clock Tree Synthesis (CTS):** Synthesized a balanced clock network to minimize clock skew and optimize Worst Negative Slack (WNS).
4. **Routing:** Routed all signal nets using Cadence Innovus.
5. **Physical Sign-Off & Density Uniformity:** 
    * **Dummy Metal Fill:** Inserted unconnected metal layout structures to ensure uniform structural density and prevent dishing/erosion during chemical-mechanical polishing (CMP).
    * **Dummy Oxide Diffusion:** Utilized Shallow Trench Isolation (STI) dummy structures to normalize wafer etch rates and eliminate mechanical stress variances.
    * **DRC / LVS:** Successfully passed sign-off Design Rule Checking (DRC) using Cadence Virtuoso PVS.

### GDSII
![GDSII](img/gdsii.png)

## Limitations
I recognize that the test bench was not as robust as is expected in industry. This is because we relied on visual analysis of waves, and human identification of edge cases for verification. In the future, I would implement:
* SystemVerilog Assertions (SVA) to automatically flag errors
* UVM for modularity and randomization of test cases

I would also include covergroups to ensure functional coverage. We could not feasibly verify that our architecture does not repeat the same hash digest output for two different input streams.

Additionally, our design outputs a 1-to-1 hash digest (32-bit input, 32-bit ouput). To vary the input size that our chip can operate at, we would need to implement circuitry to select a fixed-ssize output.

## Group Members & Credits
* Cody Chun
* Ian Setia 
* Michael Yang
* Andrew Linares

We designed the high-level architecture as a group, meeting initially to plan the architecture and delegate tasks. I took ownership of the verification test bench. I also ran the scripts for synthesis, code coverage, place and route, and sign-off in the Cadence EDA Suite. As a team, we did the I/O floorplanning, power analysis, and checks (DRC, Antenna, Wirebonding).

Dr. Matthew Morrison provided necessary scripts for automating synthesis, code coverage, place and route, and sign-off, and coordinated our shuttle tapeout.