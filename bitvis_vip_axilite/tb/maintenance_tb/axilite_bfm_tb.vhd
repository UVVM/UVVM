--================================================================================================================================
-- Copyright 2024 UVVM
-- Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0 and in the provided LICENSE.TXT.
--
-- Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on
-- an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and limitations under the License.
--================================================================================================================================
-- Note : Any functionality not explicitly described in the documentation is subject to change at any time
----------------------------------------------------------------------------------------------------------------------------------

------------------------------------------------------------------------------------------
-- Description   : See library quick reference (under 'doc') and README-file(s)
------------------------------------------------------------------------------------------

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

library uvvm_util;
context uvvm_util.uvvm_util_context;

library bitvis_vip_axilite;
use bitvis_vip_axilite.axilite_bfm_pkg.all;

--hdlregression:tb
-- Test case entity
entity axilite_bfm_tb is
  generic(
    GC_TESTCASE : string := "UVVM"
  );
end entity;

-- Test case architecture
architecture func of axilite_bfm_tb is

  constant C_CLK_PERIOD   : time    := 10 ns;
  constant C_ADDR_WIDTH_1 : natural := 32;
  constant C_DATA_WIDTH_1 : natural := 32;
  constant C_ADDR_WIDTH_2 : natural := 32;
  constant C_DATA_WIDTH_2 : natural := 64;

  constant C_INTERFACE_1 : natural := 1;
  constant C_INTERFACE_2 : natural := 2;

  signal clk       : std_logic := '0';
  signal areset    : std_logic := '0';
  signal clock_ena : boolean   := false;

  -- signals
  -- The axilite interface is gathered in one record, so procedures that use the
  -- axilite interface have less arguments
  signal axilite_if_1 : t_axilite_if(write_address_channel(awaddr(C_ADDR_WIDTH_1 - 1 downto 0)),
                                     write_data_channel(wdata(C_DATA_WIDTH_1 - 1 downto 0),
                                                        wstrb((C_DATA_WIDTH_1 / 8) - 1 downto 0)),
                                     read_address_channel(araddr(C_ADDR_WIDTH_1 - 1 downto 0)),
                                     read_data_channel(rdata(C_DATA_WIDTH_1 - 1 downto 0))) := init_axilite_if_signals(C_ADDR_WIDTH_1, C_DATA_WIDTH_1);

  signal axilite_if_2 : t_axilite_if(write_address_channel(awaddr(C_ADDR_WIDTH_2 - 1 downto 0)),
                                     write_data_channel(wdata(C_DATA_WIDTH_2 - 1 downto 0),
                                                        wstrb((C_DATA_WIDTH_2 / 8) - 1 downto 0)),
                                     read_address_channel(araddr(C_ADDR_WIDTH_2 - 1 downto 0)),
                                     read_data_channel(rdata(C_DATA_WIDTH_2 - 1 downto 0))) := init_axilite_if_signals(C_ADDR_WIDTH_2, C_DATA_WIDTH_2);

  -- Number of handshakes and number of stall cycles (VALID high and READY low) before the last handshake on interface 1
  type t_ready_monitor is record
    num_handshakes : natural;
    stall_cycles   : natural;
  end record;
  signal bready_monitor : t_ready_monitor := (0, 0);
  signal rready_monitor : t_ready_monitor := (0, 0);

  procedure monitor_ready(
    signal clk     : in std_logic;
    signal valid   : in std_logic;
    signal ready   : in std_logic;
    signal monitor : inout t_ready_monitor
  ) is
    variable v_stall_cycles : natural := 0;
  begin
    loop
      wait until rising_edge(clk);
      if valid = '1' and ready = '1' then
        monitor        <= (monitor.num_handshakes + 1, v_stall_cycles);
        v_stall_cycles := 0;
      elsif valid = '1' then
        v_stall_cycles := v_stall_cycles + 1;
      else
        v_stall_cycles := 0;
      end if;
    end loop;
  end procedure monitor_ready;

