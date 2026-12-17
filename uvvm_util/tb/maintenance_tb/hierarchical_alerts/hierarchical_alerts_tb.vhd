--================================================================================================================================
-- Copyright 2026 UVVM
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
-- Description : Tests the public alert API with C_ENABLE_HIERARCHICAL_ALERTS = true.
--               Run by script/maintenance_script/test_hierarchical_alerts.py, which compiles uvvm_util with that setting.
---------------------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use std.textio.all;

library uvvm_util;
context uvvm_util.uvvm_util_context;

--HDLRegression:TB
entity hierarchical_alerts_tb is
  generic(
    GC_TESTCASE : string := "UVVM"
  );
end entity;

architecture func of hierarchical_alerts_tb is
begin

  p_main : process
    constant C_SCOPE         : string           := C_TB_SCOPE_DEFAULT;
    constant C_TREE_SCOPE    : string           := "TB seq"; -- Top level scope of the local hierarchy tree
    constant C_NO_STOP_LIMIT : t_alert_counters := (others => 0);
    variable v_bool                 : boolean;
    variable v_local_hierarchy_tree : t_hierarchy_linked_list;
    variable v_dummy_hierarchy_node : t_hierarchy_node(name(1 to C_HIERARCHY_NODE_NAME_LENGTH));
    constant C_LONG_SCOPE : string := "scope_name_longer_than_C_HIERARCHY_NODE_NAME_LENGTH";
    variable v_node  : t_hierarchy_node(name(1 to C_HIERARCHY_NODE_NAME_LENGTH));
    variable v_found : boolean;

    -- The checks use TB_ERROR, while the tested alerts are ERROR.
    procedure check_status(
      constant exp_found_unexpected : natural;
      constant exp_mismatch         : natural;
      constant msg                  : string
    ) is
    begin
      check_value(shared_uvvm_status.found_unexpected_simulation_errors_or_worse, exp_found_unexpected, TB_ERROR, "found_unexpected_simulation_errors_or_worse " & msg, C_SCOPE);
      check_value(shared_uvvm_status.mismatch_on_expected_simulation_errors_or_worse, exp_mismatch, TB_ERROR, "mismatch_on_expected_simulation_errors_or_worse " & msg, C_SCOPE);
    end procedure;

    procedure check_warning_status(
      constant exp_found_unexpected : natural;
      constant exp_mismatch         : natural;
      constant msg                  : string
    ) is
    begin
      check_value(shared_uvvm_status.found_unexpected_simulation_warnings_or_worse, exp_found_unexpected, TB_ERROR, "found_unexpected_simulation_warnings_or_worse " & msg, C_SCOPE);
      check_value(shared_uvvm_status.mismatch_on_expected_simulation_warnings_or_worse, exp_mismatch, TB_ERROR, "mismatch_on_expected_simulation_warnings_or_worse " & msg, C_SCOPE);
    end procedure;

    procedure check_parent_scope(
      constant scope            : string;
      constant exp_parent_scope : string
    ) is
    begin
      check_value(priv_global_hierarchy_tree.get_parent_scope(justify(scope, left, C_HIERARCHY_NODE_NAME_LENGTH)), justify(exp_parent_scope, left, C_HIERARCHY_NODE_NAME_LENGTH), TB_ERROR, "Verifying parent scope of " & scope, C_SCOPE);
    end procedure;

    -- Checks if the alert level is printed for the scope in the global hierarchy tree
    procedure check_alert_level_print(
      constant scope       : string;
      constant alert_level : t_alert_level;
      constant exp_print   : boolean
    ) is
    begin
      priv_global_hierarchy_tree.contains_scope_return_data(scope, v_found, v_node);
      check_value(v_found, TB_ERROR, scope & " in the hierarchy", C_SCOPE);
      check_value(v_node.alert_level_print(alert_level), exp_print, TB_ERROR, "Print of " & to_upper(to_string(alert_level)) & " in " & scope, C_SCOPE);
    end procedure;

  begin
    -- To avoid that log files from different test cases (run in separate
    -- simulations) overwrite each other.
    set_log_file_name(GC_TESTCASE & "_Log.txt");
    set_alert_file_name(GC_TESTCASE & "_Alert.txt");

    log(ID_LOG_HDR, "Hierarchical alerts test case: " & GC_TESTCASE, C_SCOPE);
    if not C_ENABLE_HIERARCHICAL_ALERTS then
      alert(TB_FAILURE, "This testbench requires uvvm_util compiled with C_ENABLE_HIERARCHICAL_ALERTS = true", C_SCOPE);
    end if;

    ------------------------------------------------------------------------------------------------------------------------------
    if GC_TESTCASE = "sim_status_non_first_child" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      add_to_alert_hierarchy("A");
      add_to_alert_hierarchy("B");
      add_to_alert_hierarchy("B1", "B");
      add_to_alert_hierarchy("B2", "B");
      check_value(shared_uvvm_status.simulation_status, 2, TB_ERROR, "simulation_status before report_alert_counters(FINAL)", C_SCOPE);
      set_expected_alerts("B1", ERROR, 1);
      alert(ERROR, "Unexpected error", "B2");
      -- B and Total have 1 counted and 1 expected ERROR. Only B1 and B2 show the mismatch.
      check_status(1, 1, "with a mismatch below a scope that is not a first child");
      set_expected_alerts("B1", ERROR, 0);
      increment_expected_alerts("B2", ERROR);
      check_status(0, 0, "when all alerts are expected");
      report_alert_counters(FINAL);
      check_value(shared_uvvm_status.simulation_status, 0, TB_ERROR, "simulation_status after report_alert_counters(FINAL)", C_SCOPE);

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "scope_as_own_parent" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      add_to_alert_hierarchy("P");
      add_to_alert_hierarchy("C");
      add_to_alert_hierarchy("C", "P");
      increment_expected_alerts("C", ERROR);
      alert(ERROR, "Expected error in C", "C");
      -- Shall be ignored with a warning
      add_to_alert_hierarchy("C", "C");
      check_value(priv_global_hierarchy_tree.get_parent_scope(justify("C", left, C_HIERARCHY_NODE_NAME_LENGTH)) = justify("P", left, C_HIERARCHY_NODE_NAME_LENGTH), TB_ERROR, "Parent of C", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("C", ERROR), 1, TB_ERROR, "Expected ERRORs in C", C_SCOPE);
      check_status(0, 0, "after trying to make a scope its own parent");
    elsif GC_TESTCASE = "long_scope_name" then
    ------------------------------------------------------------------------------------------------------------------------------
      add_to_alert_hierarchy(C_LONG_SCOPE);
      check_value(priv_global_hierarchy_tree.contains_scope(C_LONG_SCOPE), TB_ERROR, "Long scope in the hierarchy", C_SCOPE);
      increment_expected_alerts(C_LONG_SCOPE, WARNING);
      set_stop_limit(C_LONG_SCOPE, WARNING, 5);
      increment_stop_limit(C_LONG_SCOPE, WARNING);
      alert(WARNING, "Expected warning", C_LONG_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts(C_LONG_SCOPE, WARNING), 1, TB_ERROR, "Expected WARNINGs in the long scope", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_stop_limit(C_LONG_SCOPE, WARNING), 6, TB_ERROR, "Stop limit for WARNING in the long scope", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts(C_BASE_HIERARCHY_LEVEL, WARNING), 1, TB_ERROR, "Expected WARNINGs in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      -- A scope that is not in the hierarchy when the alert is given
      alert(TB_WARNING, "Expected warning", "another_" & C_LONG_SCOPE);
      increment_expected_alerts("another_" & C_LONG_SCOPE, TB_WARNING);
    elsif GC_TESTCASE = "scoped_expected_alerts" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      increment_expected_alerts(ERROR, 1, "Before scope_a is in the hierarchy", "scope_a");
      check_value(priv_global_hierarchy_tree.get_expected_alerts("scope_a", ERROR), 1, TB_ERROR, "Expected ERRORs in scope_a", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts(C_BASE_HIERARCHY_LEVEL, ERROR), 1, TB_ERROR, "Expected ERRORs in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      alert(ERROR, "Expected error", "scope_a");

      increment_expected_alerts(WARNING);
      check_value(priv_global_hierarchy_tree.get_expected_alerts(C_SCOPE, WARNING), 1, TB_ERROR, "Expected WARNINGs in the default scope", C_SCOPE);
      warning("Expected warning");

      log(ID_SEQUENCER, "Verifying the scope hierarchy procedures with a scope that isn't in the hierarchy", C_SCOPE);
      increment_expected_alerts("scope_b", TB_WARNING);
      set_expected_alerts("scope_c", TB_WARNING, 1);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("scope_b", TB_WARNING), 1, TB_ERROR, "Expected TB_WARNINGs in scope_b", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("scope_c", TB_WARNING), 1, TB_ERROR, "Expected TB_WARNINGs in scope_c", C_SCOPE);
      alert(TB_WARNING, "Expected warning", "scope_b");
      set_expected_alerts("scope_c", TB_WARNING, 0);
      check_status(0, 0, "when all alerts are expected in their scopes");
    elsif GC_TESTCASE = "stop_limit_scope" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      add_to_alert_hierarchy("A");
      add_to_alert_hierarchy("B");
      set_stop_limit("A", ERROR, 3);
      check_value(priv_global_hierarchy_tree.get_stop_limit("A", ERROR), 3, TB_ERROR, "Stop limit for ERROR in A", C_SCOPE);
      check_value(get_alert_stop_limit(ERROR), 0, TB_ERROR, "Stop limit for ERROR in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      increment_stop_limit("A", ERROR);
      check_value(priv_global_hierarchy_tree.get_stop_limit("A", ERROR), 4, TB_ERROR, "Stop limit for ERROR in A", C_SCOPE);
      check_value(get_alert_stop_limit(ERROR), 0, TB_ERROR, "Stop limit for ERROR in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      increment_expected_alerts("B", ERROR, 4);
      for i in 1 to 4 loop
        alert(ERROR, "Expected error in B. Shall not stop the simulation.", "B");
      end loop;
      log(ID_SEQUENCER, "The simulation was not stopped by the stop limit of A", C_SCOPE);
    elsif GC_TESTCASE = "stop_limit_unknown_scope" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      -- The scopes are not in the hierarchy when their stop limits are set
      set_stop_limit("A", ERROR, 3);
      check_value(priv_global_hierarchy_tree.contains_scope("A"), TB_ERROR, "A in the hierarchy", C_SCOPE);
      check_parent_scope("A", C_BASE_HIERARCHY_LEVEL);
      check_value(priv_global_hierarchy_tree.get_stop_limit("A", ERROR), 3, TB_ERROR, "Stop limit for ERROR in A", C_SCOPE);
      increment_stop_limit("B", ERROR, 2);
      check_value(priv_global_hierarchy_tree.contains_scope("B"), TB_ERROR, "B in the hierarchy", C_SCOPE);
      check_parent_scope("B", C_BASE_HIERARCHY_LEVEL);
      check_value(priv_global_hierarchy_tree.get_stop_limit("B", ERROR), 2, TB_ERROR, "Stop limit for ERROR in B", C_SCOPE);
      check_value(get_alert_stop_limit(ERROR), 0, TB_ERROR, "Stop limit for ERROR in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      increment_expected_alerts("A", ERROR, 2);
      for i in 1 to 2 loop
        alert(ERROR, "Expected error in A. Shall not stop the simulation.", "A");
      end loop;
      log(ID_SEQUENCER, "The simulation was not stopped below the stop limit of A", C_SCOPE);
    elsif GC_TESTCASE = "stop_limit_registered_scope" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      -- The intended use: the child registers itself, and the parent then registers it again with a stop limit.
      add_to_alert_hierarchy("C");
      add_to_alert_hierarchy("P");
      add_to_alert_hierarchy("C", "P", (ERROR => 2, others => 0));
      check_parent_scope("C", "P");
      check_value(priv_global_hierarchy_tree.get_stop_limit("C", ERROR), 2, TB_ERROR, "Stop limit for ERROR in C", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_stop_limit("C", WARNING), 0, TB_ERROR, "Stop limit for WARNING in C", C_SCOPE);
      -- The default stop limit keeps the stop limits of the scope
      add_to_alert_hierarchy("C", "P");
      check_value(priv_global_hierarchy_tree.get_stop_limit("C", ERROR), 2, TB_ERROR, "Stop limit for ERROR in C after the default stop limit", C_SCOPE);
      -- Another stop limit replaces all the stop limits of the scope
      add_to_alert_hierarchy("C", "P", (WARNING => 3, others => 0));
      check_value(priv_global_hierarchy_tree.get_stop_limit("C", ERROR), 0, TB_ERROR, "Stop limit for ERROR in C after a new stop limit", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_stop_limit("C", WARNING), 3, TB_ERROR, "Stop limit for WARNING in C after a new stop limit", C_SCOPE);
      -- A scope that an alert has added to the hierarchy
      alert(NOTE, "Note in D", "D");
      add_to_alert_hierarchy("D", C_BASE_HIERARCHY_LEVEL, (WARNING => 4, others => 0));
      check_parent_scope("D", C_BASE_HIERARCHY_LEVEL);
      check_value(priv_global_hierarchy_tree.get_stop_limit("D", WARNING), 4, TB_ERROR, "Stop limit for WARNING in D", C_SCOPE);
    elsif GC_TESTCASE = "alert_level_print_scope" then
    ------------------------------------------------------------------------------------------------------------------------------
      -- A has a sibling after it. The sibling and the scope below it shall keep their settings.
      add_to_alert_hierarchy("A");
      add_to_alert_hierarchy("A1", "A");
      add_to_alert_hierarchy("B");
      add_to_alert_hierarchy("B1", "B");
      priv_global_hierarchy_tree.disable_alert_level("A", WARNING);
      check_alert_level_print("A", WARNING, false);
      check_alert_level_print("A1", WARNING, false);
      check_alert_level_print("A", ERROR, true);
      check_alert_level_print("B", WARNING, true);
      check_alert_level_print("B1", WARNING, true);
      check_alert_level_print(C_BASE_HIERARCHY_LEVEL, WARNING, true);
      priv_global_hierarchy_tree.disable_all_alert_levels("B");
      priv_global_hierarchy_tree.enable_alert_level("A", WARNING);
      check_alert_level_print("A", WARNING, true);
      check_alert_level_print("A1", WARNING, true);
      for alert_level in NOTE to t_alert_level'right loop
        check_alert_level_print("A", alert_level, true);
        check_alert_level_print("A1", alert_level, true);
        check_alert_level_print("B", alert_level, false);
        check_alert_level_print("B1", alert_level, false);
      end loop;
      priv_global_hierarchy_tree.disable_all_alert_levels("A");
      priv_global_hierarchy_tree.enable_all_alert_levels("B");
      for alert_level in NOTE to t_alert_level'right loop
        check_alert_level_print("A", alert_level, false);
        check_alert_level_print("A1", alert_level, false);
        check_alert_level_print("B", alert_level, true);
        check_alert_level_print("B1", alert_level, true);
        check_alert_level_print(C_BASE_HIERARCHY_LEVEL, alert_level, true);
      end loop;
      priv_global_hierarchy_tree.enable_all_alert_levels("A");
    elsif GC_TESTCASE = "no_alert_level" then
    ------------------------------------------------------------------------------------------------------------------------------
      add_to_alert_hierarchy("A");
      set_expected_alerts("A", WARNING, 2);
      set_stop_limit("A", WARNING, 5);
      -- NO_ALERT has no counters and no stop limit. Each call shall give a TB_WARNING in the scope and change nothing.
      increment_expected_alerts("A", TB_WARNING, 4);
      increment_expected_alerts("A", NO_ALERT);
      set_expected_alerts("A", NO_ALERT, 1);
      increment_stop_limit("A", NO_ALERT);
      set_stop_limit("A", NO_ALERT, 1);
      priv_global_hierarchy_tree.contains_scope_return_data("A", v_found, v_node);
      check_value(v_node.alert_attention_counters(TB_WARNING)(REGARD), 4, TB_ERROR, "Counted TB_WARNINGs in A", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("A", NO_ALERT), 0, TB_ERROR, "Expected NO_ALERTs in A", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_stop_limit("A", NO_ALERT), 0, TB_ERROR, "Stop limit for NO_ALERT in A", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("A", WARNING), 2, TB_ERROR, "Expected WARNINGs in A", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_stop_limit("A", WARNING), 5, TB_ERROR, "Stop limit for WARNING in A", C_SCOPE);
      set_expected_alerts("A", WARNING, 0);
    elsif GC_TESTCASE = "parent_below_scope" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      add_to_alert_hierarchy("P");
      add_to_alert_hierarchy("C", "P");
      add_to_alert_hierarchy("G", "C");
      increment_expected_alerts("G", ERROR);
      alert(ERROR, "Expected error in G", "G");
      -- A scope below P as the new parent of P shall be ignored with a warning
      add_to_alert_hierarchy("P", "C");
      add_to_alert_hierarchy("P", "G");
      check_parent_scope("P", C_BASE_HIERARCHY_LEVEL);
      check_parent_scope("C", "P");
      check_parent_scope("G", "C");
      priv_global_hierarchy_tree.contains_scope_return_data("P", v_found, v_node);
      check_value(v_node.alert_attention_counters(ERROR)(REGARD), 1, TB_ERROR, "Counted ERRORs in P", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("P", ERROR), 1, TB_ERROR, "Expected ERRORs in P", C_SCOPE);
      check_value(get_alert_counter(ERROR), 1, TB_ERROR, "Counted ERRORs in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      check_status(0, 0, "after trying to move a scope below itself");
      -- An alert in G is still counted in all the scopes above it
      increment_expected_alerts("G", ERROR);
      alert(ERROR, "Expected error in G", "G");
      check_value(get_alert_counter(ERROR), 2, TB_ERROR, "Counted ERRORs in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
    elsif GC_TESTCASE = "increment_alert_counter" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      -- The alert counters of the top-level scope are incremented, without an alert message
      increment_alert_counter(ERROR, REGARD, 2);
      check_value(get_alert_counter(ERROR), 2, TB_ERROR, "Counted ERRORs", C_SCOPE);
      check_status(1, 1, "after counting ERRORs that are not expected");
      increment_alert_counter(ERROR, EXPECT, 2);
      check_value(get_alert_counter(ERROR, EXPECT), 2, TB_ERROR, "Expected ERRORs", C_SCOPE);
      check_status(0, 0, "after expecting the counted ERRORs");
      increment_alert_counter(WARNING, IGNORE);
      check_value(get_alert_counter(WARNING, IGNORE), 1, TB_ERROR, "Ignored WARNINGs", C_SCOPE);
      check_value(get_alert_counter(WARNING), 0, TB_ERROR, "Counted WARNINGs", C_SCOPE);
      check_warning_status(0, 0, "after an ignored WARNING");
      -- Default attention and number
      increment_alert_counter(TB_WARNING);
      check_value(get_alert_counter(TB_WARNING), 1, TB_ERROR, "Counted TB_WARNINGs", C_SCOPE);
      check_warning_status(1, 1, "after counting a TB_WARNING that is not expected");
      increment_alert_counter(TB_WARNING, EXPECT);
      check_warning_status(0, 0, "after expecting the counted TB_WARNING");
      increment_alert_counter(NO_ALERT);
      check_value(get_alert_counter(NO_ALERT), 0, TB_ERROR, "Counted NO_ALERTs", C_SCOPE);
      -- A mismatch below the top-level scope that adds up in the top-level scope shall stay in the simulation status
      increment_expected_alerts("B", ERROR);
      alert(ERROR, "Unexpected error in A", "A");
      check_status(1, 1, "with a mismatch below the top-level scope");
      increment_alert_counter(WARNING, EXPECT, 0);
      check_status(1, 1, "after increment_alert_counter() with a mismatch below the top-level scope");
      set_expected_alerts("B", ERROR, 0);
      increment_expected_alerts("A", ERROR);
      check_status(0, 0, "when all alerts are expected in their scopes");
    elsif GC_TESTCASE = "expected_alerts_add_up" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      add_to_alert_hierarchy("P");
      add_to_alert_hierarchy("A", "P");
      add_to_alert_hierarchy("B", "P");
      increment_expected_alerts("A", ERROR);
      increment_expected_alerts("B", ERROR);
      increment_expected_alerts("P", ERROR);
      alert(ERROR, "Expected error", "A");
      alert(ERROR, "Expected error", "B");
      alert(ERROR, "Expected error", "P");
      check_value(priv_global_hierarchy_tree.get_expected_alerts("A", ERROR), 1, TB_ERROR, "Expected ERRORs in A", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts("P", ERROR), 3, TB_ERROR, "Expected ERRORs in P", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts(C_BASE_HIERARCHY_LEVEL, ERROR), 3, TB_ERROR, "Expected ERRORs in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      check_status(0, 0, "when the expected alerts of all scopes add up");

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "default_stop_limit" then
    ------------------------------------------------------------------------------------------------------------------------------
      for alert_level in NOTE to t_alert_level'right loop
        check_value(get_alert_stop_limit(alert_level), C_DEFAULT_STOP_LIMIT(alert_level), TB_ERROR, "Default stop limit for " & to_upper(to_string(alert_level)), C_SCOPE);
      end loop;
      increment_expected_alerts_and_stop_limit(ERROR, 1, "", C_BASE_HIERARCHY_LEVEL);
      check_value(get_alert_stop_limit(ERROR), C_DEFAULT_STOP_LIMIT(ERROR) + 1, TB_ERROR, "Stop limit for ERROR", C_SCOPE);
      alert(ERROR, "Expected error. Shall not stop the simulation.", C_BASE_HIERARCHY_LEVEL);
      log(ID_SEQUENCER, "The simulation was not stopped by the expected error", C_SCOPE);
    elsif GC_TESTCASE = "alert_counter" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      alert(NOTE, "Note in scope_a", "scope_a");
      alert(NOTE, "Note in scope_b", "scope_b");
      set_alert_attention(NOTE, IGNORE);
      alert(NOTE, "Ignored note in scope_a", "scope_a");
      set_alert_attention(NOTE, REGARD);
      increment_expected_alerts("scope_a", NOTE);
      increment_expected_alerts("scope_b", NOTE);
      alert(ERROR, "Expected error", "scope_a");
      increment_expected_alerts("scope_a", ERROR);
      check_value(get_alert_counter(NOTE), 2, TB_ERROR, "Counted NOTEs", C_SCOPE);
      check_value(get_alert_counter(NOTE, EXPECT), 2, TB_ERROR, "Expected NOTEs", C_SCOPE);
      check_value(get_alert_counter(NOTE, IGNORE), 1, TB_ERROR, "Ignored NOTEs", C_SCOPE);
      check_value(get_alert_counter(ERROR), 1, TB_ERROR, "Counted ERRORs", C_SCOPE);
      check_value(get_alert_counter(ERROR, EXPECT), 1, TB_ERROR, "Expected ERRORs", C_SCOPE);
      check_value(get_alert_counter(NO_ALERT), 0, TB_ERROR, "Counted NO_ALERTs", C_SCOPE);
    elsif GC_TESTCASE = "change_parent_moves_alerts" then
    ------------------------------------------------------------------------------------------------------------------------------
      set_alert_stop_limit(ERROR, 0);
      -- The intended use: the child registers itself, and the parent then moves it. Here C has alerts before it is moved.
      add_to_alert_hierarchy("C");
      add_to_alert_hierarchy("P");
      increment_expected_alerts("C", ERROR);
      alert(ERROR, "Expected error in C", "C");
      add_to_alert_hierarchy("C", "P");
      check_value(priv_global_hierarchy_tree.get_parent_scope(justify("C", left, C_HIERARCHY_NODE_NAME_LENGTH)) = justify("P", left, C_HIERARCHY_NODE_NAME_LENGTH), TB_ERROR, "Parent of C", C_SCOPE);
      priv_global_hierarchy_tree.contains_scope_return_data("P", v_found, v_node);
      check_value(v_node.alert_attention_counters(ERROR)(REGARD), 1, TB_ERROR, "Counted ERRORs in P", C_SCOPE);
      check_value(v_node.alert_attention_counters(ERROR)(EXPECT), 1, TB_ERROR, "Expected ERRORs in P", C_SCOPE);
      priv_global_hierarchy_tree.contains_scope_return_data(C_BASE_HIERARCHY_LEVEL, v_found, v_node);
      check_value(v_node.alert_attention_counters(ERROR)(REGARD), 1, TB_ERROR, "Counted ERRORs in " & C_BASE_HIERARCHY_LEVEL, C_SCOPE);
      check_status(0, 0, "after moving a scope with alerts");

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "alert_hierarchy_pkg" then
    ------------------------------------------------------------------------------------------------------------------------------
      -- Moved from methods_tb_alert_arch.vhd, where it was commented out because it needs hierarchical alerts enabled.
      -- The stop limits are disabled, since the default stop limits stop the simulation at the first ERROR.
      set_alert_stop_limit(ERROR, 0);
      set_alert_stop_limit(TB_ERROR, 0);

      log(ID_SEQUENCER, "Alerts in the scopes of a hierarchy", C_SCOPE);
      add_to_alert_hierarchy("test_hier_0", C_BASE_HIERARCHY_LEVEL, C_NO_STOP_LIMIT);
      add_to_alert_hierarchy("test_hier_1", "test_hier_0", C_NO_STOP_LIMIT);
      add_to_alert_hierarchy("test_hier_2", "test_hier_1", C_NO_STOP_LIMIT);
      add_to_alert_hierarchy("test_hier_3", "test_hier_1", C_NO_STOP_LIMIT);
      add_to_alert_hierarchy("test_hier_4", C_BASE_HIERARCHY_LEVEL, C_NO_STOP_LIMIT);
      add_to_alert_hierarchy("test_hier_5", "test_hier_4", C_NO_STOP_LIMIT);
      check_parent_scope("test_hier_0", C_BASE_HIERARCHY_LEVEL);
      check_parent_scope("test_hier_3", "test_hier_1");
      check_parent_scope("test_hier_5", "test_hier_4");

      hierarchical_alert(WARNING, "this is a test", "test_hier_0", C_DEFAULT_ALERT_ATTENTION(WARNING));
      hierarchical_alert(WARNING, "this is a test", "test_hier_1", C_DEFAULT_ALERT_ATTENTION(WARNING));
      hierarchical_alert(WARNING, "this is a test", "test_hier_2", C_DEFAULT_ALERT_ATTENTION(WARNING));
      hierarchical_alert(WARNING, "this is a test", "test_hier_3", C_DEFAULT_ALERT_ATTENTION(WARNING));
      for i in 1 to 4 loop
        hierarchical_alert(WARNING, "this is a test", "test_hier_5", C_DEFAULT_ALERT_ATTENTION(WARNING));
      end loop;
      check_warning_status(1, 1, "with unexpected WARNINGs");
      check_status(0, 0, "with unexpected WARNINGs");
      print_hierarchical_log(INTERMEDIATE);
      increment_expected_alerts("test_hier_0", WARNING);
      increment_expected_alerts("test_hier_1", WARNING);
      increment_expected_alerts("test_hier_2", WARNING);
      increment_expected_alerts("test_hier_3", WARNING);
      increment_expected_alerts("test_hier_5", WARNING, 4);
      check_warning_status(0, 0, "when all WARNINGs are expected");

      log(ID_SEQUENCER, "Expected alerts and stop limit in a scope", C_SCOPE);
      -- Set expected alerts to 5 ERRORs, stop limit to 6 ERRORs, then give 5 ERRORs.
      set_expected_alerts("test_hier_5", ERROR, 5);
      set_stop_limit("test_hier_5", ERROR, 6);
      for i in 1 to 5 loop
        check_status(0, 1, "before ERROR " & to_string(i) & " of 5");
        hierarchical_alert(ERROR, "this is a test", "test_hier_5", C_DEFAULT_ALERT_ATTENTION(ERROR));
      end loop;
      check_status(0, 0, "after 5 expected ERRORs");
      -- Increment expected and stop limit. Then give another error.
      increment_expected_alerts("test_hier_5", ERROR);
      increment_stop_limit("test_hier_5", ERROR);
      check_status(0, 1, "before ERROR 6 of 6");
      hierarchical_alert(ERROR, "this is a test", "test_hier_5", C_DEFAULT_ALERT_ATTENTION(ERROR));
      check_status(0, 0, "after 6 expected ERRORs");

      log(ID_SEQUENCER, "Alert with a scope that is not registered", C_SCOPE);
      -- The scope is registered automatically below the base level
      hierarchical_alert(WARNING, "this is a test", "auto_hier_0", C_DEFAULT_ALERT_ATTENTION(WARNING));
      check_parent_scope("auto_hier_0", C_BASE_HIERARCHY_LEVEL);
      check_warning_status(1, 1, "with an unexpected WARNING in the new scope");
      increment_expected_alerts("auto_hier_0", WARNING);
      check_warning_status(0, 0, "when the WARNING in the new scope is expected");
      print_hierarchical_log(INTERMEDIATE);

      log(ID_SEQUENCER, "Alerts and stop limits on the base level", C_SCOPE);
      increment_expected_alerts(C_BASE_HIERARCHY_LEVEL, NOTE);
      hierarchical_alert(NOTE, "this is a test", C_BASE_HIERARCHY_LEVEL, C_DEFAULT_ALERT_ATTENTION(NOTE));
      for i in 1 to 5 loop
        increment_expected_alerts(C_BASE_HIERARCHY_LEVEL, WARNING);
        hierarchical_alert(WARNING, "this is a test : " & to_string(i), C_BASE_HIERARCHY_LEVEL, C_DEFAULT_ALERT_ATTENTION(WARNING));
      end loop;
      for i in 1 to 3 loop
        increment_expected_alerts(C_BASE_HIERARCHY_LEVEL, TB_WARNING);
        hierarchical_alert(TB_WARNING, "this is a test : " & to_string(i), C_BASE_HIERARCHY_LEVEL, C_DEFAULT_ALERT_ATTENTION(TB_WARNING));
      end loop;
      -- The base level already has 6 ERRORs from test_hier_5. Stay one ERROR below the stop limit.
      set_stop_limit(C_BASE_HIERARCHY_LEVEL, ERROR, 6 + 4);
      for i in 1 to 3 loop
        increment_expected_alerts(C_BASE_HIERARCHY_LEVEL, ERROR);
        hierarchical_alert(ERROR, "this is a test : " & to_string(i), C_BASE_HIERARCHY_LEVEL, C_DEFAULT_ALERT_ATTENTION(ERROR));
      end loop;
      check_warning_status(0, 0, "after the expected alerts on the base level");
      check_status(0, 0, "after the expected alerts on the base level");

      log(ID_SEQUENCER, "Registration by the parent overrides the registration by the child", C_SCOPE);
      add_to_alert_hierarchy("child", C_BASE_HIERARCHY_LEVEL, C_NO_STOP_LIMIT);
      check_parent_scope("child", C_BASE_HIERARCHY_LEVEL);
      add_to_alert_hierarchy("parent", C_BASE_HIERARCHY_LEVEL, C_NO_STOP_LIMIT);
      check_parent_scope("parent", C_BASE_HIERARCHY_LEVEL);
      add_to_alert_hierarchy("child", "parent", C_NO_STOP_LIMIT);
      check_parent_scope("child", "parent");
      -- The parent is not changed back to the base level
      add_to_alert_hierarchy("child", C_BASE_HIERARCHY_LEVEL, C_NO_STOP_LIMIT);
      check_parent_scope("child", "parent");
      print_hierarchical_log(INTERMEDIATE);

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "hierarchical_alerts_report" then
    ------------------------------------------------------------------------------------------------------------------------------
      log(ID_LOG_HDR, "Verifying hierarchy linked list minor alerts report summary", C_TREE_SCOPE);

      v_local_hierarchy_tree.initialize_hierarchy(justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), (others => 0));

      v_local_hierarchy_tree.insert_in_tree((justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.insert_in_tree((justify("second_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("second_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.insert_in_tree((justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.insert_in_tree((justify("fourth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("fourth_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.print_hierarchical_log;

      log("Enabling all alert levels in entire hierarchy. Minor alerts for all nodes triggered.");
      v_local_hierarchy_tree.enable_all_alert_levels("TB seq");

      log("Testing NOTE with fourth_node");
      v_local_hierarchy_tree.alert("fourth_node", NOTE);
      v_local_hierarchy_tree.print_hierarchical_log;
      v_local_hierarchy_tree.increment_expected_alerts("fourth_node", NOTE);
      log("Expecting no major or minor alerts");
      v_local_hierarchy_tree.print_hierarchical_log;

      log("Testing TB_NOTE with third_node");
      v_local_hierarchy_tree.alert("third_node", TB_NOTE);
      v_local_hierarchy_tree.print_hierarchical_log;
      v_local_hierarchy_tree.increment_expected_alerts("third_node", TB_NOTE);
      log("Expecting no major or minor alerts");
      v_local_hierarchy_tree.print_hierarchical_log;

      log("Testing WARNING with second_node");
      v_local_hierarchy_tree.alert("second_node", WARNING);
      v_local_hierarchy_tree.print_hierarchical_log;
      v_local_hierarchy_tree.increment_expected_alerts("second_node", WARNING);
      log("Expecting no major or minor alerts");
      v_local_hierarchy_tree.print_hierarchical_log;

      log("Testing TB_WARNING with first_node");
      v_local_hierarchy_tree.alert("first_node", TB_WARNING);
      v_local_hierarchy_tree.print_hierarchical_log;
      v_local_hierarchy_tree.increment_expected_alerts("first_node", TB_WARNING);
      log("Expecting no major or minor alerts");
      v_local_hierarchy_tree.print_hierarchical_log;

      log("Testing MANUAL_CHECK with TB seq");
      v_local_hierarchy_tree.alert("TB seq", MANUAL_CHECK);
      v_local_hierarchy_tree.print_hierarchical_log;
      v_local_hierarchy_tree.increment_expected_alerts("TB seq", MANUAL_CHECK);
      log("Expecting no major or minor alerts");
      v_local_hierarchy_tree.print_hierarchical_log;

      log("Adding more levels to check the tree lines");
      v_local_hierarchy_tree.insert_in_tree((justify("fifth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("second_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      v_local_hierarchy_tree.insert_in_tree((justify("sixth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("fifth_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      v_local_hierarchy_tree.insert_in_tree((justify("seventh_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("fifth_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      v_local_hierarchy_tree.insert_in_tree((justify("eighth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("second_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      v_local_hierarchy_tree.insert_in_tree((justify("ninth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      v_local_hierarchy_tree.insert_in_tree((justify("tenth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("fourth_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      v_local_hierarchy_tree.print_hierarchical_log;

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "hierarchical_alerts" then
    ------------------------------------------------------------------------------------------------------------------------------
      --------------------------------------------------------------------------------
      log(ID_LOG_HDR, "Verifying hierarchy_linked_list_pkg", C_TREE_SCOPE);
      --------------------------------------------------------------------------------
      -- Verifying:
      --  initialize_hierarchy
      --  is_empty()
      --  is_not_empty()
      --  get_size()
      --  clear()
      --  contains_scope()
      --  contains_scope_return_data()
      --
      check_value(v_local_hierarchy_tree.is_empty, error, "Verifying that local hierarchy tree is empty before first init!");
      for i in 1 to 10 loop
        -- Initialize hierarchy tree
        v_local_hierarchy_tree.initialize_hierarchy(justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), (others => 0));
        check_value(v_local_hierarchy_tree.is_not_empty, error, "Verifying that local hierarchy tree is not empty!");
        check_value(v_local_hierarchy_tree.get_size, 1, error, "Verifying size!");
        check_value(v_local_hierarchy_tree.contains_scope(justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH)), error, "Verifying scope is in tree");
        v_local_hierarchy_tree.contains_scope_return_data(justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), v_bool, v_dummy_hierarchy_node);
        check_value(v_bool, error, "Verifying that scope was found");
        check_value(v_dummy_hierarchy_node = (justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), error, "Verifying that node is identical with what was inserted");
        if i > 1 then
          for j in 1 to i - 1 loop
            v_local_hierarchy_tree.insert_in_tree((justify(integer'image(j), left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH));
            check_value(v_local_hierarchy_tree.get_size, j + 1, error, "Verifying size!");
            check_value(v_local_hierarchy_tree.contains_scope(justify(integer'image(j), left, C_HIERARCHY_NODE_NAME_LENGTH)), error, "Verifying scope is in tree");
            v_local_hierarchy_tree.contains_scope_return_data(justify(integer'image(j), left, C_HIERARCHY_NODE_NAME_LENGTH), v_bool, v_dummy_hierarchy_node);
            check_value(v_bool, error, "Verifying that scope was found");
            check_value(v_dummy_hierarchy_node = (justify(integer'image(j), left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), error, "Verifying that node is identical with what was inserted");
          end loop;
        end if;

        v_local_hierarchy_tree.clear;
        check_value(v_local_hierarchy_tree.is_empty, error, "Verifying that local hierarchy tree is empty after iteration!");
      end loop;

      -- Verify data structure details:
      --  insert_in_tree()
      --  get_parent_scope()
      --  change_parent()
      v_local_hierarchy_tree.initialize_hierarchy(justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), (others => 0));

      v_local_hierarchy_tree.insert_in_tree((justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.insert_in_tree((justify("second_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("second_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.insert_in_tree((justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.insert_in_tree((justify("fourth_node", left, C_HIERARCHY_NODE_NAME_LENGTH), (others => (others => 0)), (others => 0), (others => true)), justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("fourth_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.print_hierarchical_log;

      v_local_hierarchy_tree.change_parent(justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH), justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH));
      check_value(v_local_hierarchy_tree.get_parent_scope((justify("third_node", left, C_HIERARCHY_NODE_NAME_LENGTH))) = justify("first_node", left, C_HIERARCHY_NODE_NAME_LENGTH), error, "Verifying parent scope!");

      v_local_hierarchy_tree.print_hierarchical_log;

      --  Alert related
      log("Verifying that expected alerts propagate correctly.");
      check_value(v_local_hierarchy_tree.get_expected_alerts("first_node", note) = 0, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("second_node", note) = 0, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("third_node", note) = 0, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("fourth_node", note) = 0, error, "Verifying expected alerts!");
      v_local_hierarchy_tree.set_expected_alerts("fourth_node", note, 14);
      check_value(v_local_hierarchy_tree.get_expected_alerts("fourth_node", note) = 14, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("third_node", note), 14, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("first_node", note), 14, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("TB seq", note), 14, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("second_node", note), 0, error, "Verifying expected alerts!");
      v_local_hierarchy_tree.increment_expected_alerts("fourth_node", note);
      check_value(v_local_hierarchy_tree.get_expected_alerts("fourth_node", note) = 15, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("third_node", note), 15, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("first_node", note), 15, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("TB seq", note), 15, error, "Verifying expected alerts!");
      check_value(v_local_hierarchy_tree.get_expected_alerts("second_node", note), 0, error, "Verifying expected alerts!");
      v_local_hierarchy_tree.print_hierarchical_log;

      v_local_hierarchy_tree.set_expected_alerts("fourth_node", note, 0);
      v_local_hierarchy_tree.set_expected_alerts("third_node", note, 0);
      v_local_hierarchy_tree.set_expected_alerts("first_node", note, 0);
      v_local_hierarchy_tree.set_expected_alerts("TB seq", note, 0);
      v_local_hierarchy_tree.set_expected_alerts("second_node", note, 0);

      log("Verifying that alerts propagate correctly for all alert levels");
      for alert_level in note to t_alert_level'right loop
        v_local_hierarchy_tree.alert("fourth_node", alert_level, REGARD, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("third_node", alert_level, REGARD, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("second_node", alert_level, REGARD, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("first_node", alert_level, REGARD, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("TB seq", alert_level, REGARD, "testing with alert_level " & to_upper(to_string(alert_level)));

        v_local_hierarchy_tree.alert("fourth_node", alert_level, IGNORE, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("third_node", alert_level, IGNORE, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("second_node", alert_level, IGNORE, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("first_node", alert_level, IGNORE, "testing with alert_level " & to_upper(to_string(alert_level)));
        v_local_hierarchy_tree.alert("TB seq", alert_level, IGNORE, "testing with alert_level " & to_upper(to_string(alert_level)));

        v_local_hierarchy_tree.increment_expected_alerts("fourth_node", alert_level);
        v_local_hierarchy_tree.increment_expected_alerts("third_node", alert_level);
        v_local_hierarchy_tree.increment_expected_alerts("second_node", alert_level);
        v_local_hierarchy_tree.increment_expected_alerts("first_node", alert_level);
        v_local_hierarchy_tree.increment_expected_alerts("TB seq", alert_level);
      end loop;

      v_local_hierarchy_tree.print_hierarchical_log;

      log("Verifying hierarchical stop limits");

      for alert_level in note to t_alert_level'right loop
        check_value(v_local_hierarchy_tree.get_top_level_stop_limit(alert_level), 0, error, "Verifying top level stop limit default implicitly!");
        check_value(v_local_hierarchy_tree.get_stop_limit("TB seq", alert_level), 0, error, "Verifying top level stop limit default explicitly!");
        v_local_hierarchy_tree.set_top_level_stop_limit(alert_level, 400);
        check_value(v_local_hierarchy_tree.get_top_level_stop_limit(alert_level), 400, error, "Verifying top level stop limit change implicitly!");
        check_value(v_local_hierarchy_tree.get_stop_limit("TB seq", alert_level), 400, error, "Verifying top level stop limit change explicitly!");
        v_local_hierarchy_tree.set_top_level_stop_limit(alert_level, 0);
        check_value(v_local_hierarchy_tree.get_top_level_stop_limit(alert_level), 0, error, "Verifying top level stop limit back to default implicitly!");
        check_value(v_local_hierarchy_tree.get_stop_limit("TB seq", alert_level), 0, error, "Verifying top level stop limit back to default explicitly!");

        --  What test cases are required for hierarchical stop limits?
        --    1.  Set stop limit. Verify that it only applies to that scope.
        --    2.  Increment stop limit. Verify that it only applies to that scope.
        --    3.  Verify that the simulation actually stops when the limits
        --        are reached on each hierarchy level
        --        -- How to do that? Manually...
        check_value(v_local_hierarchy_tree.get_stop_limit("second_node", alert_level), 0, error, "Verifying that second node has 0 as stop limit before starting test");
        v_local_hierarchy_tree.set_stop_limit("fourth_node", alert_level, 1337);
        -- Shall not propagate to third->first->tbseq
        check_value(v_local_hierarchy_tree.get_stop_limit("fourth_node", alert_level), 1337, error, "Verifying stop limit");
        check_value(v_local_hierarchy_tree.get_stop_limit("third_node", alert_level), 0, error, "Verifying that stop limit is not propagated");
        check_value(v_local_hierarchy_tree.get_stop_limit("first_node", alert_level), 0, error, "Verifying that stop limit is not propagated");
        check_value(v_local_hierarchy_tree.get_stop_limit("TB seq", alert_level), 0, error, "Verifying that stop limit is not propagated");
        -- Verify that other branch was not touched
        check_value(v_local_hierarchy_tree.get_stop_limit("second_node", alert_level), 0, error, "Verifying that other branches did not receive new stop limit");
        v_local_hierarchy_tree.increment_stop_limit("second_node", alert_level, 14);
        check_value(v_local_hierarchy_tree.get_stop_limit("second_node", alert_level), 14, error, "Verifying stop limit increment");
        check_value(v_local_hierarchy_tree.get_stop_limit("first_node", alert_level), 0, error, "Verifying that stop limit is not propagated");
        check_value(v_local_hierarchy_tree.get_stop_limit("TB seq", alert_level), 0, error, "Verifying that stop limit is not propagated");
        -- Verify increment on third node. Second and fourth node shall not change.
        v_local_hierarchy_tree.increment_stop_limit("third_node", alert_level);
        check_value(v_local_hierarchy_tree.get_stop_limit("third_node", alert_level), 1, error, "Verifying stop limit increment");
        check_value(v_local_hierarchy_tree.get_stop_limit("first_node", alert_level), 0, error, "Verifying that stop limit is not propagated");
        check_value(v_local_hierarchy_tree.get_stop_limit("fourth_node", alert_level), 1337, error, "Verifying that child stop limit is unchanged");
        check_value(v_local_hierarchy_tree.get_stop_limit("second_node", alert_level), 14, error, "Verifying that sibling stop limit is unchanged");
        -- Remove the limits again, so that the alerts below don't stop the simulation
        v_local_hierarchy_tree.set_stop_limit("fourth_node", alert_level, 0);
        v_local_hierarchy_tree.set_stop_limit("third_node", alert_level, 0);
        v_local_hierarchy_tree.set_stop_limit("second_node", alert_level, 0);
      end loop;

      -- Verify that the simulation stops at the limits. Must be done manually.
      -- v_local_hierarchy_tree.set_top_level_stop_limit(TB_WARNING, 13);
      -- for i in 1 to 14 loop
      -- v_local_hierarchy_tree.alert("second_node", TB_WARNING);
      -- end loop;

      log("Verifying alert level printing for several nodes");
      alert(MANUAL_CHECK, "VERIFY THIS");

      -- Disable all alert levels for the top node.
      -- No alerts shall then be printed for any alert level
      log("Disabling all alert levels in entire hierarchy. No alerts between this log message and the next.");
      v_local_hierarchy_tree.disable_all_alert_levels("TB seq");
      v_local_hierarchy_tree.alert("fourth_node", TB_ERROR);
      v_local_hierarchy_tree.alert("third_node", TB_ERROR);
      v_local_hierarchy_tree.alert("second_node", TB_ERROR);
      v_local_hierarchy_tree.alert("first_node", TB_ERROR);
      v_local_hierarchy_tree.alert("TB seq", TB_ERROR);
      log("Are there any alert messages between this message and the previous one? If so it is an ERROR.");

      -- Enable all alert levels for the top node.
      -- All other nodes shall then give alerts on all alert levels since it propagates downwards.
      log("Enabling all alert levels in entire hierarchy. Some alerts between this log message and the next.");
      v_local_hierarchy_tree.enable_all_alert_levels("TB seq");
      v_local_hierarchy_tree.alert("fourth_node", TB_ERROR);
      v_local_hierarchy_tree.alert("third_node", TB_ERROR);
      v_local_hierarchy_tree.alert("second_node", TB_ERROR);
      v_local_hierarchy_tree.alert("first_node", TB_ERROR);
      v_local_hierarchy_tree.alert("TB seq", TB_ERROR);
      log("Are there any alert messages between this message and the previous one? If so it is CORRECT.");

      -- Then disable specific alert level from third_node
      -- Verify that all alerts from nodes other than third_node and fourth_node are printed
      log("Disabling TB_ERROR alert level for third_node and downwards (fourth_node). No alerts for these nodes at this alert level between this log message and the next. All others shall have alerts printed.");
      v_local_hierarchy_tree.disable_alert_level("third_node", TB_ERROR);
      v_local_hierarchy_tree.alert("fourth_node", TB_ERROR);
      v_local_hierarchy_tree.alert("third_node", TB_ERROR);
      log("Are there any alert messages between this message and the previous one? If so it is an ERROR.");
      v_local_hierarchy_tree.alert("second_node", TB_ERROR);
      v_local_hierarchy_tree.alert("first_node", TB_ERROR);
      v_local_hierarchy_tree.alert("TB seq", TB_ERROR);
      log("Are there any alert messages between this message and the previous one? If so it is CORRECT.");
      log("Enabling TB_ERROR for third_node and fourth_node again");
      v_local_hierarchy_tree.enable_alert_level("third_node", TB_ERROR);
      v_local_hierarchy_tree.alert("fourth_node", TB_ERROR);
      v_local_hierarchy_tree.alert("third_node", TB_ERROR);
      log("Are there any alert messages between this message and the previous one? If so it is CORRECT.");

      v_local_hierarchy_tree.clear;

      log("Verifying that an alert in an unknown scope adds the scope below the top level, also when the top level isn't C_BASE_HIERARCHY_LEVEL");
      v_local_hierarchy_tree.initialize_hierarchy(justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), (others => 0));
      v_local_hierarchy_tree.alert(justify("unknown_scope", left, C_HIERARCHY_NODE_NAME_LENGTH), NOTE, IGNORE);
      check_value(v_local_hierarchy_tree.get_parent_scope(justify("unknown_scope", left, C_HIERARCHY_NODE_NAME_LENGTH)) = justify(C_TREE_SCOPE, left, C_HIERARCHY_NODE_NAME_LENGTH), ERROR, "Verifying parent scope of added scope");
      check_value(v_local_hierarchy_tree.get_size, 2, ERROR, "Verifying size");

      v_local_hierarchy_tree.clear;

    else
      alert(TB_FAILURE, "Unknown test case: " & GC_TESTCASE, C_SCOPE);
    end if;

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

end architecture func;
