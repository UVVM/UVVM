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

---------------------------------------------------------------------------------------------
-- Description : See library quick reference (under 'doc') and README-file(s)
---------------------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library std;
use std.textio.all;

library uvvm_util;
context uvvm_util.uvvm_util_context;

--================================================================================================================================
--================================================================================================================================
package avalon_st_bfm_pkg is

  --==========================================================================================
  -- Types and constants for AVALON_ST BFM
  --==========================================================================================
  constant C_BFM_SCOPE : string := "AVALON_ST BFM";

  -- Constants for the maximum sizes to use in this BFM. Can be modified in adaptations_pkg.
  constant C_MAX_BITS_PER_SYMBOL  : positive := C_AVALON_ST_BFM_MAX_BITS_PER_SYMBOL;
  constant C_MAX_SYMBOLS_PER_BEAT : positive := C_AVALON_ST_BFM_MAX_SYMBOLS_PER_BEAT;
  constant C_MAX_WORDS            : positive := C_AVALON_ST_BFM_MAX_DATA_WORDS;

  -- Interface record for BFM signals
  type t_avalon_st_if is record
    channel         : std_logic_vector; -- Channel number for data being transferred on the current cycle.
    data            : std_logic_vector; -- Data. Width is constrained when the procedure is called.
    data_error      : std_logic_vector; -- Bit mask to mark errors affecting the data on the current cycle. (NOT IMPLEMENTED)
    ready           : std_logic;        -- Backpressure.
    valid           : std_logic;        -- Data valid.
    empty           : std_logic_vector; -- Number of symbols that are empty (not valid).
    end_of_packet   : std_logic;        -- Active during the last symbol of the packet.
    start_of_packet : std_logic;        -- Active during the first symbol of the packet.
  end record;

  -- Configuration record to be assigned in the test harness.
  type t_avalon_st_bfm_config is record
    -- Common
    max_wait_cycles                : natural;               -- Used for setting the maximum cycles to wait before an alert is issued when waiting for ready or valid signals from the DUT.
    max_wait_cycles_severity       : t_alert_level;         -- Severity if max_wait_cycles expires.
    clock_period                   : time;                  -- Period of the clock signal.
    clock_period_margin            : time;                  -- Input clock period margin to specified clock_period
    clock_margin_severity          : t_alert_level;         -- The above margin will have this severity
    setup_time                     : time;                  -- Setup time for generated signals, set to clock_period/4
    hold_time                      : time;                  -- Hold time for generated signals, set to clock_period/4
    bfm_sync                       : t_bfm_sync;            -- Synchronisation of the BFM procedures, i.e. using clock signals, using setup_time and hold_time.
    match_strictness               : t_match_strictness;    -- Matching strictness for std_logic values in check procedures.
    symbol_width                   : natural;               -- Number of data bits per symbol.
    first_symbol_in_msb            : boolean;               -- Symbol ordering. When true, first-order symbol is in most significant bits.
    max_channel                    : natural;               -- Maximum number of channels that the interface supports.
    use_packet_transfer            : boolean;               -- When true, packet signals are enabled: start_of_packet, end_of_packet & empty.
    -- config for avalon_st_transmit()
    valid_low_at_word_idx          : integer;               -- Word index where the Source BFM shall deassert valid
    valid_low_multiple_random_prob : real range 0.0 to 1.0; -- Probability of how often valid shall be deasserted when using C_MULTIPLE_RANDOM
    valid_low_duration             : integer;               -- Number of clock cycles to deassert valid
    valid_low_max_random_duration  : integer;               -- Maximum number of clock cycles to deassert valid when using C_RANDOM
    -- config for avalon_st_receive()
    ready_low_at_word_idx          : integer;               -- Word index where the Sink BFM shall deassert ready
    ready_low_multiple_random_prob : real range 0.0 to 1.0; -- Probability of how often ready shall be deasserted when using C_MULTIPLE_RANDOM
    ready_low_duration             : integer;               -- Number of clock cycles to deassert ready
    ready_low_max_random_duration  : integer;               -- Maximum number of clock cycles to deassert ready when using C_RANDOM
    ready_default_value            : std_logic;             -- Which value the BFM shall set ready to between accesses.
    -- Common
    id_for_bfm                     : t_msg_id; -- The message ID used as a general message ID in the BFM
  end record;

  -- Define the default value for the BFM config
  constant C_AVALON_ST_BFM_CONFIG_DEFAULT : t_avalon_st_bfm_config := (
    max_wait_cycles                => 1000,
    max_wait_cycles_severity       => ERROR,
    clock_period                   => C_UNDEFINED_TIME,
    clock_period_margin            => 0 ns,
    clock_margin_severity          => TB_ERROR,
    setup_time                     => C_UNDEFINED_TIME,
    hold_time                      => C_UNDEFINED_TIME,
    bfm_sync                       => SYNC_ON_CLOCK_ONLY,
    match_strictness               => MATCH_EXACT,
    symbol_width                   => 8,
    first_symbol_in_msb            => true,
    max_channel                    => 0,
    use_packet_transfer            => true,
    valid_low_at_word_idx          => 0,
    valid_low_multiple_random_prob => 0.5,
    valid_low_duration             => 0,
    valid_low_max_random_duration  => 5,
    ready_low_at_word_idx          => 0,
    ready_low_multiple_random_prob => 0.5,
    ready_low_duration             => 0,
    ready_low_max_random_duration  => 5,
    ready_default_value            => '0',
    id_for_bfm                     => ID_BFM
  );

  --==========================================================================================
  -- BFM procedures
  --==========================================================================================
  -- This function returns an Avalon-ST interface with initialized signals.
  -- All BFM output signals are initialized to 0, except for ready which is set from config
  -- All BFM input signals are initialized to Z
  function init_avalon_st_if_signals(
    is_master        : boolean;         -- When true, this BFM drives data signals
    channel_width    : natural;
    data_width       : natural;
    data_error_width : natural;
    empty_width      : natural;
    config           : t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) return t_avalon_st_if;

  ---------------------------------------------------------------------------------------------
  -- Avalon-ST Transmit
  -- BFM -> DUT
  ---------------------------------------------------------------------------------------------
  -- This overload shall be used only by the VVC
  procedure avalon_st_transmit(
    constant channel_value : in std_logic_vector;
    constant data_array    : in t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    signal   ready_delayed : in std_logic;
    constant ready_latency : in natural;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  );

  procedure avalon_st_transmit(
    constant channel_value : in std_logic_vector;
    constant data_array    : in t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  );

  procedure avalon_st_transmit(
    constant data_array   : in t_slv_array;
    constant msg          : in string                 := "";
    signal   clk          : in std_logic;
    signal   avalon_st_if : inout t_avalon_st_if;
    constant scope        : in string                 := C_BFM_SCOPE;
    constant msg_id_panel : in t_msg_id_panel         := shared_msg_id_panel;
    constant config       : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  );

  ---------------------------------------------------------------------------------------------
  -- Avalon-ST Receive
  -- DUT -> BFM
  ---------------------------------------------------------------------------------------------

  -- This overload shall be used only by the VVC
  procedure avalon_st_receive(
    variable channel_value : out std_logic_vector;
    variable data_array    : out t_slv_array;
    variable num_words     : out natural;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    signal   ready_delayed : in std_logic;
    constant ready_latency : in natural;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  );

  procedure avalon_st_receive(
    variable channel_value : out std_logic_vector;
    variable data_array    : out t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  );

  procedure avalon_st_receive(
    variable data_array    : out t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  );

  procedure avalon_st_receive(
    variable data_array    : out t_slv_array;
    variable num_words     : out natural;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  );

  ---------------------------------------------------------------------------------------------
  -- Avalon-ST Expect
  ---------------------------------------------------------------------------------------------
  -- This overload shall be used only by the VVC
  procedure avalon_st_expect(
    constant channel_exp   : in std_logic_vector;
    constant data_exp      : in t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    signal   ready_delayed : in std_logic;
    constant ready_latency : in natural;
    constant alert_level   : in t_alert_level          := error;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  );

  procedure avalon_st_expect(
    constant channel_exp  : in std_logic_vector;
    constant data_exp     : in t_slv_array;
    constant msg          : in string                 := "";
    signal   clk          : in std_logic;
    signal   avalon_st_if : inout t_avalon_st_if;
    constant alert_level  : in t_alert_level          := error;
    constant scope        : in string                 := C_BFM_SCOPE;
    constant msg_id_panel : in t_msg_id_panel         := shared_msg_id_panel;
    constant config       : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  );

  procedure avalon_st_expect(
    constant data_exp     : in t_slv_array;
    constant msg          : in string                 := "";
    signal   clk          : in std_logic;
    signal   avalon_st_if : inout t_avalon_st_if;
    constant alert_level  : in t_alert_level          := error;
    constant scope        : in string                 := C_BFM_SCOPE;
    constant msg_id_panel : in t_msg_id_panel         := shared_msg_id_panel;
    constant config       : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  );

  -- Returns the number of words and their width, plus the total in symbols when a word holds more than one,
  -- e.g. "5 words[32b] = 20 symbols". num_units defaults to num_words * (word_width / unit_width).
  function words_to_string(
    constant num_words  : natural;
    constant word_width : natural;
    constant unit_width : natural;
    constant num_units  : integer := -1
  ) return string;

