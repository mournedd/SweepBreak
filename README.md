# SweepBreak

![SweepBreak Logo](https://img.shields.io/github/license/SweepBreak/sweepbreak)

**[ BSC / EIP-7702 Rescue ]**

A comprehensive multi-chain token operations tool that enables safe, gas-sponsored token recovery from compromised EOAs using EIP-7702 delegation.

## Features

- **EIP-7702 Type 0x04 Delegation** - Rescue tokens from compromised EOAs by delegating to a rescue contract
- **Sponsored Gas Recovery** - Gas costs covered by sponsors with credit system
- **BEP20 Batch Extraction** - Automatically rescue all non-zero BEP20 balances in one transaction
- **Claim + Transfer** - Secure claim operations with EIP-7702 signature validation
- **Delegation Revocation** - Reclaim control after rescue is complete

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        SweepBreak TUI                          │
│                  (Rust + Ratatui + Tokio)                      │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                  Solidity Smart Contracts                      │
│  ┌─────────────────┐  ┌──────────────────┐  ┌────────────────┐ │
│  │ RescueContract  │  │ EIP7702Delegate  │  │ GasStation     │ │
│  │ - Batch Rescue  │  │ - ECDSA Fallback │  │ - Credits      │ │
│  │ - Claim Manager │  │ - ERC-1271       │  │ - Sponsor Pool │ │
│  │ - Sponsor Pool  │  │ - Signature      │  │ - Withdrawals  │ │
│  └─────────────────┘  └──────────────────┘  └────────────────┘ │
│                                                                   │
│  ┌─────────────────┐  ┌──────────────────┐  ┌────────────────┐ │
│  │ TokenVault      │  │ ClaimEscrow      │  │ Liquidity      │ │
│  │ - Secure Vault  │  │ - Time-locked    │  │ - LP Rescue    │ │
│  │ - Access Control│  │ - Cancellation   │  │                │ │
│  └─────────────────┘  └──────────────────┘  └────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    EVM Networks                                 │
│         BSC (56/97) | Ethereum (1) | Polygon (137)            │
│         Arbitrum (42161) | Optimism (10)                      │
└─────────────────────────────────────────────────────────────────┘
```

## Prerequisites

- **Rust**: 1.75+ (for TUI)
- **Foundry**: Latest (for Solidity)
- **Node.js**: 18+ (optional, for tooling)

## Installation

### From Source

```bash
# Build TUI
cd token-tui
cargo build --release

# Build contracts
cd ../rescue-contract
forge install foundry-rs/forge-std --no-commit
forge build
```

### Quick Build

```bash
# TUI
cargo build --release

# Contracts
forge build
```

## Configuration

Create a `.env` file with:

```bash
# RPC Endpoints
BSC_RPC_URL=https://bscrpc.com
ETH_RPC_URL=https://eth.llamarpc.com
POLYGON_RPC_URL=https://polygon.llamarpc.com

# Compromised Wallet (for testing)
PRIVATE_KEY_COMPROMISED=0x...

# Sponsor Wallet
PRIVATE_KEY_SPONSOR=0x...

# Deployed Contract
RESCUE_CONTRACT_ADDRESS=0x...

# Safe Recipient
SAFE_RECIPIENT_ADDRESS=0x...
```

## Usage

### Command Line Interface

```bash
# View help
./target/release/sweepbreak --help

# Connect to BSC
./target/release/sweepbreak --network bsc

# Connect to Ethereum
./target/release/sweepbreak --network ethereum

# With verbose logging
./target/release/sweepbreak --verbose
```

### Keybindings

- **Arrow Keys / HJKL** - Navigate menu
- **Enter** - Confirm action
- **Q** - Quit
- **H** - Help

## Contract Deployment

### BSC Testnet (ChainId: 97)

```bash
# Deploy with Foundry
forge create src/RescueContract.sol:RescueContract \
  --rpc-url $BSC_RPC_URL \
  --private-key $PRIVATE_KEY_SPONSOR \
  --constructor-args \
    $OWNING_ADDRESS \
    $SPONSOR_ADDRESS \
    100000000000 \
    1000000000000000000 \
    1000000000000000000000 \
  --verify \
  --etherscan-api-key $ETHERSCAN_API_KEY
```

### BSC Mainnet (ChainId: 56)

Same command, use mainnet RPC URL and proper gas settings.

## Security Disclaimer

**USE WITH CAUTION**

This software is provided "as is" without warranty of any kind. While we've implemented security best practices:

- Always audit smart contracts before use
- Test extensively on testnets first
- Use separate sponsor and owner addresses
- Never commit private keys to version control
- Review delegation targets carefully

The authors assume no liability for lost funds.

## License

MIT License - see [LICENSE](LICENSE) file for details.

## Acknowledgments

- EIP-7702 Design by [Vitalik Buterin](https://vitalik.ca/)
- Inspired by real-world token recovery scenarios

## Support

For issues and questions, please open a GitHub issue.

---

*Built with ❤️ for the Web3 ecosystem*
