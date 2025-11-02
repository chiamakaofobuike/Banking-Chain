# Decentralized Banking Smart Contract

A comprehensive blockchain-based banking system built on the Stacks blockchain that provides secure account management, transaction processing with daily limits, multi-tier security controls, and administrative oversight capabilities for digital financial operations.

## Overview

This smart contract implements a full-featured decentralized banking platform that allows users to:
- Register and manage banking accounts on the blockchain
- Deposit, withdraw, and transfer funds securely
- Set up multi-level security protections with password hashing
- Track transaction history and account activity
- Enforce daily withdrawal limits and transaction fees

## Key Features

### Account Management
- User registration system with unique account tracking
- Security lock mechanism with configurable protection levels (1-5)
- Failed attempt tracking with configurable maximum unlock attempts
- Account suspension capabilities for administrative control
- KYC verification status tracking

### Transaction Processing
- Deposit funds into user accounts
- Withdraw funds with proportional fee calculation
- Transfer funds between registered accounts
- Daily withdrawal limits to prevent abuse
- Minimum and maximum transaction bounds
- Transaction history ledger for all operations

### Security Features
- Password hash-based account locking
- Configurable unlock attempt limits (1-10 attempts)
- Security levels from 1 to 5
- Administrative emergency unlock capability
- Account freeze/suspension functionality
- Emergency pause for all platform operations

### Administrative Controls
- Platform operational status toggle
- Maintenance mode configuration
- Withdrawal fee adjustment
- Daily withdrawal limit configuration
- Minimum balance requirements
- Emergency fund extraction
- Unlock attempt limit configuration

## Constants and Configuration

### Transaction Limits
- Minimum deposit: 1 STX
- Minimum withdrawal: 1 STX
- Minimum transfer: 1 STX
- Maximum single transaction: 100,000 STX
- Default daily withdrawal limit: 1,000 STX
- Maximum transaction fee: 10 STX

### Security Settings
- Default unlock attempt limit: 3 attempts
- Minimum security attempts: 1
- Maximum security attempts: 10
- Security levels: 1-5

### System Configuration
- Blockchain blocks per day: 144 blocks
- Standard transaction fee: 1 STX
- Fee calculation: 1% of transaction amount (capped at withdrawal fee)

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (100): Caller lacks permission
- ERR-INSUFFICIENT-FUNDS (101): Account balance too low
- ERR-INVALID-TRANSACTION-AMOUNT (102): Amount outside valid range
- ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED (103): Daily limit reached
- ERR-BANKING-SYSTEM-OFFLINE (104): Platform not operational
- ERR-CUSTOMER-ACCOUNT-NOT-EXISTS (106): Account not registered
- ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS (107): Account already exists
- ERR-SELF-TRANSFER-NOT-ALLOWED (108): Cannot transfer to self
- ERR-TRANSACTION-FEE-TOO-HIGH (109): Fee exceeds maximum
- ERR-LIMIT-BELOW-MINIMUM-THRESHOLD (110): Limit too low
- ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD (111): Limit too high
- ERR-CUSTOMER-ACCOUNT-IS-LOCKED (112): Account security enabled
- ERR-INVALID-SECURITY-CODE (113): Wrong password hash
- ERR-MAX-UNLOCK-ATTEMPTS-REACHED (114): Too many failed attempts
- ERR-SECURITY-ATTEMPT-LIMIT-OUT-OF-BOUNDS (116): Invalid attempt limit
- ERR-ACCOUNT-FREEZE-ACTIVE (118): Account administratively suspended
- ERR-MAINTENANCE-MODE-ACTIVE (119): System in maintenance
- ERR-INVALID-SECURITY-LEVEL (120): Security level out of range

## Public Functions

### User Functions

#### register-customer-account
Creates a new user account in the banking system.

**Returns:** `(ok true)` on success

**Errors:**
- ERR-BANKING-SYSTEM-OFFLINE
- ERR-MAINTENANCE-MODE-ACTIVE
- ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS

