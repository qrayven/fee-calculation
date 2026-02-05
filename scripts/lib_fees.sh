#!/bin/bash
# Shared library for IOTA fee analysis scripts

# Colors for output (optional, can be disabled)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

#######################################
# Initialize environment and check prerequisites
# Arguments:
#   $1 - Report title (e.g., "Token" or "NFT")
# Outputs:
#   Sets global variables: ACTIVE_ENV, ACTIVE_ADDRESS, SCRIPT_DIR, PACKAGE_DIR, OUTPUT_FILE
#######################################
init_environment() {
    local report_type="$1"

    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[1]}")" && pwd)"
    PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
    PACKAGE_DIR="$PROJECT_DIR/tokens"
    OUTPUT_DIR="$PROJECT_DIR/output"
    OUTPUT_FILE="$OUTPUT_DIR/${report_type,,}_fee_report.txt"

    # Ensure output directory exists
    mkdir -p "$OUTPUT_DIR"

    echo "========================================"
    echo "IOTA Basic $report_type Fee Analysis"
    echo "========================================"
    echo ""

    # Check iota CLI
    if ! command -v iota &> /dev/null; then
        echo "Error: iota CLI not found. Please install it first."
        exit 1
    fi

    # Get environment info
    echo "Checking IOTA client configuration..."
    ACTIVE_ENV=$(iota client active-env)
    ACTIVE_ADDRESS=$(iota client active-address)
    echo "Active environment: $ACTIVE_ENV"
    echo "Active address: $ACTIVE_ADDRESS"
    echo ""

    # Check gas
    echo "Checking gas balance..."
    iota client gas
    echo ""

    # Initialize report file
    echo "IOTA Basic $report_type Fee Report" > "$OUTPUT_FILE"
    echo "Generated: $(date +"%Y-%m-%d %H:%M:%S")" >> "$OUTPUT_FILE"
    echo "Environment: $ACTIVE_ENV" >> "$OUTPUT_FILE"
    echo "Address: $ACTIVE_ADDRESS" >> "$OUTPUT_FILE"
    echo "========================================" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
}

#######################################
# Build the Move package
#######################################
build_package() {
    echo "========================================"
    echo "Step 1: Building the package..."
    echo "========================================"
    cd "$PACKAGE_DIR"
    iota move build
    echo ""
}

#######################################
# Extract JSON from CLI output (skip warnings)
# Arguments:
#   $1 - Raw CLI output
# Outputs:
#   JSON portion of the output
#######################################
extract_json() {
    echo "$1" | grep -A 9999 '^{' | head -n -0
}

#######################################
# Extract gas fees from transaction output
# Arguments:
#   $1 - JSON transaction output
# Outputs:
#   Sets global variables: FEE_COMPUTATION, FEE_STORAGE, FEE_REBATE, FEE_NON_REFUNDABLE, FEE_NET
#######################################
extract_fees() {
    local json_output="$1"
    local gas_used

    gas_used=$(echo "$json_output" | jq -r '.effects.gasUsed' 2>/dev/null || echo "")

    FEE_COMPUTATION=$(echo "$gas_used" | jq -r '.computationCost' 2>/dev/null || echo "0")
    FEE_STORAGE=$(echo "$gas_used" | jq -r '.storageCost' 2>/dev/null || echo "0")
    FEE_REBATE=$(echo "$gas_used" | jq -r '.storageRebate' 2>/dev/null || echo "0")
    FEE_NON_REFUNDABLE=$(echo "$gas_used" | jq -r '.nonRefundableStorageFee' 2>/dev/null || echo "0")

    FEE_NET=$((FEE_COMPUTATION + FEE_STORAGE - FEE_REBATE + FEE_NON_REFUNDABLE))
}

#######################################
# Convert NANOS to IOTA string
# Arguments:
#   $1 - Amount in NANOS
#######################################
nanos_to_iota() {
    echo "scale=6; $1 / 1000000000" | bc
}

