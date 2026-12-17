.. _tool_compatibility:

##################################################################################################################################
Tool Compatibility
##################################################################################################################################
This section presents an overview of known issues with different simulators.

**********************************************************************************************************************************
GHDL
**********************************************************************************************************************************
.. list-table::
   :header-rows: 1
   :widths: 14 46 22 18
   :class: wrap-table

   * - Module
     - Issue
     - Detected in version
     - Status in UVVM
   * - AXI-Stream
     - GHDL crashes due to a memory allocation error when instantiating an AXI-Stream VVC.
     - GHDL 5.0.0-dev (4.0.0.r24.g14b411c57)
     - Workaround in v2 2024.07.03

**********************************************************************************************************************************
Modelsim / Questa
**********************************************************************************************************************************
.. list-table::
   :header-rows: 1
   :widths: 14 46 22 18
   :class: wrap-table

   * - Module
     - Issue
     - Detected in version
     - Status in UVVM
   * - Functional Coverage
     - Using sample_coverage() with transition bins can cause a false match.
     - Modelsim PE 2023.1 (fixed in 2024.2)
     - Workaround in v2 2024.03.08
   * - General
     - Known bugs that might prevent UVVM from working properly.
     - Questa Sim 19.2, Modelsim 19.2
     - No workaround available

**********************************************************************************************************************************
NVC
**********************************************************************************************************************************
.. list-table::
   :header-rows: 1
   :widths: 14 46 22 18
   :class: wrap-table

   * - Module
     - Issue
     - Detected in version
     - Status in UVVM
   * - SPI
     - NVC does not return the correct timestamp when using the ``'last_active`` attribute during a ``wait until`` statement.
     - NVC 1.14.0 (1.14.0.r33.gbb35ff9a), using LLVM 18.1.6
     - Workaround in v2 2025.08.18

**********************************************************************************************************************************
Riviera-PRO
**********************************************************************************************************************************
.. list-table::
   :header-rows: 1
   :widths: 14 46 22 18
   :class: wrap-table

   * - Module
     - Issue
     - Detected in version
     - Status in UVVM
   * - Clock Generator
     - The initial configuration for the clock_name, clock_period and clock_high_time given by the VVC generics is not assigned.
     - Riviera-PRO 2025.04.139.9738
     - Workaround in v2 2025.09.17
   * - Avalon-ST
     - Passing an element of an unconstrained record port to an unconstrained signal parameter can give the parameter the wrong
       range. This gives a false unwanted transaction alert in the Avalon-ST VVC.
     - Riviera-PRO 2026.04.098.10197
     - No workaround available

**********************************************************************************************************************************
Vivado Simulator (Xsim)
**********************************************************************************************************************************
.. list-table::
   :header-rows: 1
   :widths: 14 46 22 18
   :class: wrap-table

   * - Module
     - Issue
     - Detected in version
     - Status in UVVM
   * - General
     - Using the ``'last_event`` or ``'last_active`` attribute on an element of a record signal with unconstrained elements makes
       the elaboration (xelab) crash. This affects user testbenches as well. Use an intermediate signal instead.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
   * - APB, Wishbone
     - Xsim ignores the default value of a port whose type is a record with unconstrained elements. The VVC interface signals are
       ``'U'`` until the first access.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
   * - Avalon-ST
     - Copying an array with unconstrained elements from an access type (``ptr.all``) gives an array with only ``'U'`` values.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
   * - Avalon-ST
     - A type conversion of an element of an unconstrained record parameter inside nested loops gives a wrong value. The number of
       empty symbols was read as 0.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
   * - AXI-Lite
     - Xsim returns the wrong length of an element of a nested record with an unconstrained element when the same record type is
       used with different widths in one testbench. This gives a run-time error in the AXI-Lite VVC.
     - Vivado 2026.2 (SW Build 6713330)
     - No workaround available
   * - AXI-Stream
     - A constant of a partially constrained array subtype with a range set at run time allocates about 2 GB of memory, or makes
       the simulator crash.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
   * - RGMII
     - The elements of an aggregate passed directly to a t_byte_array parameter keep the ``to`` direction of the bit-string
       literals, so a slice of an element fails.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
   * - SPI
     - The elaboration (xelab) crashes on the ``'last_active`` attribute of a signal parameter.
     - Vivado 2026.2 (SW Build 6713330)
     - Workaround in v2 2026.12.17