end package avalon_st_bfm_pkg;

--================================================================================================================================
--================================================================================================================================
package body avalon_st_bfm_pkg is

  -- Returns the number of words and their width, plus the total in symbols when a word holds more than one symbol,
  -- e.g. "5 words[32b] = 20 symbols". num_units defaults to num_words * (word_width / unit_width).
  function words_to_string(
    constant num_words  : natural;
    constant word_width : natural;
    constant unit_width : natural;
    constant num_units  : integer := -1
  ) return string is
    variable v_num_units : natural;
  begin
    if unit_width = 0 or word_width <= unit_width then
      return to_string(num_words) & " words[" & to_string(word_width) & "b]";
    end if;
    v_num_units := num_units when num_units >= 0 else num_words * (word_width / unit_width);
    return to_string(num_words) & " words[" & to_string(word_width) & "b] = " & to_string(v_num_units) & " symbols";
  end function;

  function init_avalon_st_if_signals(
    is_master        : boolean;         -- When true, this BFM drives data signals
    channel_width    : natural;
    data_width       : natural;
    data_error_width : natural;
    empty_width      : natural;
    config           : t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) return t_avalon_st_if is
    variable v_init_if : t_avalon_st_if(channel(channel_width - 1 downto 0),
                                        data(data_width - 1 downto 0),
                                        data_error(data_error_width - 1 downto 0),
                                        empty(empty_width - 1 downto 0));
  begin
    if is_master then
      -- from slave to master
      v_init_if.ready           := 'Z';
      -- from master to slave
      v_init_if.channel         := (v_init_if.channel'range => '0');
      v_init_if.data            := (v_init_if.data'range => '0');
      v_init_if.data_error      := (v_init_if.data_error'range => '0');
      v_init_if.valid           := '0';
      v_init_if.empty           := (v_init_if.empty'range => '0');
      v_init_if.end_of_packet   := '0';
      v_init_if.start_of_packet := '0';
    else
      -- from slave to master
      v_init_if.ready           := config.ready_default_value;
      -- from master to slave
      v_init_if.channel         := (v_init_if.channel'range => 'Z');
      v_init_if.data            := (v_init_if.data'range => 'Z');
      v_init_if.data_error      := (v_init_if.data_error'range => 'Z');
      v_init_if.valid           := 'Z';
      v_init_if.empty           := (v_init_if.empty'range => 'Z');
      v_init_if.end_of_packet   := 'Z';
      v_init_if.start_of_packet := 'Z';
    end if;
    return v_init_if;
  end function;

  ---------------------------------------------------------------------------------------------
  -- Avalon-ST Transmit
  -- BFM -> DUT
  ---------------------------------------------------------------------------------------------
  procedure avalon_st_transmit(
    constant channel_value : in std_logic_vector;
    constant data_array    : in t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    signal   ready_delayed : in std_logic;
    constant ready_latency : in natural;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) is
    constant C_DATA_WORD_SIZE        : natural                                                                := data_array(data_array'low)'length;
    constant C_SYM_WIDTH             : natural                                                                := config.symbol_width;
    constant C_SYMBOLS_PER_BEAT      : natural                                                                := avalon_st_if.data'length / config.symbol_width; -- Number of symbols transferred per cycle
    constant C_PROC_NAME             : string                                                                 := "avalon_st_transmit";
    constant C_PROC_CALL             : string                                                                 := C_PROC_NAME & "(" & words_to_string(data_array'length, C_DATA_WORD_SIZE, config.symbol_width) & ", ch:" & to_string(channel_value, DEC, KEEP_LEADING_0) & ")";
    -- Normalize to the DUT channel/data widths
    variable v_normalized_chan       : std_logic_vector(avalon_st_if.channel'length - 1 downto 0)             := normalize_and_check(channel_value, avalon_st_if.channel, ALLOW_NARROWER, "channel", "avalon_st_if.channel", msg);
    variable v_normalized_data       : t_slv_array(0 to data_array'length - 1)(C_DATA_WORD_SIZE - 1 downto 0) := data_array;
    -- Helper variables
    variable v_symbol_array          : t_slv_array_ptr;
    variable v_sym_in_beat           : natural                                                                := 0;
    variable v_data_offset           : natural                                                                := 0;
    variable v_time_of_rising_edge   : time                                                                   := C_UNDEFINED_TIME; -- time stamp for clk period checking
    variable v_time_of_falling_edge  : time                                                                   := C_UNDEFINED_TIME; -- time stamp for clk period checking
    variable v_valid_low_duration    : natural                                                                := 0;
    variable v_valid_low_cycle_count : natural                                                                := 0;
    variable v_wait_for_transfer     : boolean                                                                := false;
    variable v_ready                 : std_logic                                                              := '0';
    variable v_wait_count            : natural                                                                := 0;
    variable v_timeout               : boolean                                                                := false;
    variable v_seeds                 : t_positive_vector(0 to 1);
    variable v_rand                  : real;
    variable v_clock_period_checked  : boolean;
  begin

    check_value(C_SYM_WIDTH <= C_MAX_BITS_PER_SYMBOL, TB_FAILURE, "Sanity check: Check that symbol_width doesn't exceed C_MAX_BITS_PER_SYMBOL.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    check_value(C_SYMBOLS_PER_BEAT <= C_MAX_SYMBOLS_PER_BEAT, TB_FAILURE, "Sanity check: Check that C_SYMBOLS_PER_BEAT doesn't exceed C_MAX_SYMBOLS_PER_BEAT.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    check_value(to_integer(unsigned(v_normalized_chan)) <= config.max_channel, TB_FAILURE, "Sanity check: Check that channel number is supported.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    check_value(avalon_st_if.data'length mod C_SYM_WIDTH = 0, TB_FAILURE, "Sanity check: Check that data width is a multiple of symbol_width.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    check_value(avalon_st_if.empty'length = maximum(log2(C_SYMBOLS_PER_BEAT), 1), TB_FAILURE, "Sanity check: Check that empty width equals log2(symbols_per_beat).", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    check_value((C_DATA_WORD_SIZE = C_SYM_WIDTH) or (C_DATA_WORD_SIZE = avalon_st_if.data'length), TB_FAILURE, "Sanity check: Check that data_array elements have either the size of the data bus or the configured symbol.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    check_value(data_array'ascending, TB_FAILURE, "Sanity check: Check that data_array is ascending (defined with 'to'), for symbol order clarity.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    if config.bfm_sync = SYNC_WITH_SETUP_AND_HOLD then
      check_value(config.clock_period /= C_UNDEFINED_TIME, TB_FAILURE, "Sanity check: Check that clock_period is set.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
      check_value(config.setup_time < config.clock_period / 2, TB_FAILURE, "Sanity check: Check that setup_time do not exceed clock_period/2.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
      check_value(config.hold_time < config.clock_period / 2, TB_FAILURE, "Sanity check: Check that hold_time do not exceed clock_period/2.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);
    end if;

    -- Use a symbol array to make it easier to iterate through the data
    if C_DATA_WORD_SIZE = C_SYM_WIDTH then
      v_symbol_array     := new t_slv_array(0 to v_normalized_data'length-1)(C_SYM_WIDTH-1 downto 0);
      v_symbol_array.all := v_normalized_data;
    else
      v_symbol_array := new t_slv_array(0 to v_normalized_data'length*C_SYMBOLS_PER_BEAT-1)(C_SYM_WIDTH-1 downto 0);
      for i in 0 to v_normalized_data'length - 1 loop
        for j in 0 to C_SYMBOLS_PER_BEAT - 1 loop
          if config.first_symbol_in_msb then
            v_data_offset := (C_SYMBOLS_PER_BEAT - 1 - j) * C_SYM_WIDTH;
          else
            v_data_offset := j * C_SYM_WIDTH;
          end if;
          v_symbol_array(i * C_SYMBOLS_PER_BEAT + j) := v_normalized_data(i)(v_data_offset + C_SYM_WIDTH - 1 downto v_data_offset);
        end loop;
      end loop;
    end if;

    avalon_st_if <= init_avalon_st_if_signals(is_master        => true, -- this BFM drives data signals
                                              channel_width    => avalon_st_if.channel'length,
                                              data_width       => avalon_st_if.data'length,
                                              data_error_width => avalon_st_if.data_error'length,
                                              empty_width      => avalon_st_if.empty'length,
                                              config           => config);

    -- Wait according to config.bfm_sync setup
    wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);

    log(ID_PACKET_INITIATE, C_PROC_CALL & "=> Transmit packet." & add_msg_delimiter(msg), scope, msg_id_panel);

    ------------------------------------------------------------
    -- Send all the symbols in the symbol array
    ------------------------------------------------------------
    for symbol in 0 to v_symbol_array'high loop
      if config.first_symbol_in_msb then
        v_data_offset := (C_SYMBOLS_PER_BEAT - 1 - v_sym_in_beat) * C_SYM_WIDTH;
      else
        v_data_offset := v_sym_in_beat * C_SYM_WIDTH;
      end if;
      avalon_st_if.channel                                                    <= v_normalized_chan;
      avalon_st_if.data(v_data_offset + C_SYM_WIDTH - 1 downto v_data_offset) <= v_symbol_array(symbol);
      log(ID_PACKET_DATA, C_PROC_CALL & "=> Tx " & to_string(v_symbol_array(symbol), HEX, KEEP_LEADING_0, INCL_RADIX) & " (symbol# " & to_string(symbol) & ")." & add_msg_delimiter(msg), scope, msg_id_panel);

      -------------------------------------------------------------------
      -- Set valid low (once per transmission or multiple random times)
      -------------------------------------------------------------------
      if v_sym_in_beat = 0 and (config.valid_low_duration > 0 or config.valid_low_duration = C_RANDOM) then
        v_valid_low_cycle_count := 0;
        if config.valid_low_duration > 0 then
          v_valid_low_duration := config.valid_low_duration;
        elsif config.valid_low_duration = C_RANDOM then
          -- Search the randomization seeds register with the scope and instance_name attribute as keys. The updated seeds are stored in v_seeds.
          shared_rand_seeds_register.update_and_get_seeds(scope, v_seeds'instance_name, v_seeds);
          random(1, config.valid_low_max_random_duration, v_seeds(0), v_seeds(1), v_valid_low_duration);
        end if;

        -- Deassert valid once per transmission on a specific word
        if config.valid_low_at_word_idx = symbol / C_SYMBOLS_PER_BEAT then
          while v_valid_low_cycle_count < v_valid_low_duration loop
            v_valid_low_cycle_count := v_valid_low_cycle_count + 1;
            wait until rising_edge(clk);
            wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);
          end loop;

        -- Deassert valid multiple random times per transmission
        elsif config.valid_low_at_word_idx = C_MULTIPLE_RANDOM then
          -- Search the randomization seeds register with the scope and instance_name attribute as keys. The updated seeds are stored in v_seeds.
          shared_rand_seeds_register.update_and_get_seeds(scope, v_seeds'instance_name, v_seeds);
          random(0.0, 1.0, v_seeds(0), v_seeds(1), v_rand);
          if v_rand <= config.valid_low_multiple_random_prob then
            while v_valid_low_cycle_count < v_valid_low_duration loop
              v_valid_low_cycle_count := v_valid_low_cycle_count + 1;
              wait until rising_edge(clk);
              wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);
            end loop;
          end if;
        end if;
      end if;

      -- Set the packet transfer signals
      if config.use_packet_transfer then
        avalon_st_if.start_of_packet <= '1' when symbol / C_SYMBOLS_PER_BEAT = 0 else '0';
        avalon_st_if.end_of_packet   <= '1' when symbol = v_symbol_array'high else '0';
        if C_SYMBOLS_PER_BEAT > 1 then
          avalon_st_if.empty <= std_logic_vector(to_unsigned(C_SYMBOLS_PER_BEAT - 1 - v_sym_in_beat, avalon_st_if.empty'length));
        end if;
      end if;

      -- Default: Go to next 'symbol' iteration in zero time (when data is not completely filled with symbols).
      v_wait_for_transfer := false;

      -- Counter for the symbol index within the current cycle
      if v_sym_in_beat = C_SYMBOLS_PER_BEAT - 1 then
        v_sym_in_beat       := 0;
        v_wait_for_transfer := true;
      else
        v_sym_in_beat := v_sym_in_beat + 1;
      end if;

      -- Always transfer the data on the last cycle
      if symbol = v_symbol_array'high then
        v_wait_for_transfer := true;
      end if;

      if v_wait_for_transfer then
        -- Ready is sampled at the rising edge, before the hold time, since the DUT may deassert it right after the edge.
        -- With ready_latency the delayed ready only changes before the rising edge.
        v_ready := ready_delayed;
        -- When ready_latency is disabled, assert valid signal right away
        if ready_latency = 0 then
          avalon_st_if.valid <= '1';
          wait until rising_edge(clk);
          v_ready := ready_delayed;
          if not v_clock_period_checked then -- Only check once
            check_clock_period_margin(clk, config.bfm_sync, v_time_of_falling_edge, v_time_of_rising_edge, config.clock_period, config.clock_period_margin, config.clock_margin_severity);
            v_clock_period_checked := true;
          end if;
          -- Wait according to config.bfm_sync setup
          wait_on_bfm_exit(clk, config.bfm_sync, config.hold_time, v_time_of_falling_edge, v_time_of_rising_edge);
        end if;

        -- Wait for ready to be asserted
        v_wait_count := 1;
        while v_ready = '0' loop
          wait until rising_edge(clk);
          v_ready := ready_delayed;
          -- Wait according to config.bfm_sync setup
          wait_on_bfm_exit(clk, config.bfm_sync, config.hold_time, v_time_of_falling_edge, v_time_of_rising_edge);
          v_wait_count := v_wait_count + 1;

          -- If timeout then exit procedure
          if v_wait_count >= config.max_wait_cycles then
            v_timeout := true;
            exit;
          end if;
        end loop;
        if v_timeout then
          exit;
        end if;

        -- When ready_latency is configured, the source can only assert valid during ready cycles
        if ready_latency > 0 then
          avalon_st_if.valid <= '1';
          wait until rising_edge(clk);
          if not v_clock_period_checked then -- Only check once
            check_clock_period_margin(clk, config.bfm_sync, v_time_of_falling_edge, v_time_of_rising_edge, config.clock_period, config.clock_period_margin, config.clock_margin_severity);
            v_clock_period_checked := true;
          end if;
          -- Wait according to config.bfm_sync setup
          wait_on_bfm_exit(clk, config.bfm_sync, config.hold_time, v_time_of_falling_edge, v_time_of_rising_edge);
        end if;

        -- Default values for the next clk cycle
        avalon_st_if <= init_avalon_st_if_signals(is_master        => true, -- this BFM drives data signals
                                                  channel_width    => avalon_st_if.channel'length,
                                                  data_width       => avalon_st_if.data'length,
                                                  data_error_width => avalon_st_if.data_error'length,
                                                  empty_width      => avalon_st_if.empty'length,
                                                  config           => config);
      end if;
    end loop;

    -- Done. Check if there was a timeout or it was successful
    if v_timeout then
      alert(config.max_wait_cycles_severity, C_PROC_CALL & "=> Failed. Timeout waiting for ready during " & to_string(config.max_wait_cycles) & " clock cycles." & add_msg_delimiter(msg), scope);
    else
      log(ID_PACKET_COMPLETE, C_PROC_CALL & "=> Tx DONE." & add_msg_delimiter(msg), scope, msg_id_panel);
    end if;
    deallocate(v_symbol_array);
  end procedure;

  procedure avalon_st_transmit(
    constant channel_value : in std_logic_vector;
    constant data_array    : in t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) is
  begin
    avalon_st_transmit(channel_value, data_array, msg, clk, avalon_st_if, avalon_st_if.ready, 0, scope, msg_id_panel, config);
  end procedure;

  procedure avalon_st_transmit(
    constant data_array   : in t_slv_array;
    constant msg          : in string                 := "";
    signal   clk          : in std_logic;
    signal   avalon_st_if : inout t_avalon_st_if;
    constant scope        : in string                 := C_BFM_SCOPE;
    constant msg_id_panel : in t_msg_id_panel         := shared_msg_id_panel;
    constant config       : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) is
    variable v_channel : std_logic_vector(avalon_st_if.channel'range) := (others => '0');
  begin
    avalon_st_transmit(v_channel, data_array, msg, clk, avalon_st_if, scope, msg_id_panel, config);
  end procedure;

  ---------------------------------------------------------------------------------------------
  -- Avalon-ST Receive
  -- DUT -> BFM
  ---------------------------------------------------------------------------------------------
  procedure avalon_st_receive(
    variable channel_value : out std_logic_vector;
    variable data_array    : out t_slv_array;
    variable num_words     : out natural;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    signal   ready_delayed : in std_logic;
    constant ready_latency : in natural;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  ) is
    constant C_DATA_WORD_SIZE        : natural                                             := data_array(data_array'low)'length;
    constant C_SYM_WIDTH             : natural                                             := config.symbol_width;
    constant C_SYMBOLS_PER_BEAT      : natural                                             := avalon_st_if.data'length / config.symbol_width; -- Number of symbols transferred per cycle
    constant C_LOCAL_PROC_NAME       : string                                              := "avalon_st_receive"; -- Internal proc_name; Used if called from sequencer or VVC
    constant C_LOCAL_PROC_CALL       : string                                              := C_LOCAL_PROC_NAME & "(" & words_to_string(data_array'length, C_DATA_WORD_SIZE, config.symbol_width) & ")";
    -- Normalize to the DUT channel/data widths
    variable v_normalized_chan       : std_logic_vector(channel_value'length - 1 downto 0) := (others => '0');
    variable v_normalized_data       : t_slv_array(0 to data_array'length - 1)(C_DATA_WORD_SIZE - 1 downto 0);
    -- Helper variables
    variable v_proc_call             : line; -- Current proc_call, external or local
    variable v_symbol_array          : t_slv_array_ptr;
    variable v_sym_in_beat           : natural                                             := 0;
    variable v_sym_cnt               : natural                                             := 0;
    variable v_invalid_count         : natural                                             := 0; -- # cycles without valid being asserted
    variable v_done                  : boolean                                             := false;
    variable v_timeout               : boolean                                             := false;
    variable v_empty_symbols         : natural                                             := 0;
    variable v_data_offset           : natural                                             := 0;
    variable v_ready_low_duration    : natural                                             := 0;
    variable v_ready_low_cycle_count : natural                                             := 0;
    variable v_ready_deasserted      : boolean                                             := false;
    variable v_time_of_rising_edge   : time                                                := C_UNDEFINED_TIME; -- time stamp for clk period checking
    variable v_time_of_falling_edge  : time                                                := C_UNDEFINED_TIME; -- time stamp for clk period checking
    variable v_sample_data_now       : boolean                                             := false;
    variable v_seeds                 : t_positive_vector(0 to 1);
    variable v_rand                  : real;
    variable v_empty                 : std_logic_vector(avalon_st_if.empty'range); -- Used for Xsim workaround
  begin

    if ext_proc_call = "" then
      -- Called directly from sequencer/VVC, log 'avalon_st_receive()...'
      write(v_proc_call, C_LOCAL_PROC_CALL);
    else
      -- Called from another BFM procedure, log 'ext_proc_call while executing avalon_st_receive()...'
      write(v_proc_call, ext_proc_call & " while executing " & C_LOCAL_PROC_NAME);
    end if;

    check_value(C_SYM_WIDTH <= C_MAX_BITS_PER_SYMBOL, TB_FAILURE, "Sanity check: Check that symbol_width doesn't exceed C_MAX_BITS_PER_SYMBOL.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    check_value(C_SYMBOLS_PER_BEAT <= C_MAX_SYMBOLS_PER_BEAT, TB_FAILURE, "Sanity check: Check that C_SYMBOLS_PER_BEAT doesn't exceed C_MAX_SYMBOLS_PER_BEAT.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    check_value(avalon_st_if.data'length mod C_SYM_WIDTH = 0, TB_FAILURE, "Sanity check: Check that data width is a multiple of symbol_width.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    check_value(avalon_st_if.empty'length = maximum(log2(C_SYMBOLS_PER_BEAT), 1), TB_FAILURE, "Sanity check: Check that empty width equals log2(symbols_per_beat).", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    check_value((C_DATA_WORD_SIZE = C_SYM_WIDTH) or (C_DATA_WORD_SIZE = avalon_st_if.data'length), TB_FAILURE, "Sanity check: Check that data_array elements have either the size of the data bus or the configured symbol.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    check_value(data_array'ascending, TB_FAILURE, "Sanity check: Check that data_array is ascending (defined with 'to'), for symbol order clarity.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    if config.bfm_sync = SYNC_WITH_SETUP_AND_HOLD then
      check_value(config.clock_period /= C_UNDEFINED_TIME, TB_FAILURE, "Sanity check: Check that clock_period is set.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
      check_value(config.setup_time < config.clock_period / 2, TB_FAILURE, "Sanity check: Check that setup_time do not exceed clock_period/2.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
      check_value(config.hold_time < config.clock_period / 2, TB_FAILURE, "Sanity check: Check that hold_time do not exceed clock_period/2.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    end if;

    -- Use a symbol array to make it easier to iterate through the data
    if C_DATA_WORD_SIZE = C_SYM_WIDTH then
      v_symbol_array := new t_slv_array(0 to v_normalized_data'length-1)(C_SYM_WIDTH-1 downto 0);
    else
      v_symbol_array := new t_slv_array(0 to v_normalized_data'length*C_SYMBOLS_PER_BEAT-1)(C_SYM_WIDTH-1 downto 0);
    end if;

    avalon_st_if <= init_avalon_st_if_signals(is_master        => false,
                                              channel_width    => avalon_st_if.channel'length,
                                              data_width       => avalon_st_if.data'length,
                                              data_error_width => avalon_st_if.data_error'length,
                                              empty_width      => avalon_st_if.empty'length,
                                              config           => config);

    -- Wait according to config.bfm_sync setup
    wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);

    log(ID_PACKET_INITIATE, v_proc_call.all & "=> Receive packet." & add_msg_delimiter(msg), scope, msg_id_panel);

    while not (v_done) loop
      --------------------------------------------------------------------------------------
      -- Set ready low before given beat (once per transmission or multiple random times)
      --------------------------------------------------------------------------------------
      if v_sym_in_beat = 0 and (config.ready_low_duration > 0 or config.ready_low_duration = C_RANDOM) then
        -- Decrement ready low cycle counter
        v_ready_low_cycle_count := v_ready_low_cycle_count - 1 when v_ready_low_cycle_count > 0;
        if not v_ready_deasserted then
          -- Check if pulse duration is defined or random
          if config.ready_low_duration > 0 then
            v_ready_low_duration := config.ready_low_duration;
          elsif config.ready_low_duration = C_RANDOM then
            -- Search the randomization seeds register with the scope and instance_name attribute as keys. The updated seeds are stored in v_seeds.
            shared_rand_seeds_register.update_and_get_seeds(scope, v_seeds'instance_name, v_seeds);
            random(1, config.ready_low_max_random_duration, v_seeds(0), v_seeds(1), v_ready_low_duration);
          end if;

          -- Deassert ready once per transmission on a specific beat
          if config.ready_low_at_word_idx = v_sym_cnt / C_SYMBOLS_PER_BEAT then
            avalon_st_if.ready      <= '0';
            v_ready_deasserted      := true;
            v_ready_low_cycle_count := v_ready_low_duration;
            -- Wait until valid goes high before counting the deassertion cycles
            while avalon_st_if.valid = '0' and v_invalid_count < config.max_wait_cycles loop
              v_invalid_count := v_invalid_count + 1;
              wait until rising_edge(clk);
              -- If valid was asserted right before the rising_edge then we have already waited
              -- one cycle with ready deasserted
              if avalon_st_if.valid = '1' then
                v_ready_low_duration := v_ready_low_duration - 1;
              end if;
              wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);
            end loop;
            -- valid timed out
            if v_invalid_count >= config.max_wait_cycles then
              v_timeout            := true;
              v_done               := true;
              v_ready_low_duration := 0;
            end if;

          -- Deassert ready multiple random times per transmission
          elsif config.ready_low_at_word_idx = C_MULTIPLE_RANDOM then
            -- Search the randomization seeds register with the scope and instance_name attribute as keys. The updated seeds are stored in v_seeds.
            shared_rand_seeds_register.update_and_get_seeds(scope, v_seeds'instance_name, v_seeds);
            random(0.0, 1.0, v_seeds(0), v_seeds(1), v_rand);
            if v_rand <= config.ready_low_multiple_random_prob then
              avalon_st_if.ready      <= '0';
              v_ready_deasserted      := true;
              v_ready_low_cycle_count := v_ready_low_duration;
            end if;
          end if;
        end if;
      end if;

      ------------------------------------------------------------
      -- Assert the ready signal (after valid is high) and wait
      -- for the rising_edge of the clock to sample the data
      ------------------------------------------------------------
      if v_sym_in_beat = 0 then
        if v_ready_low_cycle_count = 0 then
          v_ready_deasserted := false;
          -- To receive the first symbol wait until valid goes high before asserting ready (only for ready_latency = 0)
          if v_sym_cnt = 0 and avalon_st_if.valid = '0' and not (v_timeout) and ready_latency = 0 then
            while avalon_st_if.valid = '0' and v_invalid_count < config.max_wait_cycles loop
              v_invalid_count := v_invalid_count + 1;
              wait until rising_edge(clk);
              -- If valid was asserted right before the rising_edge then we should sample
              -- the data right away, otherwise we wait
              if avalon_st_if.valid = '1' and ready_delayed = '1' then
                v_sample_data_now := true;
              else
                v_sample_data_now := false;
                wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);
              end if;
            end loop;
            if not (v_sample_data_now) then
              -- Valid is now high, assert ready
              if v_invalid_count < config.max_wait_cycles then
                avalon_st_if.ready <= '1';
                wait until rising_edge(clk);
              -- Valid timed out
              else
                v_timeout := true;
                v_done    := true;
              end if;
            end if;
          -- Valid was already high (or ready_latency > 0), assert ready right away
          else
            avalon_st_if.ready <= '1';
            wait until rising_edge(clk);
          end if;
        else
          wait until rising_edge(clk);
        end if;
      end if;

      if not (v_timeout) and v_sym_cnt = 0 then -- Only check once
        check_clock_period_margin(clk, config.bfm_sync, v_time_of_falling_edge, v_time_of_rising_edge, config.clock_period, config.clock_period_margin, config.clock_margin_severity);
      end if;

      ------------------------------------------------------------
      -- Receive the data
      ------------------------------------------------------------
      if avalon_st_if.valid = '1' and ready_delayed = '1' then
        v_invalid_count := 0;

        -- Sample the symbols from the data bus according to the configured order
        if config.first_symbol_in_msb then
          v_data_offset := (C_SYMBOLS_PER_BEAT - 1 - v_sym_in_beat) * C_SYM_WIDTH;
        else
          v_data_offset := v_sym_in_beat * C_SYM_WIDTH;
        end if;
        v_normalized_chan         := avalon_st_if.channel;
        v_symbol_array(v_sym_cnt) := avalon_st_if.data(v_data_offset + C_SYM_WIDTH - 1 downto v_data_offset);
        log(ID_PACKET_DATA, v_proc_call.all & "=> Rx " & to_string(v_symbol_array(v_sym_cnt), HEX, KEEP_LEADING_0, INCL_RADIX) & " (symbol# " & to_string(v_sym_cnt) & ")." & add_msg_delimiter(msg), scope, msg_id_panel);

        -- Sample the packet transfer signals
        if config.use_packet_transfer then
          -- Check that start of packet is received only on the first data transfer
          if v_sym_cnt = 0 and avalon_st_if.start_of_packet = '0' then
            alert(error, v_proc_call.all & "=> Failed. Start of packet not set at first valid transfer." & add_msg_delimiter(msg), scope);
          elsif v_sym_cnt / C_SYMBOLS_PER_BEAT > 0 and v_sym_in_beat = 0 and avalon_st_if.start_of_packet = '1' then
            alert(error, v_proc_call.all & "=> Failed. Start of packet set at symbol# " & to_string(v_sym_cnt) & "." & add_msg_delimiter(msg), scope);
          end if;
          -- Check the number of empty symbols on the last data transfer
          if C_SYMBOLS_PER_BEAT > 1 then
            v_empty := avalon_st_if.empty; -- Workaround for Xsim 2026.02
            v_empty_symbols := to_integer(unsigned(v_empty));
          end if;

          -- Array length = MAX + 1 signifies packet transfer of unknown packet size. Thus, skip end-of-packet checks with array length.
          if data_array'length /= C_MAX_WORDS + 1 then
            -- Check that end of packet is received only on the last data transfer
            if v_sym_cnt = v_symbol_array'length - 1 and avalon_st_if.end_of_packet = '0' then
              alert(error, v_proc_call.all & "=> Failed. End of packet not set at last valid transfer." & add_msg_delimiter(msg), scope);
              v_done := true;
            elsif v_sym_cnt / C_SYMBOLS_PER_BEAT < v_symbol_array'length / C_SYMBOLS_PER_BEAT - 1 and v_sym_in_beat = 0 and avalon_st_if.end_of_packet = '1' then
              alert(error, v_proc_call.all & "=> Failed. End of packet set at symbol# " & to_string(v_sym_cnt) & "." & add_msg_delimiter(msg), scope);
              v_done := true;
            end if;
          elsif avalon_st_if.end_of_packet = '1' then
            num_words := v_sym_cnt + 1;
            v_done    := true;
          elsif v_sym_cnt = C_MAX_WORDS * C_SYMBOLS_PER_BEAT - 1 then
            alert(error, v_proc_call.all & "=> Failed. End of packet not received within max number of words allowed per packet (" &
                  to_string(C_MAX_WORDS) & ")." & add_msg_delimiter(msg), scope);
            num_words := C_MAX_WORDS;
            v_done    := true;
          end if;
        end if;

        -- Finish receiving data when the symbol array ends
        if v_sym_cnt = v_symbol_array'length - 1 then
          v_done := true;
          -- Check that empty signal is set on the last data transfer
          if v_sym_in_beat /= C_SYMBOLS_PER_BEAT - 1 - v_empty_symbols then
            alert(error, v_proc_call.all & "=> Failed. Empty signal not set correctly for the last transfer." & add_msg_delimiter(msg), scope);
          end if;
        end if;

        -- Counter for the symbol index within the current cycle
        if v_sym_in_beat = C_SYMBOLS_PER_BEAT - 1 then
          v_sym_in_beat := 0;
          -- Don't wait on the last cycle
          if not (v_done) then
            wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);
          end if;
        else
          v_sym_in_beat := v_sym_in_beat + 1;
        end if;
        -- Counter for the symbols received
        v_sym_cnt := v_sym_cnt + 1;

      ------------------------------------------------------------
      -- Data couldn't be sampled, wait until next cycle
      ------------------------------------------------------------
      else
        -- Check that the source de-asserts valid on non-ready cycles when ready_latency is not 0
        if avalon_st_if.valid = '1' and ready_latency > 0 then
          alert(error, v_proc_call.all & "=> Failed. Valid signal not de-asserted on non-ready cycle (ready_latency > 0)." & add_msg_delimiter(msg), scope);
        end if;
        -- Check for timeout
        if v_invalid_count >= config.max_wait_cycles then
          v_timeout := true;
          v_done    := true;
        -- The cycles where ready is deasserted on purpose (ready_low_duration) don't count
        elsif v_ready_low_cycle_count = 0 then
          v_invalid_count := v_invalid_count + 1;
        end if;
        wait_on_bfm_sync_start(clk, config.bfm_sync, config.setup_time, config.clock_period, v_time_of_falling_edge, v_time_of_rising_edge);
      end if;
    end loop;

    -- Wait according to bfm_sync config
    if not (v_timeout) then
      wait_on_bfm_exit(clk, config.bfm_sync, config.hold_time, v_time_of_falling_edge, v_time_of_rising_edge);
    end if;

    -- Send the data with the matching interface width
    if C_DATA_WORD_SIZE = C_SYM_WIDTH then
      --v_normalized_data := v_symbol_array.all; -- NOTE: fails in Xsim 2026.2. Workaround below
      for i in v_normalized_data'range loop
        v_normalized_data(i) := v_symbol_array(i);
      end loop;
    else
      for i in 0 to v_normalized_data'length - 1 loop
        for j in 0 to C_SYMBOLS_PER_BEAT - 1 loop
          if config.first_symbol_in_msb then
            v_data_offset := (C_SYMBOLS_PER_BEAT - 1 - j) * C_SYM_WIDTH;
          else
            v_data_offset := j * C_SYM_WIDTH;
          end if;
          v_normalized_data(i)(v_data_offset + C_SYM_WIDTH - 1 downto v_data_offset) := v_symbol_array(i * C_SYMBOLS_PER_BEAT + j);
        end loop;
      end loop;
    end if;
    data_array    := v_normalized_data;
    check_value(to_integer(unsigned(v_normalized_chan)) <= config.max_channel, TB_FAILURE,
                "Sanity check: Check that channel number is supported.", scope, ID_NEVER, msg_id_panel, v_proc_call.all);
    channel_value := v_normalized_chan;

    avalon_st_if <= init_avalon_st_if_signals(is_master        => false,
                                              channel_width    => avalon_st_if.channel'length,
                                              data_width       => avalon_st_if.data'length,
                                              data_error_width => avalon_st_if.data_error'length,
                                              empty_width      => avalon_st_if.empty'length,
                                              config           => config);

    -- Done. Check if there was a timeout or it was successful
    if v_timeout then
      alert(config.max_wait_cycles_severity, v_proc_call.all & "=> Failed. Timeout waiting for valid data during " & to_string(config.max_wait_cycles) & " clock cycles." & add_msg_delimiter(msg), scope);
    else
      if ext_proc_call = "" then
        log(ID_PACKET_COMPLETE, v_proc_call.all & "=> Rx DONE." & add_msg_delimiter(msg), scope, msg_id_panel);
      else
      -- Log will be handled by calling procedure (e.g. avalon_st_expect)
      end if;
    end if;

    DEALLOCATE(v_proc_call);
    deallocate(v_symbol_array);
  end procedure;

  procedure avalon_st_receive(
    variable channel_value : out std_logic_vector;
    variable data_array    : out t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  ) is
    variable v_num_words  : natural; -- Does nothing in this overload, needed for parameter list
  begin
    avalon_st_receive(channel_value, data_array, v_num_words, msg, clk, avalon_st_if, avalon_st_if.ready, 0, scope, msg_id_panel, config, ext_proc_call);
  end procedure;

  procedure avalon_st_receive(
    variable data_array    : out t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  ) is
    variable v_channel    : std_logic_vector(avalon_st_if.channel'range);
    variable v_num_words  : natural; -- Does nothing in this overload, needed for parameter list
  begin
    avalon_st_receive(v_channel, data_array, v_num_words, msg, clk, avalon_st_if, avalon_st_if.ready, 0, scope, msg_id_panel, config, ext_proc_call);
  end procedure;

  procedure avalon_st_receive(
    variable data_array    : out t_slv_array;
    variable num_words     : out natural;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT;
    constant ext_proc_call : in string                 := "" -- External proc_call. Overwrite if called from another BFM procedure
  ) is
    variable v_channel                  : std_logic_vector(avalon_st_if.channel'range);
    variable v_data_array_with_max_size : t_slv_array(0 to C_MAX_WORDS)(avalon_st_if.data'range);
  begin
    -- Check if BFM is configured for packet transfer, this overload will not work for stream transfers (requires end-of-packet)
    if config.use_packet_transfer = false then
      alert(TB_ERROR, "avalon_st_receive()=> Failed. The overload with the num_words output parameter is only allowed for packet transfer." & add_msg_delimiter(msg), scope);
    -- This overload requires length of data array = MAX + 1 to signify unknown package size
    elsif data_array'length > C_MAX_WORDS + 1 then
      alert(TB_ERROR, "avalon_st_receive()=> Failed. Length of data_array must be less than C_AVALON_ST_BFM_MAX_DATA_WORDS + 1 (=" & to_string(C_AVALON_ST_BFM_MAX_DATA_WORDS + 1) & ") for this overload with unknown packet size." & add_msg_delimiter(msg), scope);
    else
      -- Call overloaded procedure
      avalon_st_receive(v_channel, v_data_array_with_max_size, num_words, msg, clk, avalon_st_if, avalon_st_if.ready, 0, scope, msg_id_panel, config, ext_proc_call);

      -- Format the received data into the caller-provided array.
      for i in data_array'range loop
        data_array(i) := v_data_array_with_max_size(i)(data_array(i)'range);
      end loop;
    end if;
  end procedure;

  ---------------------------------------------------------------------------------------------
  -- Avalon-ST Expect
  ---------------------------------------------------------------------------------------------
  procedure avalon_st_expect(
    constant channel_exp   : in std_logic_vector;
    constant data_exp      : in t_slv_array;
    constant msg           : in string                 := "";
    signal   clk           : in std_logic;
    signal   avalon_st_if  : inout t_avalon_st_if;
    signal   ready_delayed : in std_logic;
    constant ready_latency : in natural;
    constant alert_level   : in t_alert_level          := error;
    constant scope         : in string                 := C_BFM_SCOPE;
    constant msg_id_panel  : in t_msg_id_panel         := shared_msg_id_panel;
    constant config        : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) is
    constant C_DATA_WORD_SIZE     : natural                                                              := data_exp(data_exp'low)'length;
    constant C_PROC_NAME          : string                                                               := "avalon_st_expect";
    constant C_PROC_CALL          : string                                                               := C_PROC_NAME & "(" & words_to_string(data_exp'length, C_DATA_WORD_SIZE, config.symbol_width) & ", ch:" & to_string(channel_exp, DEC, KEEP_LEADING_0) & ")";
    -- Helper variables
    variable v_normalized_chan    : std_logic_vector(avalon_st_if.channel'length - 1 downto 0)           := normalize_and_check(channel_exp, avalon_st_if.channel, ALLOW_NARROWER, "channel", "avalon_st_if.channel", msg);
    variable v_normalized_data    : t_slv_array(0 to data_exp'length - 1)(C_DATA_WORD_SIZE - 1 downto 0) := data_exp;
    variable v_rx_channel         : std_logic_vector(v_normalized_chan'length - 1 downto 0);
    variable v_rx_data_array      : t_slv_array(0 to data_exp'length - 1)(C_DATA_WORD_SIZE - 1 downto 0);
    variable v_channel_error      : boolean                                                              := false;
    variable v_data_error_cnt     : natural                                                              := 0;
    variable v_first_wrong_word   : natural;
    variable v_alert_radix        : t_radix;
    variable v_num_words          : natural;  -- Needed for parameter list, value unused.
  begin

    check_value(data_exp'ascending, TB_FAILURE, "Sanity check: Check that data_exp is ascending (defined with 'to'), for byte order clarity.", scope, ID_NEVER, msg_id_panel, C_PROC_CALL);

    -- Receive data
    avalon_st_receive(v_rx_channel, v_rx_data_array, v_num_words, msg, clk, avalon_st_if, ready_delayed, ready_latency, scope, msg_id_panel, config, C_PROC_CALL);

    -- Check the received channel
    if v_rx_channel /= v_normalized_chan then
      v_channel_error := true;
    end if;

    -- Check if each received bit matches the expected.
    -- Report the first wrong word (iterate from the last to the first)
    for word in v_rx_data_array'high downto 0 loop
      for i in v_rx_data_array(word)'range loop
        -- Allow don't care in expected value and use match strictness from config for comparison
        if v_normalized_data(word)(i) = '-' or check_value(v_rx_data_array(word)(i), v_normalized_data(word)(i), config.match_strictness, NO_ALERT, msg, scope, ID_NEVER) then
        -- Check is OK
        else
          -- Received word doesn't match
          v_data_error_cnt     := v_data_error_cnt + 1;
          v_first_wrong_word   := word;
        end if;
      end loop;
    end loop;

    -- Done. Report result
    if v_data_error_cnt /= 0 then
      -- Use binary representation when mismatch is due to weak signals
      v_alert_radix := BIN when config.match_strictness = MATCH_EXACT and check_value(v_rx_data_array(v_first_wrong_word), v_normalized_data(v_first_wrong_word), MATCH_STD,
        NO_ALERT, msg, scope, HEX_BIN_IF_INVALID, KEEP_LEADING_0, ID_NEVER) else HEX;
      if C_ERROR_REPORT_EXTENT = EXTENDED then
        alert(alert_level, C_PROC_CALL & "=> Failed in " & to_string(v_data_error_cnt) & " data bits. First mismatch in word# " & to_string(v_first_wrong_word) & ". Was " &
          to_string(v_rx_data_array(v_first_wrong_word), v_alert_radix, KEEP_LEADING_0, INCL_RADIX) & ". Expected " & to_string(v_normalized_data(v_first_wrong_word), v_alert_radix, KEEP_LEADING_0, INCL_RADIX) &
          "." & LF & "Was:" & LF & to_string(v_rx_data_array, v_alert_radix, KEEP_LEADING_0) & LF & "Expected:" & LF & to_string(v_normalized_data, v_alert_radix, KEEP_LEADING_0) & "." &
          add_msg_delimiter(msg), scope);
      elsif C_ERROR_REPORT_EXTENT = BRIEF then
        alert(alert_level, C_PROC_CALL & "=> Failed in " & to_string(v_data_error_cnt) & " data bits. First mismatch in word# " & to_string(v_first_wrong_word) & ". Was " &
          to_string(v_rx_data_array(v_first_wrong_word), v_alert_radix, KEEP_LEADING_0, INCL_RADIX) & ". Expected " & to_string(v_normalized_data(v_first_wrong_word), v_alert_radix, KEEP_LEADING_0, INCL_RADIX) &
          "." & add_msg_delimiter(msg), scope);
      end if;
    elsif v_channel_error then
      alert(alert_level, C_PROC_CALL & "=> Failed. Wrong channel. Was " & to_string(v_rx_channel, HEX, KEEP_LEADING_0, INCL_RADIX) & ". Expected " & to_string(v_normalized_chan, HEX, KEEP_LEADING_0, INCL_RADIX) &
      "." & add_msg_delimiter(msg), scope);
    else
      log(ID_PACKET_COMPLETE, C_PROC_CALL & "=> OK, received " & to_string(v_rx_data_array'length) & " words[" & to_string(C_DATA_WORD_SIZE) & "b]." & add_msg_delimiter(msg), scope, msg_id_panel);
    end if;
  end procedure;

  procedure avalon_st_expect(
    constant channel_exp  : in std_logic_vector;
    constant data_exp     : in t_slv_array;
    constant msg          : in string                 := "";
    signal   clk          : in std_logic;
    signal   avalon_st_if : inout t_avalon_st_if;
    constant alert_level  : in t_alert_level          := error;
    constant scope        : in string                 := C_BFM_SCOPE;
    constant msg_id_panel : in t_msg_id_panel         := shared_msg_id_panel;
    constant config       : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) is
  begin
    avalon_st_expect(channel_exp, data_exp, msg, clk, avalon_st_if, avalon_st_if.ready, 0, alert_level, scope, msg_id_panel, config);
  end procedure;

  procedure avalon_st_expect(
    constant data_exp     : in t_slv_array;
    constant msg          : in string                 := "";
    signal   clk          : in std_logic;
    signal   avalon_st_if : inout t_avalon_st_if;
    constant alert_level  : in t_alert_level          := error;
    constant scope        : in string                 := C_BFM_SCOPE;
    constant msg_id_panel : in t_msg_id_panel         := shared_msg_id_panel;
    constant config       : in t_avalon_st_bfm_config := C_AVALON_ST_BFM_CONFIG_DEFAULT
  ) is
    variable v_channel : std_logic_vector(avalon_st_if.channel'range) := (others => '0');
  begin
    avalon_st_expect(v_channel, data_exp, msg, clk, avalon_st_if, alert_level, scope, msg_id_panel, config);
  end procedure;

end package body avalon_st_bfm_pkg;
