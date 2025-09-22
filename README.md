# BTCOraclePool

BTCOraclePool is a cross-chain AMM (Automated Market Maker) liquidity pool with Bitcoin price oracle integration built on the Stacks blockchain. It enables decentralized trading between BTC and STX tokens while providing real-time Bitcoin price feeds through an authorized oracle system.

## Features

- **Automated Market Making**: Constant product formula (x * y = k) for efficient token swaps
- **Liquidity Provision**: Users can add/remove liquidity and earn fees from trades
- **Oracle Integration**: Real-time BTC price feeds with staleness protection
- **LP Token System**: Fungible tokens representing liquidity provider shares
- **Slippage Protection**: Minimum output guarantees for all operations
- **Fee System**: 0.3% trading fee distributed to liquidity providers
- **Access Control**: Owner-managed oracle authorization system

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v2
- **Epoch**: 2.5
- **Trading Fee**: 0.3% (30/10000)
- **Price Staleness Limit**: 144 blocks (~24 hours)
- **Minimum Liquidity**: 1,000 units

## Architecture

The contract implements a standard AMM design with the following core components:

- **Pool Reserves**: STX and BTC reserve tracking
- **LP Token**: Fungible token representing pool shares
- **Oracle System**: Authorized price feed mechanism
- **Fee Collection**: Automatic fee deduction from swaps

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) for Clarity smart contract development
- Node.js and npm for testing framework
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd BTCOraclePool
```

2. Install dependencies:
```bash
cd BTCOraclePool_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Generate test reports:
```bash
npm run test:report
```

## Usage Examples

### Pool Initialization

```clarity
;; Initialize pool with initial liquidity (owner only)
(contract-call? .BTCOraclePool initialize-pool u1000000 u100000)
```

### Adding Liquidity

```clarity
;; Add liquidity to the pool
(contract-call? .BTCOraclePool add-liquidity
  u500000    ;; STX amount
  u50000     ;; BTC amount
  u1000      ;; Minimum LP tokens expected
)
```

### Removing Liquidity

```clarity
;; Remove liquidity from the pool
(contract-call? .BTCOraclePool remove-liquidity
  u1000      ;; LP tokens to burn
  u400000    ;; Minimum STX expected
  u40000     ;; Minimum BTC expected
)
```

### Token Swaps

```clarity
;; Swap STX for BTC
(contract-call? .BTCOraclePool swap-stx-for-btc
  u100000    ;; STX input amount
  u9500      ;; Minimum BTC output
)

;; Swap BTC for STX
(contract-call? .BTCOraclePool swap-btc-for-stx
  u10000     ;; BTC input amount
  u95000     ;; Minimum STX output
)
```

### Oracle Operations

```clarity
;; Authorize oracle (owner only)
(contract-call? .BTCOraclePool authorize-oracle 'SP1ABC...DEF)

;; Update BTC price (authorized oracle only)
(contract-call? .BTCOraclePool update-btc-price u5000000) ;; $50,000 in micro-units
```

## Contract Functions

### Public Functions

#### Pool Management
- `initialize-pool(initial-stx, initial-btc)` - Initialize pool with initial liquidity
- `add-liquidity(stx-amount, btc-amount, min-lp-tokens)` - Add liquidity to pool
- `remove-liquidity(lp-tokens, min-stx, min-btc)` - Remove liquidity from pool

#### Trading
- `swap-stx-for-btc(stx-in, min-btc-out)` - Swap STX for BTC
- `swap-btc-for-stx(btc-in, min-stx-out)` - Swap BTC for STX

#### Oracle Management
- `update-btc-price(new-price)` - Update BTC price (oracle only)
- `authorize-oracle(oracle)` - Authorize oracle address (owner only)
- `revoke-oracle(oracle)` - Revoke oracle authorization (owner only)

### Read-Only Functions

#### Pool Information
- `get-pool-reserves()` - Get current pool reserves and LP supply
- `get-user-lp-balance(user)` - Get user's LP token balance
- `get-btc-price()` - Get current BTC price and staleness status

#### Trading Calculations
- `get-stx-to-btc-output(stx-in)` - Calculate BTC output for STX input
- `get-btc-to-stx-output(btc-in)` - Calculate STX output for BTC input

#### Access Control
- `is-oracle-authorized(oracle)` - Check if address is authorized oracle

## Error Codes

| Code | Description |
|------|-------------|
| 100  | Owner only operation |
| 101  | Insufficient liquidity |
| 102  | Insufficient balance |
| 103  | Slippage exceeded |
| 104  | Invalid amount |
| 105  | Oracle not authorized |
| 106  | Price too stale |
| 107  | Pool already initialized |
| 108  | Pool not initialized |

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contracts
```

3. Test functions in the console environment

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments apply -n testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments apply -n mainnet
```

## Security Considerations

### Oracle Security
- Only authorized oracles can update BTC prices
- Price staleness protection prevents use of outdated data
- Owner can revoke oracle authorization if compromised

### Smart Contract Security
- Owner-only functions protected by caller verification
- Slippage protection on all trading operations
- Integer overflow protection through Clarity's type system
- Minimum liquidity requirements prevent certain attack vectors

### Recommendations
- Monitor oracle price feeds for accuracy
- Implement price deviation checks in client applications
- Use appropriate slippage tolerances for trading
- Regular security audits recommended for production deployment

## Testing

The project includes comprehensive unit tests using Vitest and Clarinet SDK:

```bash
# Run all tests
npm test

# Run tests with coverage and cost analysis
npm run test:report

# Watch mode for development
npm run test:watch
```

Test files are located in the `tests/` directory and cover:
- Pool initialization and liquidity operations
- Token swapping functionality
- Oracle price updates and authorization
- Error conditions and edge cases

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the ISC License.

## Support

For issues, questions, or contributions, please refer to the project's issue tracker or contact the development team.