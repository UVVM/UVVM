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

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library uvvm_util;
context uvvm_util.uvvm_util_context;

--=================================================================================================
--=================================================================================================
--=================================================================================================
package transaction_pkg is

  --===============================================================================================
  -- t_operation
  -- - VVC and BFM operations
  -- - READ/CHECK are requests; READ_RESPONSE/CHECK_RESPONSE are issued by the read response executor.
  --===============================================================================================
  type t_operation is (
    -- UVVM common
    NO_OPERATION,
    AWAIT_COMPLETION,
    AWAIT_ANY_COMPLETION,
    ENABLE_LOG_MSG,
    DISABLE_LOG_MSG,
    FLUSH_COMMAND_QUEUE,
    FETCH_RESULT,
    INSERT_DELAY,
    TERMINATE_CURRENT_COMMAND,
    -- VVC local
    WRITE, READ, READ_RESPONSE, CHECK, CHECK_RESPONSE, RESET, LOCK, UNLOCK
  );

  -- Constants for the maximum sizes to use in this VVC. Can be modified in adaptations_pkg.
  alias    C_VVC_CMD_DATA_MAX_LENGTH        is C_AVALON_MM_VVC_CMD_DATA_MAX_LENGTH;
  alias    C_VVC_CMD_ADDR_MAX_LENGTH        is C_AVALON_MM_VVC_CMD_ADDR_MAX_LENGTH;
  constant C_VVC_CMD_BYTE_ENABLE_MAX_LENGTH : natural := C_VVC_CMD_DATA_MAX_LENGTH / 8;
  alias    C_VVC_CMD_STRING_MAX_LENGTH      is C_AVALON_MM_VVC_CMD_STRING_MAX_LENGTH;
  alias    C_VVC_MAX_INSTANCE_NUM           is C_AVALON_MM_VVC_MAX_INSTANCE_NUM;

  --==========================================================================================
  --
  -- Transaction info types, constants and global signal
  --
  --==========================================================================================

  -- VVC Meta
  type t_vvc_meta is record
    msg     : string(1 to C_VVC_CMD_STRING_MAX_LENGTH);
    cmd_idx : integer;
  end record;

  constant C_VVC_META_DEFAULT : t_vvc_meta := (
    msg     => (others => ' '),
    cmd_idx => -1
  );

  -- Base transaction
  -- Represents the complete sequencer-level transaction context.
  type t_base_transaction is record
    operation          : t_operation;
    addr               : unsigned(C_VVC_CMD_ADDR_MAX_LENGTH - 1 downto 0);
    data               : std_logic_vector(C_VVC_CMD_DATA_MAX_LENGTH - 1 downto 0);
    write              : std_logic;
    read               : std_logic;
    byte_enable        : std_logic_vector(C_VVC_CMD_BYTE_ENABLE_MAX_LENGTH - 1 downto 0);
    response           : std_logic_vector(1 downto 0);
    vvc_meta           : t_vvc_meta;
    transaction_status : t_transaction_status;
  end record;

  constant C_BASE_TRANSACTION_SET_DEFAULT  : t_base_transaction := (
    operation          => NO_OPERATION,
    addr               => (others => '0'),
    data               => (others => '0'),
    write              => '0',
    read               => '0',
    byte_enable        => (others => '0'),
    response           => (others => '0'),
    vvc_meta           => C_VVC_META_DEFAULT,
    transaction_status => INACTIVE
  );

  -- Sub transaction
  -- Leaf-level transaction for request-side bus activity.
  type t_st_request is record
    operation          : t_operation;
    addr               : unsigned(C_VVC_CMD_ADDR_MAX_LENGTH - 1 downto 0);
    data               : std_logic_vector(C_VVC_CMD_DATA_MAX_LENGTH - 1 downto 0);
    write              : std_logic;
    read               : std_logic;
    byte_enable        : std_logic_vector(C_VVC_CMD_BYTE_ENABLE_MAX_LENGTH - 1 downto 0);
    response           : std_logic_vector(1 downto 0);
    vvc_meta           : t_vvc_meta;
    transaction_status : t_transaction_status;
  end record;

  constant C_ST_REQUEST_TRANSACTION_SET_DEFAULT  : t_st_request := (
    operation           => NO_OPERATION,
    addr                => (others => '0'),
    data                => (others => '0'),
    write               => '0',
    read                => '0',
    byte_enable         => (others => '0'),
    response           => "00",
    vvc_meta            => C_VVC_META_DEFAULT,
    transaction_status  => INACTIVE
  );

  -- Leaf-level transaction for read/check response bus activity (READ_RESPONSE / CHECK_RESPONSE).
  type t_st_response is record
    operation           : t_operation;
    data                : std_logic_vector(C_VVC_CMD_DATA_MAX_LENGTH - 1 downto 0);
    read                : std_logic;
    byte_enable         : std_logic_vector(C_VVC_CMD_BYTE_ENABLE_MAX_LENGTH - 1 downto 0);
    response            : std_logic_vector(1 downto 0);
    vvc_meta            : t_vvc_meta;
    transaction_status  : t_transaction_status;
  end record;

  constant C_ST_RESPONSE_TRANSACTION_SET_DEFAULT  : t_st_response := (
    operation           => NO_OPERATION,
    data                => (others => '0'),
    read                => '0',
    byte_enable         => (others => '0'),
    response            => "00",
    vvc_meta            => C_VVC_META_DEFAULT,
    transaction_status  => INACTIVE
  );

  -- Transaction group
  type t_transaction_group is record
    bt                  : t_base_transaction;
    st_request          : t_st_request;
    st_response         : t_st_response;
  end record;

  constant C_TRANSACTION_GROUP_DEFAULT  : t_transaction_group := (
    bt                  => C_BASE_TRANSACTION_SET_DEFAULT,
    st_request          => C_ST_REQUEST_TRANSACTION_SET_DEFAULT,
    st_response         => C_ST_RESPONSE_TRANSACTION_SET_DEFAULT
  );

  -- Global transaction info trigger signal
  -- Idle at 'Z' (not '0'): each element is driven by two executors (command and read-response),
  -- so a '1' pulse must resolve as wired-OR against an idle driver instead of conflicting to 'X'.
  type t_avalon_mm_transaction_trigger_array is array (natural range <>) of std_logic;
  signal global_avalon_mm_vvc_transaction_trigger       : t_avalon_mm_transaction_trigger_array(0 to C_VVC_MAX_INSTANCE_NUM - 1) := (others => 'Z');
  -- Type is defined as array to coincide with channel based VVCs
  type t_avalon_mm_transaction_group_array is array (natural range <>) of t_transaction_group;
  -- Shared transaction info variable
  shared variable shared_avalon_mm_vvc_transaction_info : t_avalon_mm_transaction_group_array(0 to C_VVC_MAX_INSTANCE_NUM - 1)   := (others => C_TRANSACTION_GROUP_DEFAULT);

end package transaction_pkg;
