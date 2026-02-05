#!/bin/bash
# Test fees for basic_nft (non-fungible token)
# Usage: ./test_nft_fees.sh [nft_name]

set -e

# Load shared library
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib_fees.sh"

# Configuration - can be overridden via command line
NFT_NAME="${1:-TestNFT_$(date +%s)}"

main() {
    init_environment "NFT"
    build_package

    # Step 2: Publish package (CREATE)
    publish_package "nft_publish_output.json"

    local create_fees="$FEE_COMPUTATION,$FEE_STORAGE,$FEE_REBATE,$FEE_NET"

    echo "1. CREATE NFT CONTRACT (Package Publish)" >> "$OUTPUT_FILE"
    echo "   Package ID: $PACKAGE_ID" >> "$OUTPUT_FILE"
    print_fees "CREATE NFT CONTRACT (Publish)" "file"

    # Step 3: Mint NFT
    echo "========================================"
    echo "Step 3: Minting NFT..."
    echo "========================================"
    echo "NFT Name: $NFT_NAME (${#NFT_NAME} characters)"

    execute_move_call \
        "${PACKAGE_ID}::basic_nft::mint_to_sender" \
        "\"$NFT_NAME\"" \
        "nft_mint_output.json"

    extract_fees_from_file "nft_mint_output.json"
    local mint_fees="$FEE_COMPUTATION,$FEE_STORAGE,$FEE_REBATE,$FEE_NET"

    local minted_nft_id
    minted_nft_id=$(jq -r '.objectChanges[] | select(.objectType != null and (.objectType | contains("BASIC_NFT"))) | .objectId' "$OUTPUT_DIR/nft_mint_output.json" 2>/dev/null | head -1)

    echo "2. MINT NFT" >> "$OUTPUT_FILE"
    echo "   NFT Name: $NFT_NAME (${#NFT_NAME} characters)" >> "$OUTPUT_FILE"
    echo "   Minted NFT ID: $minted_nft_id" >> "$OUTPUT_FILE"
    echo "   NOTE: Cost varies based on data stored in NFT (name length, etc.)" >> "$OUTPUT_FILE"
    print_fees "MINT NFT" "file"
    echo "Minted NFT ID: $minted_nft_id"

    # Step 4: Transfer NFT
    echo "========================================"
    echo "Step 4: Transferring NFT..."
    echo "========================================"

    transfer_object "$minted_nft_id" "$ACTIVE_ADDRESS" "nft_transfer_output.json"
    extract_fees_from_file "nft_transfer_output.json"

    local transfer_fees="$FEE_COMPUTATION,$FEE_STORAGE,$FEE_REBATE,$FEE_NET"

    echo "3. TRANSFER NFT" >> "$OUTPUT_FILE"
    echo "   NFT ID: $minted_nft_id" >> "$OUTPUT_FILE"
    echo "   Recipient: $ACTIVE_ADDRESS" >> "$OUTPUT_FILE"
    echo "   NOTE: Cost is the same regardless of NFT 'value'" >> "$OUTPUT_FILE"
    print_fees "TRANSFER NFT" "file"

    # Summary
    print_summary \
        "CREATE (Publish)" "$create_fees" \
        "MINT NFT" "$mint_fees" \
        "TRANSFER NFT" "$transfer_fees"

    # Add NFT-specific notes
    echo "" >> "$OUTPUT_FILE"
    echo "========================================" >> "$OUTPUT_FILE"
    echo "NFT vs TOKEN: KEY DIFFERENCES" >> "$OUTPUT_FILE"
    echo "========================================" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "NFT MINT cost depends on the DATA stored:" >> "$OUTPUT_FILE"
    echo "  - Name/description length affects storage cost" >> "$OUTPUT_FILE"
    echo "  - Additional fields (image URL, attributes) add more cost" >> "$OUTPUT_FILE"
    echo "  - Each NFT is a unique object" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "TOKEN MINT cost is FIXED regardless of amount:" >> "$OUTPUT_FILE"
    echo "  - Amount is just a u64 integer (8 bytes)" >> "$OUTPUT_FILE"
    echo "  - Minting 1 token costs same as 1 trillion tokens" >> "$OUTPUT_FILE"
    echo "" >> "$OUTPUT_FILE"
    echo "In this test: NFT Name = '$NFT_NAME' (${#NFT_NAME} characters)" >> "$OUTPUT_FILE"

    print_done
}

main "$@"
