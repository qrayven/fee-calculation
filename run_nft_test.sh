#!/bin/bash
# Convenience wrapper to run NFT fee test
cd "$(dirname "$0")"
./scripts/test_nft_fees.sh "$@"
