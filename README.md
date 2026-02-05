# IOTA Fee Analysis Tools

Scripts to measure and compare transaction fees for fungible tokens and NFTs on the IOTA network.

## Prerequisites

- **IOTA CLI** installed and configured
- **jq** for JSON parsing
- **bc** for calculations
- Active IOTA wallet with gas tokens

```bash
# Check IOTA CLI
iota --version

# Check current environment
iota client active-env

# Get testnet tokens if needed
iota client faucet
```

## Quick Start

```bash
# Test token (fungible) fees
./run_token_test.sh

# Test NFT fees
./run_nft_test.sh

# Test NFT with custom name
./run_nft_test.sh "MyAwesomeNFT"
```

## Understanding IOTA Fees

Each transaction has four fee components:

| Component | Description |
|-----------|-------------|
| **Computation Cost** | CPU cycles to execute the transaction |
| **Storage Cost** | Cost to store new/modified objects on-chain |
| **Storage Rebate** | Refund when objects are deleted or ownership changes |
| **Non-refundable Fee** | Portion that cannot be rebated (usually 0) |

**Net Cost Formula:**

```code
NET COST = Computation + Storage - Rebate + Non-refundable
```

## Customization

### Token: Modify Mint Amount

Edit `scripts/test_token_fees.sh`:

```bash
MINT_AMOUNT=1000000000  # 1000 tokens with 6 decimals
```

### NFT: Custom Name

```bash
./run_nft_test.sh "A longer name costs more to store"
```

## Troubleshooting

| Issue | Solution |
|-------|----------|
| "Client/Server api version mismatch" | Normal warning, transactions still work |
| "No gas coins" | Run `iota client faucet` |
| Build dependency errors | Don't add Iota to Move.toml (auto-added) |
