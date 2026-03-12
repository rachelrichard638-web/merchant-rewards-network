
## Overview

This smart contract system creates a decentralized loyalty network where:

- Local businesses register as merchants and issue custom reward tokens
- Customers earn tokens from purchases at any participating merchant
- Tokens are redeemable at any store in the network, not just where earned
- Merchants set their own redemption rates and reward multipliers
- Network governance ensures fair participation and dispute resolution
- Token pools track merchant contributions and liabilities

## Core Features

### Merchant Management
- Register new businesses with custom redemption rates
- Update merchant status (active/inactive/suspended)
- Track merchant token issuance and redemption history
- Set individual reward multipliers for promotions

### Token Operations
- Issue reward tokens to customers based on purchase amounts
- Redeem tokens at any participating merchant
- Transfer tokens between customers
- Burn tokens for special merchant promotions

### Network Governance
- Community-driven merchant approval process
- Dispute resolution mechanisms
- Network-wide parameter adjustments
- Merchant reputation tracking

### Analytics & Reporting
- Track total tokens in circulation per merchant
- Monitor redemption patterns across the network
- Calculate merchant contribution ratios
- Generate customer loyalty metrics

## Smart Contract Architecture

The system uses a single comprehensive contract that manages:

1. **Merchant Registry**: Stores merchant profiles, rates, and status
2. **Customer Balances**: Tracks token holdings per customer per merchant
3. **Network Metrics**: Maintains system-wide statistics and limits
4. **Transaction History**: Records issuance and redemption events
5. **Governance Rules**: Enforces network policies and parameters

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts
- Local development environment setup

### Installation

```bash
# Clone the project
cd merchant-rewards-network

# Check contract syntax
clarinet check

# Run test suite
npm test
```

## Usage Examples

### Register a Merchant
```clarity
(contract-call? .merchant-rewards register-merchant 
  u100 ;; redemption rate (100 = 1:1 ratio)
  "Local Coffee Shop")
```

### Issue Reward Tokens
```clarity
(contract-call? .merchant-rewards issue-tokens
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 ;; customer
  u5000) ;; token amount
```

### Redeem Tokens
```clarity
(contract-call? .merchant-rewards redeem-tokens
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE ;; merchant to redeem at
  u2500) ;; token amount to redeem
```

## Configuration

Key parameters in `Clarinet.toml`:
- Network token cap
- Minimum redemption amount
- Merchant registration fee
- Token expiration period

## Security Considerations

- Merchants cannot issue tokens without proper registration
- Redemption limits prevent token flooding
- Network administrators can suspend fraudulent merchants
- All transactions are immutably recorded on-chain

## License

MIT License - Built for community use and adoption