#### activate-security-protection
Enables account security with password hash and protection level.

**Parameters:**
- `credential-hash` (buff 32): SHA-256 hash of the password
- `protection-level` (uint): Security level 1-5

**Returns:** `(ok true)` on success

**Errors:**
- ERR-CUSTOMER-ACCOUNT-NOT-EXISTS
- ERR-CUSTOMER-ACCOUNT-IS-LOCKED
- ERR-ACCOUNT-FREEZE-ACTIVE
- ERR-INVALID-SECURITY-CODE
- ERR-INVALID-SECURITY-LEVEL

#### verify-and-unlock-account
Unlocks a secured account with the correct password hash.

**Parameters:**
- `provided-hash` (buff 32): Password hash to verify

**Returns:** `(ok true)` on success

**Errors:**
- ERR-CUSTOMER-ACCOUNT-NOT-EXISTS
- ERR-UNAUTHORIZED-ACCESS
- ERR-ACCOUNT-FREEZE-ACTIVE
- ERR-MAX-UNLOCK-ATTEMPTS-REACHED
- ERR-INVALID-SECURITY-CODE

#### add-funds-to-account
Deposits STX tokens into the user's account.

**Parameters:**
- `deposit-amount` (uint): Amount in micro-STX to deposit

**Returns:** `(ok deposit-amount)` on success

**Errors:**
- ERR-BANKING-SYSTEM-OFFLINE
- ERR-MAINTENANCE-MODE-ACTIVE
- ERR-INVALID-TRANSACTION-AMOUNT
- ERR-CUSTOMER-ACCOUNT-NOT-EXISTS
- ERR-CUSTOMER-ACCOUNT-IS-LOCKED
- ERR-ACCOUNT-FREEZE-ACTIVE

#### remove-funds-from-account
Withdraws STX tokens from the user's account with fee deduction.

**Parameters:**
- `withdrawal-amount` (uint): Amount in micro-STX to withdraw

**Returns:** `(ok withdrawal-amount)` on success

**Errors:**
- ERR-BANKING-SYSTEM-OFFLINE
- ERR-MAINTENANCE-MODE-ACTIVE
- ERR-INVALID-TRANSACTION-AMOUNT
- ERR-CUSTOMER-ACCOUNT-NOT-EXISTS
- ERR-CUSTOMER-ACCOUNT-IS-LOCKED
- ERR-ACCOUNT-FREEZE-ACTIVE
- ERR-INSUFFICIENT-FUNDS
- ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED

#### send-funds-to-account
Transfers STX tokens between registered accounts.

**Parameters:**
- `destination` (principal): Recipient account address
- `transfer-amount` (uint): Amount in micro-STX to transfer

**Returns:** `(ok transfer-amount)` on success

**Errors:**
- ERR-BANKING-SYSTEM-OFFLINE
- ERR-MAINTENANCE-MODE-ACTIVE
- ERR-INVALID-TRANSACTION-AMOUNT
- ERR-CUSTOMER-ACCOUNT-NOT-EXISTS
- ERR-SELF-TRANSFER-NOT-ALLOWED
- ERR-CUSTOMER-ACCOUNT-IS-LOCKED
- ERR-ACCOUNT-FREEZE-ACTIVE
- ERR-INSUFFICIENT-FUNDS

### Administrative Functions

All administrative functions require the caller to be the contract deployer.

#### modify-platform-status
Toggles the platform operational status.

**Parameters:**
- `new-status` (bool): true to enable, false to disable

#### modify-maintenance-mode
Enables or disables maintenance mode.

**Parameters:**
- `enabled` (bool): true to enable maintenance mode

#### configure-withdrawal-fee
Sets the withdrawal processing fee.

**Parameters:**
- `updated-fee` (uint): New fee amount (max 10 STX)

#### configure-daily-limit
Sets the daily withdrawal limit.

**Parameters:**
- `updated-limit` (uint): New limit (1 STX to 10,000 STX)

#### force-unlock-user-account
Administratively unlocks a user account.

