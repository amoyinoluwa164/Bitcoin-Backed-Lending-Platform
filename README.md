# 🏦 Bitcoin-Backed Lending Platform

A decentralized lending platform built on Stacks that allows users to lock Bitcoin as collateral to borrow STX tokens with automated liquidation mechanisms.

## 🚀 Features

- 💰 **Collateralized Lending**: Lock BTC to borrow STX tokens
- 🔒 **Over-collateralization**: 150% collateral ratio requirement
- ⚡ **Automated Liquidation**: Loans liquidated when health ratio drops below 120%
- 📈 **Interest Accrual**: 5% annual interest rate on borrowed amounts
- 🎯 **Liquidation Rewards**: Liquidators earn 10% of collateral as reward
- 📊 **Health Monitoring**: Real-time loan health ratio tracking

## 📋 Contract Functions

### 🔧 Admin Functions
- `initialize-pool` - Add STX to lending pool (owner only)
- `update-prices` - Update BTC/STX price feeds (owner only)

### 💳 Borrower Functions
- `create-loan` - Create new collateralized loan
- `repay-loan` - Repay loan with accrued interest
- `add-collateral` - Add more BTC collateral to existing loan

### ⚖️ Liquidation Functions
- `liquidate-loan` - Liquidate undercollateralized loans
- `withdraw-liquidation-reward` - Claim liquidation rewards

### 📖 Read-Only Functions
- `get-loan` - Get loan details by ID
- `get-user-loans` - Get all loans for a user
- `get-loan-health` - Calculate loan health ratio
- `get-total-debt` - Get total debt including interest
- `get-platform-stats` - Get platform statistics
- `is-loan-liquidatable` - Check if loan can be liquidated
- `get-max-borrowable` - Calculate max STX borrowable for BTC amount

## 🎮 Usage Examples

### Creating a Loan
```clarity
;; Lock 1 BTC (100000000 satoshis) to borrow 300 STX
(contract-call? .bitcoin-lending create-loan u100000000 u300000000)
```

### Repaying a Loan
```clarity
;; Repay loan with ID 1
(contract-call? .bitcoin-lending repay-loan u1)
```

### Checking Loan Health
```clarity
;; Check health ratio for loan ID 1
(contract-call? .bitcoin-lending get-loan-health u1)
```

### Liquidating Unhealthy Loans
```clarity
;; Liquidate loan ID 1 if health ratio < 120%
(contract-call? .bitcoin-lending liquidate-loan u1)
```

## ⚙️ Configuration

- **Collateral Ratio**: 150% (borrowers must provide 1.5x collateral value)
- **Liquidation Threshold**: 120% (loans liquidated below this ratio)
- **Interest Rate**: 5% annually
- **Liquidation Reward**: 10% of collateral to liquidators

## 🔐 Security Features

- Over-collateralization requirements
- Automated liquidation protection
- Owner-only price feed updates
- User authorization checks
- Comprehensive error handling

## 📊 Monitoring

The platform provides real-time monitoring of:
- Individual loan health ratios
- Total platform statistics
- Liquidation opportunities
- Interest accrual calculations

## 🚨 Risk Management

- Loans are automatically liquidated when collateral value drops
- Liquidators are incentivized to maintain platform health
- Interest rates ensure platform sustainability
- Multiple safety checks prevent unauthorized actions

---

*Built with ❤️ on Stacks blockchain*
```

**Git Commit Message:**
```
feat: implement Bitcoin-backed lending platform with automated liquidation
```

**GitHub Pull Request Title:**
```
🏦 Add Bitcoin-Backed Lending Platform Smart Contract
```

**GitHub Pull Request Description:**
```
## 🏦 Bitcoin-Backed Lending Platform

This PR adds a comprehensive decentralized lending platform that enables Bitcoin-collateralized borrowing with automated risk management.

### ✨ What's Added

- **Smart Contract**: Complete Clarity implementation with 150+ lines
- **Collateralized Lending**: Users can lock BTC to borrow STX tokens
- **Automated Liquidation**: Loans automatically liquidated when undercollateralized
- **Interest System**: 5% annual interest rate with block-based calculations
- **Liquidation Rewards**: Incentiv