#######################################
# Print fee breakdown to console and optionally to file
# Arguments:
#   $1 - Operation name
#   $2 - (optional) "file" to also write to OUTPUT_FILE
#######################################
print_fees() {
    local operation="$1"
    local to_file="$2"
    local iota_value

    iota_value=$(nanos_to_iota "$FEE_NET")

    echo ""
    echo "$operation Fees:"
    echo "  Computation Cost: $FEE_COMPUTATION"
    echo "  Storage Cost: $FEE_STORAGE"
    echo "  Storage Rebate: -$FEE_REBATE"
    echo "  Non-refundable Fee: $FEE_NON_REFUNDABLE"
    echo "  ----------------------------------------"
    echo "  NET COST: $FEE_NET NANOS ($iota_value IOTA)"
    echo ""

    if [ "$to_file" == "file" ]; then
        echo "   Computation Cost:    $FEE_COMPUTATION NANOS" >> "$OUTPUT_FILE"
        echo "   Storage Cost:      + $FEE_STORAGE NANOS" >> "$OUTPUT_FILE"
        echo "   Storage Rebate:    - $FEE_REBATE NANOS" >> "$OUTPUT_FILE"
        echo "   Non-refundable:    + $FEE_NON_REFUNDABLE NANOS" >> "$OUTPUT_FILE"
        echo "   ----------------------------------------" >> "$OUTPUT_FILE"
        echo "   NET COST:          = $FEE_NET NANOS ($iota_value IOTA)" >> "$OUTPUT_FILE"
        echo "" >> "$OUTPUT_FILE"
    fi
}

#######################################
# Publish package and extract info
# Arguments:
#   $1 - JSON output filename
# Outputs:
#   Sets PACKAGE_ID and fee variables
#   Saves JSON to specified file
#######################################
publish_package() {
    local json_file="$1"
    local publish_raw publish_output

    echo "========================================"
    echo "Step 2: Publishing package..."
    echo "========================================"

    publish_raw=$(iota client publish --gas-budget 100000000 --json 2>&1)
    publish_output=$(extract_json "$publish_raw")
    echo "$publish_output" > "$OUTPUT_DIR/$json_file"

    PACKAGE_ID=$(echo "$publish_output" | jq -r '.objectChanges[] | select(.type == "published") | .packageId' 2>/dev/null || echo "")

    if [ -z "$PACKAGE_ID" ] || [ "$PACKAGE_ID" == "null" ]; then
        echo "Error: Failed to get package ID"
        echo "Raw output: $publish_output"
        exit 1
    fi

    echo "Package ID: $PACKAGE_ID"
    extract_fees "$publish_output"
}

#######################################
# Execute a PTB move call and save output
# Arguments:
#   $1 - Move call string (e.g., "pkg::module::function")
#   $2 - Additional arguments for the move call
#   $3 - JSON output filename
# Note: Call extract_fees_from_file() after to get fee variables
#######################################
execute_move_call() {
    local move_call="$1"
    local args="$2"
    local json_file="$3"
    local raw_output json_output

    raw_output=$(iota client ptb \
        --gas-budget 100000000 \
        --move-call "$move_call" $args \
        --json 2>&1)

    json_output=$(extract_json "$raw_output")
    echo "$json_output" > "$OUTPUT_DIR/$json_file"
}

#######################################
# Extract fees from a saved JSON file
# Arguments:
#   $1 - JSON filename (relative to OUTPUT_DIR)
# Outputs:
#   Sets FEE_* variables
#######################################
extract_fees_from_file() {
    local json_file="$1"
    local json_output
    json_output=$(cat "$OUTPUT_DIR/$json_file")
    extract_fees "$json_output"
}

#######################################
# Transfer an object and save output
# Arguments:
#   $1 - Object ID to transfer
#   $2 - Recipient address
#   $3 - JSON output filename
# Note: Call extract_fees_from_file() after to get fee variables
#######################################
transfer_object() {
    local object_id="$1"
    local recipient="$2"
    local json_file="$3"
    local raw_output json_output

    echo "Object ID: $object_id"
    echo "Recipient: $recipient"

    raw_output=$(iota client transfer \
        --to "$recipient" \
        --object-id "$object_id" \
        --gas-budget 100000000 \
        --json 2>&1)

    json_output=$(extract_json "$raw_output")
    echo "$json_output" > "$OUTPUT_DIR/$json_file"
}

