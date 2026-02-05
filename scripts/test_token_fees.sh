#!/bin/bash
# Test fees for basic_token (fungible token)
# Usage: ./test_token_fees.sh

set -e

# Load shared library
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib_fees.sh"

# Configuration
MINT_AMOUNT=1000000000  # 1000 tokens with 6 decimals

main() {
    init_environment "Token"
    build_package
    
    # Step 2: Publish package (CREATE)
    publish_package "token_publish_output.json"
    
    local create_fees="$FEE_COMPUTATION,$FEE_STORAGE,$FEE_REBATE,$FEE_NET"
    
    echo "1. CREATE TOKEN (Package Publish)" >> "$OUTPUT_FILE"
    echo "   Package ID: $PACKAGE_ID" >> "$OUTPUT_FILE"
    print_fees "CREATE TOKEN (Publish)" "file"
    
    # Get TreasuryCap ID
    local treasury_cap_id
    treasury_cap_id=$(jq -r '.objectChanges[] | select(.objectType != null and (.objectType | contains("TreasuryCap"))) | .objectId' "$OUTPUT_DIR/token_publish_output.json" 2>/dev/null | head -1)
    echo "TreasuryCap ID: $treasury_cap_id"
    
    # Step 3: Mint tokens
    echo "========================================"
    echo "Step 3: Minting tokens..."
    echo "========================================"
    
    local coin_type="${PACKAGE_ID}::basic_token::BASIC_TOKEN"
    local mint_tokens=$((MINT_AMOUNT / 1000000))
    
    echo "Minting $MINT_AMOUNT base units ($mint_tokens tokens)"
    echo "Coin type: $coin_type"
    
    execute_move_call \
        "0x2::coin::mint_and_transfer<${coin_type}>" \
        "@${treasury_cap_id} ${MINT_AMOUNT} @${ACTIVE_ADDRESS}" \
        "token_mint_output.json"
    
    extract_fees_from_file "token_mint_output.json"
    local mint_fees="$FEE_COMPUTATION,$FEE_STORAGE,$FEE_REBATE,$FEE_NET"
    
    local minted_coin_id
    # Match "Coin<...BASIC_TOKEN>" to avoid matching TreasuryCap
    minted_coin_id=$(jq -r '.objectChanges[] | select(.objectType != null and (.objectType | contains("Coin<")) and (.objectType | contains("BASIC_TOKEN"))) | .objectId' "$OUTPUT_DIR/token_mint_output.json" 2>/dev/null | head -1)
    
    echo "2. MINT TOKEN" >> "$OUTPUT_FILE"
    echo "   Amount: $MINT_AMOUNT base units ($mint_tokens tokens with 6 decimals)" >> "$OUTPUT_FILE"
    echo "   Minted Coin ID: $minted_coin_id" >> "$OUTPUT_FILE"
    echo "   NOTE: Cost is the same whether you mint 1 or 1 trillion tokens!" >> "$OUTPUT_FILE"
    print_fees "MINT" "file"
    echo "Minted Coin ID: $minted_coin_id"
    
    # Step 4: Transfer tokens
    echo "========================================"
    echo "Step 4: Transferring tokens..."
    echo "========================================"
    
    transfer_object "$minted_coin_id" "$ACTIVE_ADDRESS" "token_transfer_output.json"
    extract_fees_from_file "token_transfer_output.json"
    
    local transfer_fees="$FEE_COMPUTATION,$FEE_STORAGE,$FEE_REBATE,$FEE_NET"
    
    echo "3. TRANSFER TOKEN" >> "$OUTPUT_FILE"
    echo "   Amount: $MINT_AMOUNT base units ($mint_tokens tokens - entire coin)" >> "$OUTPUT_FILE"
    echo "   Recipient: $ACTIVE_ADDRESS" >> "$OUTPUT_FILE"
    echo "   NOTE: Cost is the same whether you transfer 1 or 1 trillion tokens!" >> "$OUTPUT_FILE"
    print_fees "TRANSFER" "file"
    
    # Summary
    print_summary \
        "CREATE (Publish)" "$create_fees" \
        "MINT" "$mint_fees" \
        "TRANSFER" "$transfer_fees"
    
    # Add token-specific notes
    echo "" >> "$OUTPUT_FILE"
    echo "========================================" >> "$OUTPUT_FILE"
    echo "IMPORTANT: TOKEN COST vs AMOUNT" >> "$OUTPUT_FILE"
    echo "========================================" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "The cost of MINT and TRANSFER does NOT depend on the number of tokens!" >> "$OUTPUT_FILE"
    echo "The amount is stored as a u64 integer (8 bytes) - same size for any value." >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "In this test: Minted and transferred $mint_tokens tokens" >> "$OUTPUT_FILE"
    
    print_done
}

main "$@"