begin
  -----------------------------
  -- Instantiate Testharness
  -----------------------------
  i_test_harness : entity work.axilite_th(struct_bfm)
    generic map(
      C_DATA_WIDTH_1 => C_DATA_WIDTH_1,
      C_ADDR_WIDTH_1 => C_ADDR_WIDTH_1,
      C_DATA_WIDTH_2 => C_DATA_WIDTH_2,
      C_ADDR_WIDTH_2 => C_ADDR_WIDTH_2
    )
    port map(
      clk          => clk,
      areset       => areset,
      axilite_if_1 => axilite_if_1,
      axilite_if_2 => axilite_if_2
    );

  -- Set up clock generator
  p_clock : clock_generator(clk, clock_ena, C_CLK_PERIOD, "Axilite CLK");

  -- Monitor the BREADY and RREADY stall cycles
  p_bready_monitor : monitor_ready(clk, axilite_if_1.write_response_channel.bvalid, axilite_if_1.write_response_channel.bready, bready_monitor);
  p_rready_monitor : monitor_ready(clk, axilite_if_1.read_data_channel.rvalid, axilite_if_1.read_data_channel.rready, rready_monitor);

  ------------------------------------------------
  -- PROCESS: p_main
  ------------------------------------------------
  p_main : process
    constant C_SCOPE : string := C_TB_SCOPE_DEFAULT;

    -- returned read data
    variable v_read_data_1      : std_logic_vector(C_DATA_WIDTH_1 - 1 downto 0);
    variable v_read_data_2      : std_logic_vector(C_DATA_WIDTH_2 - 1 downto 0);
    -- BFM config
    variable axilite_bfm_config : t_axilite_bfm_config := C_AXILITE_BFM_CONFIG_DEFAULT;
    -- start time of a check
    variable v_start_time       : time;
    -- BREADY and RREADY delay test
    variable v_b_stall_cycles : natural;
    variable v_r_stall_cycles : natural;
    variable v_b_varied       : boolean;
    variable v_r_varied       : boolean;

    -- Used to make the BFM time out
    alias dut_awready is << signal i_test_harness.i_axilite_slave_1.S_AXI_AWREADY : std_logic >>;
    alias dut_wready  is << signal i_test_harness.i_axilite_slave_1.S_AXI_WREADY  : std_logic >>;
    alias dut_bvalid  is << signal i_test_harness.i_axilite_slave_1.S_AXI_BVALID  : std_logic >>;
    alias dut_arready is << signal i_test_harness.i_axilite_slave_1.S_AXI_ARREADY : std_logic >>;
    alias dut_rvalid  is << signal i_test_harness.i_axilite_slave_1.S_AXI_RVALID  : std_logic >>;

    -- overload for this testbench
    procedure axilite_write(
      signal axilite_if : inout t_axilite_if;
      addr_value        : in unsigned;
      data_value        : in std_logic_vector
    ) is
    begin
      axilite_write(addr_value, data_value, "", clk, axilite_if, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);
    end;

    -- overload for this testbench
    procedure axilite_write(
      signal axilite_if : inout t_axilite_if;
      addr_value        : in unsigned;
      data_value        : in std_logic_vector;
      byte_enable       : in std_logic_vector
    ) is
    begin
      axilite_write(addr_value, data_value, byte_enable, "", clk, axilite_if, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);
    end;

    -- axilite read and return read data
    procedure axilite_read(
      read_value : out std_logic_vector;
      interface  : in natural range 1 to 2;
      addr_value : in unsigned
    ) is
      variable v_read_data_if_1 : std_logic_vector(C_DATA_WIDTH_1 - 1 downto 0) := (others => '0');
      variable v_read_data_if_2 : std_logic_vector(C_DATA_WIDTH_2 - 1 downto 0) := (others => '0');
    begin
      case interface is
        when 1 =>
          axilite_read(addr_value, v_read_data_if_1, "", clk, axilite_if_1, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);
          read_value := v_read_data_if_1;
        when others =>                  --2
          axilite_read(addr_value, v_read_data_if_2, "", clk, axilite_if_2, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);
          read_value := v_read_data_if_2;
      end case;
    end;

    -- overload for this testbench
    procedure axilite_check(
      signal axilite_if : inout t_axilite_if;
      addr_value        : in unsigned;
      data_exp          : in std_logic_vector
    ) is
    begin
      axilite_check(addr_value, data_exp, "", clk, axilite_if, ERROR, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);
    end;

    -- Writes and checks a register, then checks that the number of BREADY and RREADY stall cycles is in the given range
    procedure check_ready_stall_cycles(
      constant min_cycles : in natural;
      constant max_cycles : in natural;
      constant msg        : in string
    ) is
      constant C_NUM_B_HANDSHAKES : natural := bready_monitor.num_handshakes;
      constant C_NUM_R_HANDSHAKES : natural := rready_monitor.num_handshakes;
    begin
      axilite_write(axilite_if_1, x"0006000", x"44444444");
      axilite_check(axilite_if_1, x"0006000", x"44444444");
      wait until falling_edge(clk);     -- Let the monitors update
      check_value(bready_monitor.num_handshakes, C_NUM_B_HANDSHAKES + 1, ERROR, msg & ", number of BREADY handshakes", C_SCOPE);
      check_value(rready_monitor.num_handshakes, C_NUM_R_HANDSHAKES + 1, ERROR, msg & ", number of RREADY handshakes", C_SCOPE);
      check_value_in_range(bready_monitor.stall_cycles, min_cycles, max_cycles, ERROR, msg & ", BREADY stall cycles", C_SCOPE);
      check_value_in_range(rready_monitor.stall_cycles, min_cycles, max_cycles, ERROR, msg & ", RREADY stall cycles", C_SCOPE);
    end procedure check_ready_stall_cycles;

    procedure set_ready_delay(
      constant num_pipe_stages        : in integer;
      constant max_random_pipe_stages : in natural := C_AXILITE_BFM_CONFIG_DEFAULT.num_b_max_random_pipe_stages
    ) is
    begin
      axilite_bfm_config.num_b_pipe_stages            := num_pipe_stages;
      axilite_bfm_config.num_r_pipe_stages            := num_pipe_stages;
      axilite_bfm_config.num_b_max_random_pipe_stages := max_random_pipe_stages;
      axilite_bfm_config.num_r_max_random_pipe_stages := max_random_pipe_stages;
    end procedure set_ready_delay;

  begin
    -- To avoid that log files from different test cases (run in separate
    -- simulations) overwrite each other.
    set_log_file_name(GC_TESTCASE & "_Log.txt");
    set_alert_file_name(GC_TESTCASE & "_Alert.txt");

    -- override default config with settings for this testbench
    axilite_bfm_config.clock_period             := C_CLK_PERIOD;
    axilite_bfm_config.max_wait_cycles          := 10;
    axilite_bfm_config.max_wait_cycles_severity := ERROR;
    axilite_bfm_config.num_aw_pipe_stages       := 2;
    axilite_bfm_config.num_w_pipe_stages        := 1;
    axilite_bfm_config.num_ar_pipe_stages       := 2;
    axilite_bfm_config.num_r_pipe_stages        := 1;
    axilite_bfm_config.num_b_pipe_stages        := 2;

    -- Print the configuration to the log
    report_global_ctrl(VOID);
    report_msg_id_panel(VOID);

    enable_log_msg(ALL_MESSAGES);
    disable_log_msg(ID_POS_ACK);
    --disable_log_msg(ALL_MESSAGES);
    --enable_log_msg(ID_LOG_HDR);

    log(ID_LOG_HDR, "Start Simulation of TB for AXILITE 1", C_SCOPE);
    ------------------------------------------------------------
    clock_ena <= true;                  -- the axilite_reset routine assumes the clock is running
    gen_pulse(areset, 10 * C_CLK_PERIOD, "Pulsing reset for 10 clock periods");

    log("Do some axilite writes");
    -- write some data; the current axislave isn't very implemented - doesn't
    -- have FIFO, and just has one RW slave register at addr_valueess 0x6000
    axilite_write(axilite_if_1, x"0000", x"5555");
    axilite_write(axilite_if_1, x"1000", x"befbeef"); -- op0
    axilite_write(axilite_if_1, x"2000", x"efbeef"); -- op1
    axilite_write(axilite_if_1, x"3000", x"beef"); -- op2
    axilite_write(axilite_if_1, x"6000", x"54321"); -- rw reg

    axilite_read(v_read_data_1, C_INTERFACE_1, x"3000");
    axilite_read(v_read_data_1, C_INTERFACE_1, x"6000");

    check_value(v_read_data_1, x"54321", error, "verifying read data on interface 1.");

    log("Check the written data");
    -- check that is was correctly written (calls axilite_read)
    axilite_check(axilite_if_1, x"0006000", x"54321");
    axilite_write(axilite_if_1, x"0006000", x"abba1972");
    axilite_check(axilite_if_1, x"0006000", x"abba1972");

    -- verify that a warning arises if the data is not what is expected
    increment_expected_alerts(WARNING, 1);
    axilite_check(x"0006000", x"00000000", "", clk, axilite_if_1, WARNING, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);

    -- Test byte_enable functionality
    log("Checking write with byte_enable");
    axilite_write(axilite_if_1, x"0006000", x"0");
    axilite_write(axilite_if_1, x"0006000", x"abba1972", "0011");
    axilite_check(axilite_if_1, x"0006000", x"00001972");
    axilite_write(axilite_if_1, x"0006000", x"0");
    axilite_write(axilite_if_1, x"0006000", x"abba1972", "1100");
    axilite_check(axilite_if_1, x"0006000", x"abba0000");

    log(ID_LOG_HDR, "Start Simulation of TB for AXILITE 2", C_SCOPE);
    ------------------------------------------------------------
    -- Change config to default
    --axilite_bfm_config := C_AXILITE_BFM_CONFIG_DEFAULT;

    log("Do some axilite writes");
    -- write some data; the current axislave isn't very implemented - doesn't
    -- have FIFO, and just has one RW slave register at addr_valueess 0x6000
    axilite_write(axilite_if_2, x"0000", x"5555");
    axilite_write(axilite_if_2, x"0010", x"befbeef"); -- op0
    axilite_write(axilite_if_2, x"0020", x"efbeef"); -- op1
    axilite_write(axilite_if_2, x"0030", x"beef"); -- op2
    axilite_write(axilite_if_2, x"0040", x"54321"); -- op3
    axilite_write(axilite_if_2, x"0060", x"54321"); -- rw reg

    axilite_read(v_read_data_2, C_INTERFACE_2, x"0030");
    axilite_read(v_read_data_2, C_INTERFACE_2, x"0040");
    axilite_read(v_read_data_2, C_INTERFACE_2, x"0060");

    check_value(v_read_data_2, x"54321", error, "verifying read data on interface 2.");

    log("Check the written data");
    -- check that is was correctly written
    axilite_check(axilite_if_2, x"0000", x"5555");
    axilite_check(axilite_if_2, x"0010", x"befbeef");
    axilite_check(axilite_if_2, x"0020", x"efbeef");
    axilite_check(axilite_if_2, x"0030", x"beef");
    axilite_check(axilite_if_2, x"0040", x"54321");
    axilite_write(axilite_if_2, x"0000040", x"abba1972");
    axilite_check(axilite_if_2, x"0000040", x"abba1972");

    -- verify that a warning arises if the data is not what is expected
    increment_expected_alerts(WARNING, 1);
    axilite_check(x"0000040", x"00000000", "", clk, axilite_if_2, WARNING, C_SCOPE, shared_msg_id_panel, axilite_bfm_config);

    -- Test byte_enable functionality
    log("Checking write with byte_enable");

    axilite_write(axilite_if_2, x"0000040", x"0");
    axilite_write(axilite_if_2, x"0000040", x"afaf1191", "00000011");
    axilite_check(axilite_if_2, x"0000040", x"00001191");
    axilite_write(axilite_if_2, x"0000040", x"0");
    axilite_write(axilite_if_2, x"0000040", x"afaf1191", "00001100");
    axilite_check(axilite_if_2, x"0000040", x"afaf0000");

    -- Test expected response.
    axilite_bfm_config.expected_response          := SLVERR; -- Will always be OKAY in DUT.
    axilite_bfm_config.expected_response_severity := TB_WARNING;
    increment_expected_alerts(TB_WARNING, 1);
    axilite_write(axilite_if_2, x"0000040", x"0");

    axilite_bfm_config.expected_response := DECERR; -- Will always be OKAY in DUT.
    increment_expected_alerts(TB_WARNING, 1);
    axilite_write(axilite_if_2, x"0000040", x"afaf1191", "00001100");

    ------------------------------------------------------------
    log(ID_LOG_HDR, "Testing that the channels are released after a timeout", C_SCOPE);
    ------------------------------------------------------------
    -- max_wait_cycles = 10 and max_wait_cycles_severity = ERROR from the start of the test
    axilite_bfm_config.expected_response := OKAY;
    -- BREADY and RREADY only go high without BVALID and RVALID when there is no delay
    set_ready_delay(0);

    log(ID_SEQUENCER, "Timeout waiting for AWREADY", C_SCOPE);
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for AWREADY", C_SCOPE);
    dut_awready <= force '0';
    axilite_write(axilite_if_1, x"0006000", x"11111111");
    dut_awready <= release;
    wait until rising_edge(clk);
    check_value(axilite_if_1.write_address_channel.awvalid, '0', ERROR, "Checking that AWVALID is released", C_SCOPE);

    log(ID_SEQUENCER, "Timeout waiting for WREADY", C_SCOPE);
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for WREADY", C_SCOPE);
    dut_wready <= force '0';
    axilite_write(axilite_if_1, x"0006000", x"11111111");
    dut_wready <= release;
    wait until rising_edge(clk);
    check_value(axilite_if_1.write_data_channel.wvalid, '0', ERROR, "Checking that WVALID is released", C_SCOPE);

    log(ID_SEQUENCER, "Timeout waiting for BVALID", C_SCOPE);
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for BVALID", C_SCOPE);
    dut_bvalid <= force '0';
    axilite_write(axilite_if_1, x"0006000", x"11111111");
    dut_bvalid <= release;
    wait until rising_edge(clk);
    check_value(axilite_if_1.write_response_channel.bready, '0', ERROR, "Checking that BREADY is released", C_SCOPE);

    log(ID_SEQUENCER, "Timeout waiting for ARREADY", C_SCOPE);
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for ARREADY", C_SCOPE);
    dut_arready <= force '0';
    axilite_read(v_read_data_1, C_INTERFACE_1, x"0006000");
    dut_arready <= release;
    wait until rising_edge(clk);
    check_value(axilite_if_1.read_address_channel.arvalid, '0', ERROR, "Checking that ARVALID is released", C_SCOPE);

    log(ID_SEQUENCER, "Timeout waiting for RVALID", C_SCOPE);
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for RVALID", C_SCOPE);
    dut_rvalid <= force '0';
    axilite_read(v_read_data_1, C_INTERFACE_1, x"0006000");
    dut_rvalid <= release;
    wait until rising_edge(clk);
    check_value(axilite_if_1.read_data_channel.rready, '0', ERROR, "Checking that RREADY is released", C_SCOPE);

    log(ID_SEQUENCER, "Checking that the bus works after the timeouts", C_SCOPE);
    axilite_write(axilite_if_1, x"0006000", x"22222222");
    axilite_check(axilite_if_1, x"0006000", x"22222222");

    ------------------------------------------------------------
    log(ID_LOG_HDR, "Testing that read and write responses are kept apart in the slave", C_SCOPE);
    ------------------------------------------------------------
    log(ID_SEQUENCER, "Write with RREADY held high", C_SCOPE);
    axilite_if_1.read_data_channel.rready <= force '1';
    axilite_write(axilite_if_1, x"0006000", x"33333333");
    axilite_if_1.read_data_channel.rready <= release;
    axilite_check(axilite_if_1, x"0006000", x"33333333");

    log(ID_SEQUENCER, "Read with BREADY held high, expecting no BVALID", C_SCOPE);
    v_start_time                               := now;
    axilite_if_1.write_response_channel.bready <= force '1';
    axilite_check(axilite_if_1, x"0006000", x"33333333");
    axilite_if_1.write_response_channel.bready <= release;
    check_stable(dut_bvalid, now - v_start_time, ERROR, "Checking that BVALID is not set during a read", C_SCOPE);

    ------------------------------------------------------------
    log(ID_LOG_HDR, "Testing the BREADY and RREADY delay", C_SCOPE);
    ------------------------------------------------------------
    axilite_bfm_config.max_wait_cycles          := 10;
    axilite_bfm_config.max_wait_cycles_severity := ERROR;

    log(ID_SEQUENCER, "Default delay", C_SCOPE);
    set_ready_delay(C_AXILITE_BFM_CONFIG_DEFAULT.num_b_pipe_stages);
    check_value(C_AXILITE_BFM_CONFIG_DEFAULT.num_r_pipe_stages, C_AXILITE_BFM_CONFIG_DEFAULT.num_b_pipe_stages, ERROR, "Same default for both channels", C_SCOPE);
    check_ready_stall_cycles(0, 0, "Default delay");

    log(ID_SEQUENCER, "Fixed delay, also higher than max_wait_cycles which only limits the wait for VALID", C_SCOPE);
    for i in 1 to 12 loop
      set_ready_delay(i);
      check_ready_stall_cycles(i, i, "Fixed delay of " & to_string(i));
    end loop;

    log(ID_SEQUENCER, "Random delay", C_SCOPE);
    set_ready_delay(C_RANDOM, 1);
    check_ready_stall_cycles(1, 1, "Random delay with maximum 1");
    set_ready_delay(C_RANDOM, 15);
    v_b_varied := false;
    v_r_varied := false;
    for i in 1 to 10 loop
      v_b_stall_cycles := bready_monitor.stall_cycles;
      v_r_stall_cycles := rready_monitor.stall_cycles;
      check_ready_stall_cycles(1, 15, "Random delay with maximum 15");
      if i > 1 then
        v_b_varied := v_b_varied or bready_monitor.stall_cycles /= v_b_stall_cycles;
        v_r_varied := v_r_varied or rready_monitor.stall_cycles /= v_r_stall_cycles;
      end if;
    end loop;
    check_value(v_b_varied, ERROR, "Checking that the random BREADY delay changes", C_SCOPE);
    check_value(v_r_varied, ERROR, "Checking that the random RREADY delay changes", C_SCOPE);

    log(ID_SEQUENCER, "Invalid delay, expecting one alert per channel and no delay", C_SCOPE);
    increment_expected_alerts_and_stop_limit(TB_ERROR, 2, "Expecting alerts for a negative delay", C_SCOPE);
    set_ready_delay(-2);
    check_ready_stall_cycles(0, 0, "Negative delay");
    increment_expected_alerts_and_stop_limit(TB_ERROR, 2, "Expecting alerts for a random delay with maximum 0", C_SCOPE);
    set_ready_delay(C_RANDOM, 0);
    check_ready_stall_cycles(0, 0, "Random delay with maximum 0");

    log(ID_SEQUENCER, "Timeout waiting for BVALID and RVALID with a delay", C_SCOPE);
    set_ready_delay(3);
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for BVALID", C_SCOPE);
    dut_bvalid <= force '0';
    axilite_write(axilite_if_1, x"0006000", x"11111111");
    dut_bvalid <= release;
    wait until rising_edge(clk);
    gen_pulse(areset, C_CLK_PERIOD, "Resetting the slave to clear the transfers it accepted while the signal was forced");
    increment_expected_alerts_and_stop_limit(ERROR, 1, "Expecting timeout waiting for RVALID", C_SCOPE);
    dut_rvalid <= force '0';
    axilite_read(v_read_data_1, C_INTERFACE_1, x"0006000");
    dut_rvalid <= release;
    wait until rising_edge(clk);
    gen_pulse(areset, C_CLK_PERIOD, "Resetting the slave to clear the transfers it accepted while the signal was forced");
    set_ready_delay(0);
    check_ready_stall_cycles(0, 0, "Bus works after the timeouts");

    -----------------------------------------------------------------------------
    -- Ending the simulation
    -----------------------------------------------------------------------------
    wait for 1000 ns;                   -- to allow some time for completion
    report_alert_counters(FINAL);       -- Report final counters and print conclusion for simulation (Success/Fail)
    log(ID_LOG_HDR, "SIMULATION COMPLETED", C_SCOPE);

    -- Finish the simulation
    std.env.stop;
    wait;                               -- to stop completely

  end process p_main;
end func;