#######################################
# Print final summary table
# Arguments:
#   $1 - Operation 1 name
#   $2 - Operation 1 fees (comp,storage,rebate,net)
#   $3 - Operation 2 name
#   $4 - Operation 2 fees
#   $5 - Operation 3 name
#   $6 - Operation 3 fees
#######################################
print_summary() {
    local op1_name="$1" op1_fees="$2"
    local op2_name="$3" op2_fees="$4"
    local op3_name="$5" op3_fees="$6"

    # Parse fees (format: "computation,storage,rebate,net")
    IFS=',' read -r op1_comp op1_stor op1_reb op1_net <<< "$op1_fees"
    IFS=',' read -r op2_comp op2_stor op2_reb op2_net <<< "$op2_fees"
    IFS=',' read -r op3_comp op3_stor op3_reb op3_net <<< "$op3_fees"

    local total_net=$((op1_net + op2_net + op3_net))

    local op1_iota=$(nanos_to_iota "$op1_net")
    local op2_iota=$(nanos_to_iota "$op2_net")
    local op3_iota=$(nanos_to_iota "$op3_net")
    local total_iota=$(nanos_to_iota "$total_net")

    echo "========================================"
    echo "FEE SUMMARY (all values in NANOS)"
    echo "========================================"
    echo ""
    echo "Formula: NET COST = Computation + Storage - Rebate + Non-refundable"
    echo ""
    echo "Operation        | Computation | Storage    | Rebate     | NET COST    | IOTA"
    echo "-----------------|-------------|------------|------------|-------------|--------"
    printf "%-16s | %-11s | %-10s | %-10s | %-11s | %s\n" "$op1_name" "$op1_comp" "$op1_stor" "$op1_reb" "$op1_net" "$op1_iota"
    printf "%-16s | %-11s | %-10s | %-10s | %-11s | %s\n" "$op2_name" "$op2_comp" "$op2_stor" "$op2_reb" "$op2_net" "$op2_iota"
    printf "%-16s | %-11s | %-10s | %-10s | %-11s | %s\n" "$op3_name" "$op3_comp" "$op3_stor" "$op3_reb" "$op3_net" "$op3_iota"
    echo "-----------------|-------------|------------|------------|-------------|--------"
    printf "%-16s |             |            |            | %-11s | %s\n" "TOTAL" "$total_net" "$total_iota"
    echo ""

    # Write to file
    echo "========================================" >> "$OUTPUT_FILE"
    echo "FEE SUMMARY" >> "$OUTPUT_FILE"
    echo "========================================" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "Formula: NET COST = Computation + Storage - Rebate + Non-refundable" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "Operation        | Computation | Storage    | Rebate     | NET COST    | IOTA" >> "$OUTPUT_FILE"
    echo "-----------------|-------------|------------|------------|-------------|--------" >> "$OUTPUT_FILE"
    printf "%-16s | %-11s | %-10s | %-10s | %-11s | %s\n" "$op1_name" "$op1_comp" "$op1_stor" "$op1_reb" "$op1_net" "$op1_iota" >> "$OUTPUT_FILE"
    printf "%-16s | %-11s | %-10s | %-10s | %-11s | %s\n" "$op2_name" "$op2_comp" "$op2_stor" "$op2_reb" "$op2_net" "$op2_iota" >> "$OUTPUT_FILE"
    printf "%-16s | %-11s | %-10s | %-10s | %-11s | %s\n" "$op3_name" "$op3_comp" "$op3_stor" "$op3_reb" "$op3_net" "$op3_iota" >> "$OUTPUT_FILE"
    echo "-----------------|-------------|------------|------------|-------------|--------" >> "$OUTPUT_FILE"
    printf "%-16s |             |            |            | %-11s | %s\n" "TOTAL" "$total_net" "$total_iota" >> "$OUTPUT_FILE"
}

#######################################
# Get object ID from transaction output by type pattern
# Arguments:
#   $1 - JSON output
#   $2 - Type pattern to match (e.g., "TreasuryCap", "BASIC_NFT")
#######################################
get_created_object_id() {
    local json_output="$1"
    local type_pattern="$2"

    echo "$json_output" | jq -r ".objectChanges[] | select(.objectType != null and (.objectType | contains(\"$type_pattern\"))) | .objectId" 2>/dev/null | head -1
}

#######################################
# Print completion message
#######################################
print_done() {
    echo "Full report saved to: $OUTPUT_FILE"
    echo ""
    echo "Done!"
}
