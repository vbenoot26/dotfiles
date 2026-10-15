#!/usr/bin/env bash
#
# run-current-go-test.sh
# Runs the Go test function under the cursor in Helix.
# Usage: run-current-go-test.sh <file_path> <line_number>
#
# Expected to be called from Helix with:
#   :shell run-current-go-test.sh $HELIX_FILE $HELIX_LINE

set -e

FILE="$1"
LINE="$2"

# Validate inputs
if [[ -z "$FILE" || -z "$LINE" ]]; then
  echo "Usage: run-current-go-test.sh <file_path> <line_number>"
  exit 1
fi

if [[ ! -f "$FILE" ]]; then
  echo "Error: File not found: $FILE"
  exit 1
fi

# Read the file and search backward from the given line for a test function
# Pattern: func TestXxx(t *testing.T) or func TestXxx(t testing.T) etc
test_name=""

# Start from the given line and search backwards
for ((i = LINE; i >= 1; i--)); do
  line_content=$(sed -n "${i}p" "$FILE")
  
  # Match lines like: func TestXxx(
  if [[ $line_content =~ func[[:space:]]+([A-Z][a-zA-Z0-9_]*)\( ]]; then
    func_name="${BASH_REMATCH[1]}"
    # Verify it starts with "Test"
    if [[ $func_name =~ ^Test ]]; then
      test_name="$func_name"
      break
    fi
  fi
done

if [[ -z "$test_name" ]]; then
  echo "Error: Could not find a test function above line $LINE in $FILE"
  exit 1
fi

# Determine the directory to run the test from (go module root)
# For simplicity, use the directory containing the file
test_dir=$(dirname "$FILE")

# Run the test in wezterm
# Using 'wezterm cli spawn-pane' to open a new pane with the test output
cd "$test_dir" && wezterm cli spawn-pane -- bash -c "go test -run '^${test_name}\$' -v && read -p 'Press Enter to close...'"

echo "Running test: $test_name"
