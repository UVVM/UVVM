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

architecture alert_arch of methods_tb is
begin

  p_main : process
    constant C_SCOPE                : string := "TB seq";
    variable v_alert_stop_limit     : natural;
    variable v_alert_count          : natural;

    alias found_unexpected_simulation_warnings_or_worse is shared_uvvm_status.found_unexpected_simulation_warnings_or_worse;
    alias found_unexpected_simulation_errors_or_worse is shared_uvvm_status.found_unexpected_simulation_errors_or_worse;
    alias mismatch_on_expected_simulation_warnings_or_worse is shared_uvvm_status.mismatch_on_expected_simulation_warnings_or_worse;
    alias mismatch_on_expected_simulation_errors_or_worse is shared_uvvm_status.mismatch_on_expected_simulation_errors_or_worse;
  begin
    -- To avoid that log files from different test cases (run in separate
    -- simulations) overwrite each other.
    set_log_file_name(GC_TESTCASE & "_Log.txt");
    set_alert_file_name(GC_TESTCASE & "_Alert.txt");

    ------------------------------------------------------------------------------------------------------------------------------
    if GC_TESTCASE = "alert_summary_report" then
    ------------------------------------------------------------------------------------------------------------------------------
      log(ID_LOG_HDR, "Testing alert summary report", C_SCOPE);

      log("Testing without any major or minor alerts");
      report_alert_counters(FINAL);

      log("Testing NOTE");
      alert(NOTE, "This alert shall set mismatch in minor alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(NOTE);

      log("Testing TB_NOTE");
      alert(TB_NOTE, "This alert shall set mismatch in minor alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(TB_NOTE);

      log("Testing WARNING");
      alert(WARNING, "This alert shall set mismatch in minor alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(WARNING);

      log("Testing TB_WARNING");
      alert(TB_WARNING, "This alert shall set mismatch in minor alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(TB_WARNING);

      log("Testing MANUAL_CHECK");
      alert(MANUAL_CHECK, "This alert shall set mismatch in minor alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(MANUAL_CHECK);

      log("Testing ERROR");
      set_alert_stop_limit(ERROR, 2);
      alert(ERROR, "This alert shall set mismatch in major alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(ERROR);

      log("Testing TB_ERROR");
      set_alert_stop_limit(TB_ERROR, 2);
      alert(TB_ERROR, "This alert shall set mismatch in major alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(TB_ERROR);

      log("Testing FAILURE");
      set_alert_stop_limit(FAILURE, 2);
      alert(FAILURE, "This alert shall set mismatch in major alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(FAILURE);

      log("Testing TB_FAILURE");
      set_alert_stop_limit(TB_FAILURE, 2);
      alert(TB_FAILURE, "This alert shall set mismatch in major alerts report", C_SCOPE);
      report_alert_counters(FINAL);
      increment_expected_alerts(TB_FAILURE);

      log("Testing final summary, all OK");

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "ignored_alerts" then
    ------------------------------------------------------------------------------------------------------------------------------
      log(ID_LOG_HDR, "Testing alert_level NO_ALERT and related functions", C_SCOPE);

      alert(NO_ALERT, "This alert shall not cause simulation stop, nor be visible in the transcript", C_SCOPE);
      log("Testing set of NO_ALERT alert stop limit (should fail)");
      set_alert_stop_limit(NO_ALERT, 2);
      check_value(get_alert_stop_limit(NO_ALERT), 0, TB_ERROR, "Verifying that alert stop limit for NO_ALERT is 0 (never)", C_SCOPE);
      log("Testing set of NO_ALERT alert attention (should fail)");
      set_alert_attention(NO_ALERT, REGARD);
      check_value(get_alert_attention(NO_ALERT) = IGNORE, TB_ERROR, "Verifying that alert attention for NO_ALERT is IGNORE", C_SCOPE);
      log("Testing increment_expected_alerts for NO_ALERT (should fail)");
      increment_expected_alerts(NO_ALERT, 4);
      increment_expected_alerts(TB_WARNING, 3);

      log("Testing increment_expected_alerts_and_stop_limit");
      v_alert_stop_limit := get_alert_stop_limit(TB_FAILURE);
      v_alert_count      := get_alert_counter(TB_FAILURE);
      increment_expected_alerts_and_stop_limit(TB_FAILURE);
      check_value(get_alert_stop_limit(TB_FAILURE) = (v_alert_stop_limit + 1), TB_ERROR, "Verifying that TB_WARNING alert stop limit was incremented", C_SCOPE);
      check_value(true = false, TB_FAILURE, "Cause TB_FAILURE trigger", C_SCOPE);

    ------------------------------------------------------------------------------------------------------------------------------
    elsif GC_TESTCASE = "hierarchical_alerts_before_init" then
    ------------------------------------------------------------------------------------------------------------------------------
      log(ID_LOG_HDR, "Verifying the global alert hierarchy procedures before the hierarchy is initialized", C_SCOPE);
      -- initialize_util() only initializes the global hierarchy when C_ENABLE_HIERARCHICAL_ALERTS is true, so it is not
      -- initialized here. This is the same as calling one of these procedures first in a testbench with hierarchical alerts.
      check_value(get_hierarchical_alert_top_level_stop_limit(ERROR), C_DEFAULT_STOP_LIMIT(ERROR), ERROR, "Verifying default top level stop limit", C_SCOPE);
      set_hierarchical_alert_top_level_stop_limit(ERROR, 2);
      check_value(get_hierarchical_alert_top_level_stop_limit(ERROR), 2, ERROR, "Verifying top level stop limit", C_SCOPE);
      add_to_alert_hierarchy("test_hier_1");
      set_stop_limit("test_hier_1", ERROR, 3);
      increment_expected_alerts("test_hier_1", WARNING);
      hierarchical_alert(WARNING, "this is a test", "test_hier_1", C_DEFAULT_ALERT_ATTENTION(WARNING));
      check_value(priv_global_hierarchy_tree.get_parent_scope(justify("test_hier_1", left, C_HIERARCHY_NODE_NAME_LENGTH)) = justify(C_BASE_HIERARCHY_LEVEL, left, C_HIERARCHY_NODE_NAME_LENGTH), ERROR, "Verifying parent scope", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_stop_limit(justify("test_hier_1", left, C_HIERARCHY_NODE_NAME_LENGTH), ERROR), 3, ERROR, "Verifying stop limit", C_SCOPE);
      check_value(priv_global_hierarchy_tree.get_expected_alerts(justify("test_hier_1", left, C_HIERARCHY_NODE_NAME_LENGTH), WARNING), 1, ERROR, "Verifying expected alerts", C_SCOPE);
      print_hierarchical_log(INTERMEDIATE);

    end if;

    -----------------------------------------------------------------------------
    -- Ending the simulation
    -----------------------------------------------------------------------------
    wait for 1000 ns;                   -- to allow some time for completion
    report_alert_counters(INTERMEDIATE);
    report_alert_counters(FINAL);       -- Report final counters and print conclusion for simulation (Success/Fail)
    log(ID_LOG_HDR, "SIMULATION COMPLETED", C_SCOPE);

    -- Finish the simulation
    std.env.stop;
    wait;                               -- to stop completely
  end process p_main;

end architecture alert_arch;