**Parameters:**
- `locked-account` (principal): Account to unlock

#### configure-unlock-attempt-limit
Sets maximum unlock attempts before lockout.

**Parameters:**
- `updated-limit` (uint): New limit (1-10 attempts)

#### extract-emergency-funds
Extracts funds from contract in emergency situations.

**Parameters:**
- `extraction-amount` (uint): Amount to extract

#### modify-account-suspension-status
Suspends or reactivates a user account.

**Parameters:**
- `target-account` (principal): Account to modify
- `should-suspend` (bool): true to suspend, false to reactivate

#### configure-minimum-balance-requirement
Sets minimum required balance for accounts.

**Parameters:**
- `updated-minimum` (uint): New minimum balance

#### toggle-emergency-pause
Activates emergency pause for all transactions.

**Parameters:**
- `should-pause` (bool): true to pause all operations

## Data Structures

### Account Security Config
Stores security settings for each account:
- `is-locked`: Whether account is security-locked
- `failed-attempts`: Number of failed unlock attempts
- `password-hash`: SHA-256 hash of password
- `security-level`: Protection level (1-5)
- `last-access-block`: Last access timestamp
- `registration-block`: Account creation timestamp

### Account Activity Stats
Tracks account usage and metrics:
- `membership-tier`: Account tier ("standard" by default)
- `lifetime-deposits`: Total deposited amount
- `lifetime-withdrawals`: Total withdrawn amount
- `lifetime-transfers-sent`: Total sent in transfers
- `lifetime-transfers-received`: Total received in transfers
- `account-creation-block`: Registration timestamp
- `last-activity-block`: Last activity timestamp
- `kyc-verified`: KYC verification status
- `account-suspended`: Administrative suspension status

### Transaction Ledger
Records all transaction details:
- `transaction-id`: Unique transaction identifier
- `account-owner`: Transaction initiator
- `transaction-type`: Type of operation
- `transaction-amount`: Amount involved
- `block-timestamp`: Block height when processed
- `block-height-recorded`: Recorded block height
- `processing-fee`: Fee charged
- `destination-account`: Recipient (for transfers)
- `transaction-status`: Status ("completed")

## Usage Examples

### Register an Account
```clarity
(contract-call? .banking-contract register-customer-account)
```

### Deposit Funds
```clarity
;; Deposit 100 STX
(contract-call? .banking-contract add-funds-to-account u100000000)
```

### Enable Security
```clarity
;; Lock account with password hash and security level 3
(contract-call? .banking-contract activate-security-protection 
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef 
  u3)
```

### Withdraw Funds
```clarity
;; Withdraw 50 STX (fee will be automatically deducted)
(contract-call? .banking-contract remove-funds-from-account u50000000)
```

### Transfer Funds
```clarity
;; Transfer 25 STX to another account
(contract-call? .banking-contract send-funds-to-account 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  u25000000)
```

## Security Considerations

1. **Password Hashing**: Always hash passwords before storing them on-chain
2. **Daily Limits**: Withdrawal limits reset every 144 blocks (approximately 24 hours)
3. **Failed Attempts**: After maximum failed attempts, only admin can unlock account
4. **Emergency Controls**: Admin can pause all operations in case of emergency
5. **Minimum Balance**: Configurable minimum balance prevents account drainage
6. **Transaction Bounds**: All transactions must fall within configured min/max limits

## Development and Deployment

### Prerequisites
- Clarity smart contract knowledge
- Stacks blockchain development environment
- Understanding of principal addresses and STX token handling

### Testing Recommendations
- Test all error conditions thoroughly
- Verify daily limit resets work correctly
- Test security lock/unlock mechanisms
- Validate admin controls are properly restricted
- Test emergency pause functionality
- Verify fee calculations are accurate

### Deployment Notes
- The deployer address becomes the admin with special privileges
- All configuration constants are set at deployment
- Platform starts in operational mode by default
- Initial withdrawal fee is 1 STX
- Initial daily limit is 1,000 STX