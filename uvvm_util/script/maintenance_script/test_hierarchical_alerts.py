# Runs the testbenches in tb/maintenance_tb/hierarchical_alerts with uvvm_util compiled with C_ENABLE_HIERARCHICAL_ALERTS = true.
# The constant is fixed at compile time, so this needs its own build. Called from test.py in a separate sim directory.
# The log and alert files of the test cases that have golden files in golden_hierarchical_alerts are compared with them.
import os
import re
import sys

try:
    from hdlregression import HDLRegression
except:
    print('Unable to import HDLRegression module. See HDLRegression documentation for installation instructions.')
    sys.exit(1)

# Pylint can resolve this to the verify_with_golden.py of another module when linting the whole repository
from verify_with_golden import compare_lines  # pylint: disable=no-name-in-module

script_dir = os.path.dirname(os.path.abspath(__file__))
util_dir = os.path.abspath(os.path.join(script_dir, '..', '..'))


# Compare the output files in the sim directory with the golden files of the simulator. Returns the number of errors.
def verify_with_golden(golden_dir, sim_dir):
    print('Verify hierarchical alerts golden files :')
    print('Path for output files: %s' % (sim_dir))
    print('Path for golden files: %s' % (golden_dir))
    golden_files = sorted(file for file in os.listdir(golden_dir) if file.endswith('.txt')) if os.path.isdir(golden_dir) else []
    output_files = {}
    for dirpath, dirs, files in os.walk(os.path.join(sim_dir, 'hdlregression', 'test')):
        for file in files:
            output_files[file.lower()] = os.path.join(dirpath, file)

    num_errors = 0
    for golden_file in golden_files:
        output_file = output_files.get(golden_file.lower())
        if output_file is None:
            print('Missing test run file: %s' % (golden_file))
            num_errors += 1
            continue
        with open(os.path.join(golden_dir, golden_file), 'r') as file:
            golden_lines = file.readlines()
        with open(output_file, 'r') as file:
            output_lines = file.readlines()
        # compare_lines() returns False when the number of lines is different
        error_lines = compare_lines(golden_lines, output_lines)
        if error_lines is False or error_lines:
            print('\n%s\nMismatch in file: %s' % (50 * '-', output_file.replace('\\', '/')))
            for line in error_lines or ['Number of lines: golden %d, output %d' % (len(golden_lines), len(output_lines))]:
                print(line)
            num_errors += 1

    print('Number of golden files found : %d' % (len(golden_files)))
    print('Number of verified files with errors : %d' % (num_errors))
    if len(golden_files) == 0:
        print('Missing files for comparing with golden! Returning fail!')
        num_errors += 1
    return num_errors


print('Verify UVVM Util with hierarchical alerts enabled')

with open(os.path.join(util_dir, 'src', 'adaptations_pkg.vhd'), 'r', encoding='utf-8', newline='') as file:
    adaptations = file.read()
adaptations, num_replaced = re.subn(r'(C_ENABLE_HIERARCHICAL_ALERTS\s*:\s*boolean\s*:=\s*)false', r'\1true', adaptations, flags=re.IGNORECASE)
if num_replaced != 1:
    print('Unable to enable C_ENABLE_HIERARCHICAL_ALERTS in adaptations_pkg.vhd')
    sys.exit(1)
patched_adaptations = os.path.join(os.getcwd(), 'adaptations_pkg.vhd')
with open(patched_adaptations, 'w', encoding='utf-8', newline='') as file:
    file.write(adaptations)

hr = HDLRegression()

hr.add_files(os.path.join(util_dir, 'src', '*.vhd'), 'uvvm_util')
hr.remove_file('adaptations_pkg.vhd', 'uvvm_util')
hr.add_files(patched_adaptations, 'uvvm_util')
hr.add_files(os.path.join(util_dir, 'tb', 'maintenance_tb', 'hierarchical_alerts', '*.vhd'), 'uvvm_util_tb')

# Set simulator name and options
sim_options    = None
global_options = None
simulator_name = hr.settings.get_simulator_name()
if simulator_name == "MODELSIM":
    sim_options = "-t ps"
elif simulator_name in ["GHDL"]:
    com_options = ["--ieee=standard", "--std=08", "-frelaxed-rules", "-Wall", "--warn-no-shared", "--warn-no-hide", "--warn-no-delayed-checks"]
    hr.set_simulator(simulator=simulator_name, com_options=com_options)
elif simulator_name == "NVC":
    global_options = ["--stderr=error", "--messages=compact", "-M64m", "-H2g"]

hr.start(sim_options=sim_options, global_options=global_options)

num_failing_tests = hr.get_num_fail_tests()
num_passing_tests = hr.get_num_pass_tests()

# Check with golden reference
golden_dir_names = {'MODELSIM': 'modelsim', 'RIVIERA-PRO': 'riviera_pro', 'GHDL': 'ghdl', 'NVC': 'nvc'}
if simulator_name not in golden_dir_names:
    print("Please specify simulator as argument: MODELSIM, RIVIERA, GHDL or NVC")
    sys.exit(1)
num_golden_errors = verify_with_golden(os.path.join(script_dir, 'golden_hierarchical_alerts', golden_dir_names[simulator_name]), os.getcwd())

# Golden compare error
if num_golden_errors > 0:
    sys.exit(1)
# No tests run error
if num_passing_tests == 0:
    sys.exit(1)

sys.exit(num_failing_tests)
