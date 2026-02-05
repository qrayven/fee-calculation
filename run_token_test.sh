#!/bin/bash
# Convenience wrapper to run token fee test
cd "$(dirname "$0")"
./scripts/test_token_fees.sh "$@"
