;; Decentralized Banking Smart Contract
;; A comprehensive blockchain-based banking system that provides secure account management,
;; transaction processing with daily limits, multi-tier security controls, and administrative
;; oversight capabilities for digital financial operations on the Stacks blockchain.

;; Error constants for validation and transaction failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-INVALID-TRANSACTION-AMOUNT (err u102))
(define-constant ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED (err u103))
(define-constant ERR-BANKING-SYSTEM-OFFLINE (err u104))
(define-constant ERR-CUSTOMER-ACCOUNT-NOT-EXISTS (err u106))
(define-constant ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS (err u107))
(define-constant ERR-SELF-TRANSFER-NOT-ALLOWED (err u108))
(define-constant ERR-TRANSACTION-FEE-TOO-HIGH (err u109))
(define-constant ERR-LIMIT-BELOW-MINIMUM-THRESHOLD (err u110))
(define-constant ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD (err u111))
(define-constant ERR-CUSTOMER-ACCOUNT-IS-LOCKED (err u112))
(define-constant ERR-INVALID-SECURITY-CODE (err u113))
(define-constant ERR-MAX-UNLOCK-ATTEMPTS-REACHED (err u114))
(define-constant ERR-SECURITY-ATTEMPT-LIMIT-OUT-OF-BOUNDS (err u116))
(define-constant ERR-ACCOUNT-FREEZE-ACTIVE (err u118))
(define-constant ERR-MAINTENANCE-MODE-ACTIVE (err u119))
(define-constant ERR-INVALID-SECURITY-LEVEL (err u120))

;; Contract ownership and system configuration
(define-constant deployer-address tx-sender)
(define-constant stx-micro-units u1000000)
(define-constant standard-transaction-fee stx-micro-units)
(define-constant default-daily-withdrawal-limit (* u1000 stx-micro-units))
(define-constant maximum-transaction-fee-allowed (* u10 stx-micro-units))
(define-constant minimum-withdrawal-limit-threshold stx-micro-units)
(define-constant maximum-withdrawal-limit-threshold (* u10000 stx-micro-units))
(define-constant blockchain-blocks-per-day u144)
(define-constant minimum-security-attempts-allowed u1)
(define-constant maximum-security-attempts-allowed u10)
(define-constant default-unlock-attempt-limit u3)
(define-constant minimum-deposit-requirement (* u1 stx-micro-units))
(define-constant minimum-withdrawal-requirement (* u1 stx-micro-units))
(define-constant minimum-transfer-requirement (* u1 stx-micro-units))
(define-constant maximum-single-transaction-limit (* u100000 stx-micro-units))
(define-constant empty-security-hash 0x0000000000000000000000000000000000000000000000000000000000000000)
(define-constant percentage-calculation-divisor u100)

;; System operational status variables
(define-data-var platform-operational-status bool true)
(define-data-var maintenance-mode-enabled bool false)
(define-data-var active-withdrawal-fee uint standard-transaction-fee)
(define-data-var active-daily-withdrawal-limit uint default-daily-withdrawal-limit)
(define-data-var cumulative-platform-deposits uint u0)
(define-data-var cumulative-platform-withdrawals uint u0)
(define-data-var cumulative-platform-transfers uint u0)
(define-data-var transaction-counter uint u0)
(define-data-var maximum-unlock-attempts uint default-unlock-attempt-limit)
(define-data-var registered-users-count uint u0)
(define-data-var active-accounts-count uint u0)
(define-data-var locked-accounts-count uint u0)
(define-data-var emergency-pause-active bool false)
(define-data-var required-minimum-balance uint u0)

;; User account balance storage
(define-map user-balances principal uint)

;; Daily withdrawal tracking by user and day
(define-map withdrawal-tracker-by-day 
  { account-holder: principal, day-block-index: uint } 
  uint)

;; User registration directory
(define-map registered-accounts principal bool)

;; Security settings for each user account
(define-map account-security-config principal { 
  is-locked: bool, 
  failed-attempts: uint, 
  password-hash: (buff 32), 
  security-level: uint, 
  last-access-block: uint, 
  registration-block: uint 
})

;; Transaction history ledger
(define-map transaction-ledger uint { 
  transaction-id: uint, 
  account-owner: principal, 
  transaction-type: (string-ascii 30), 
  transaction-amount: uint, 
  block-timestamp: uint, 
  block-height-recorded: uint, 
  processing-fee: uint, 
  destination-account: (optional principal), 
  transaction-status: (string-ascii 20) 
})

;; User activity and account metrics
(define-map account-activity-stats principal { 
  membership-tier: (string-ascii 20), 
  lifetime-deposits: uint, 
  lifetime-withdrawals: uint, 
  lifetime-transfers-sent: uint, 
  lifetime-transfers-received: uint, 
  account-creation-block: uint, 
  last-activity-block: uint, 
  kyc-verified: bool, 
  account-suspended: bool 
})

;; Calculate current day index from blockchain height
(define-private (calculate-current-day-index)
  (/ block-height blockchain-blocks-per-day))

;; Compute transaction fee as percentage of amount with upper limit
(define-private (compute-proportional-fee (transaction-amount uint))
  (let ((calculated-percentage-fee (/ (* transaction-amount percentage-calculation-divisor) u10000)))
    (if (> calculated-percentage-fee (var-get active-withdrawal-fee))
        (var-get active-withdrawal-fee)
        calculated-percentage-fee)))

;; Verify if account has security lock enabled
(define-private (check-account-lock-status (account principal))
  (match (map-get? account-security-config account)
    security-info (get is-locked security-info)
    false))

;; Verify if account is administratively suspended
(define-private (check-account-suspension-status (account principal))
  (match (map-get? account-activity-stats account)
    activity-info (get account-suspended activity-info)
    false))

;; Retrieve failed unlock attempt count
(define-private (retrieve-failed-attempts (account principal))
  (match (map-get? account-security-config account)
    security-info (get failed-attempts security-info)
    u0))

;; Check if user has registered account
(define-private (verify-account-registration (account principal))
  (default-to false (map-get? registered-accounts account)))

;; Get accumulated withdrawal amount for current day
(define-private (get-daily-withdrawal-amount (account principal))
  (default-to u0 (map-get? withdrawal-tracker-by-day 
    { account-holder: account, day-block-index: (calculate-current-day-index) })))

;; Update daily withdrawal tracking for user
(define-private (update-withdrawal-tracking (account principal) (withdrawal-amount uint))
  (let ((current-day-index (calculate-current-day-index))
        (existing-daily-total (get-daily-withdrawal-amount account)))
    (map-set withdrawal-tracker-by-day 
      { account-holder: account, day-block-index: current-day-index } 
      (+ existing-daily-total withdrawal-amount))))

;; Create transaction record in ledger
(define-private (record-transaction-entry 
  (account principal) 
  (operation-type (string-ascii 30)) 
  (amount uint) 
  (fee uint) 
  (recipient (optional principal)))
  (let ((new-transaction-id (+ (var-get transaction-counter) u1)))
    (map-set transaction-ledger new-transaction-id
      { 
        transaction-id: new-transaction-id, 
        account-owner: account, 
        transaction-type: operation-type, 
        transaction-amount: amount, 
        block-timestamp: block-height, 
        block-height-recorded: block-height, 
        processing-fee: fee, 
        destination-account: recipient, 
        transaction-status: "completed" 
      })
    (var-set transaction-counter new-transaction-id)
    new-transaction-id))

;; Update user's last activity timestamp
(define-private (refresh-activity-timestamp (account principal))
  (match (map-get? account-activity-stats account)
    current-stats 
      (map-set account-activity-stats account 
        (merge current-stats { last-activity-block: block-height }))
    false))

;; Validate transaction amount is within bounds
(define-private (validate-transaction-bounds (amount uint))
  (and (>= amount minimum-deposit-requirement) 
       (<= amount maximum-single-transaction-limit)))

;; Check if system is not in maintenance
(define-private (verify-system-availability)
  (not (var-get maintenance-mode-enabled)))

;; Register new user account in the banking platform
(define-public (register-customer-account)
  (begin
    (asserts! (var-get platform-operational-status) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (verify-system-availability) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (verify-account-registration tx-sender)) ERR-CUSTOMER-ACCOUNT-ALREADY-EXISTS)
    
    (map-set registered-accounts tx-sender true)
    (map-set user-balances tx-sender u0)
    (map-set account-security-config tx-sender { 
      is-locked: false, 
      failed-attempts: u0, 
      password-hash: empty-security-hash, 
      security-level: u1, 
      last-access-block: block-height, 
      registration-block: block-height 
    })
    (map-set account-activity-stats tx-sender { 
      membership-tier: "standard", 
      lifetime-deposits: u0, 
      lifetime-withdrawals: u0, 
      lifetime-transfers-sent: u0, 
      lifetime-transfers-received: u0, 
      account-creation-block: block-height, 
      last-activity-block: block-height, 
      kyc-verified: false, 
      account-suspended: false 
    })
    
    (var-set registered-users-count (+ (var-get registered-users-count) u1))
    (var-set active-accounts-count (+ (var-get active-accounts-count) u1))
    (record-transaction-entry tx-sender "account-creation" u0 u0 none)
    (ok true)))

;; Activate security protection with credential hash
(define-public (activate-security-protection 
  (credential-hash (buff 32)) 
  (protection-level uint))
  (begin
    (asserts! (verify-account-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-suspension-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (asserts! (not (is-eq credential-hash empty-security-hash)) ERR-INVALID-SECURITY-CODE)
    (asserts! (and (>= protection-level u1) (<= protection-level u5)) ERR-INVALID-SECURITY-LEVEL)
    
    (let ((existing-config (unwrap-panic (map-get? account-security-config tx-sender))))
      (map-set account-security-config tx-sender (merge existing-config { 
        is-locked: true, 
        failed-attempts: u0, 
        password-hash: credential-hash, 
        security-level: protection-level, 
        last-access-block: block-height 
      })))
    
    (var-set locked-accounts-count (+ (var-get locked-accounts-count) u1))
    (var-set active-accounts-count (- (var-get active-accounts-count) u1))
    (refresh-activity-timestamp tx-sender)
    (record-transaction-entry tx-sender "security-enabled" u0 u0 none)
    (ok true)))

;; Unlock secured account with valid credential
(define-public (verify-and-unlock-account (provided-hash (buff 32)))
  (begin
    (asserts! (verify-account-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (check-account-lock-status tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (check-account-suspension-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    
    (let ((existing-config (unwrap-panic (map-get? account-security-config tx-sender)))
          (stored-credential (get password-hash existing-config))
          (current-attempts (get failed-attempts existing-config))
          (allowed-attempts (var-get maximum-unlock-attempts)))
      
      (asserts! (< current-attempts allowed-attempts) ERR-MAX-UNLOCK-ATTEMPTS-REACHED)
      
      (if (is-eq provided-hash stored-credential)
        (begin
          (map-set account-security-config tx-sender (merge existing-config { 
            is-locked: false, 
            failed-attempts: u0, 
            password-hash: empty-security-hash, 
            last-access-block: block-height 
          }))
          (var-set locked-accounts-count (- (var-get locked-accounts-count) u1))
          (var-set active-accounts-count (+ (var-get active-accounts-count) u1))
          (refresh-activity-timestamp tx-sender)
          (record-transaction-entry tx-sender "account-unlocked" u0 u0 none)
          (ok true))
        (begin
          (map-set account-security-config tx-sender (merge existing-config { 
            failed-attempts: (+ current-attempts u1), 
            last-access-block: block-height 
          }))
          ERR-INVALID-SECURITY-CODE)))))

;; Add funds to user account balance
(define-public (add-funds-to-account (deposit-amount uint))
  (begin
    (asserts! (var-get platform-operational-status) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (verify-system-availability) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (var-get emergency-pause-active)) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (validate-transaction-bounds deposit-amount) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (verify-account-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-suspension-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    
    (let ((existing-balance (default-to u0 (map-get? user-balances tx-sender)))
          (existing-stats (unwrap-panic (map-get? account-activity-stats tx-sender))))
      (map-set user-balances tx-sender (+ existing-balance deposit-amount))
      (map-set account-activity-stats tx-sender (merge existing-stats { 
        lifetime-deposits: (+ (get lifetime-deposits existing-stats) deposit-amount), 
        last-activity-block: block-height 
      }))
      (var-set cumulative-platform-deposits (+ (var-get cumulative-platform-deposits) deposit-amount))
      (record-transaction-entry tx-sender "funds-deposited" deposit-amount u0 none)
      (ok deposit-amount))))

;; Remove funds from user account with processing fee
(define-public (remove-funds-from-account (withdrawal-amount uint))
  (begin
    (asserts! (var-get platform-operational-status) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (verify-system-availability) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (var-get emergency-pause-active)) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (validate-transaction-bounds withdrawal-amount) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (verify-account-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-suspension-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    
    (let ((existing-balance (default-to u0 (map-get? user-balances tx-sender)))
          (processing-fee (compute-proportional-fee withdrawal-amount))
          (total-amount-deducted (+ withdrawal-amount processing-fee))
          (daily-total (get-daily-withdrawal-amount tx-sender))
          (configured-daily-limit (var-get active-daily-withdrawal-limit))
          (existing-stats (unwrap-panic (map-get? account-activity-stats tx-sender))))
      
      (asserts! (>= existing-balance total-amount-deducted) ERR-INSUFFICIENT-FUNDS)
      (asserts! (<= (+ daily-total withdrawal-amount) configured-daily-limit) 
        ERR-DAILY-WITHDRAWAL-LIMIT-EXCEEDED)
      (asserts! (>= (- existing-balance total-amount-deducted) (var-get required-minimum-balance)) 
        ERR-INSUFFICIENT-FUNDS)
      
      (map-set user-balances tx-sender (- existing-balance total-amount-deducted))
      (update-withdrawal-tracking tx-sender withdrawal-amount)
      (map-set account-activity-stats tx-sender (merge existing-stats { 
        lifetime-withdrawals: (+ (get lifetime-withdrawals existing-stats) withdrawal-amount), 
        last-activity-block: block-height 
      }))
      
      (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
      (var-set cumulative-platform-withdrawals (+ (var-get cumulative-platform-withdrawals) withdrawal-amount))
      (record-transaction-entry tx-sender "funds-withdrawn" withdrawal-amount processing-fee none)
      (ok withdrawal-amount))))

;; Transfer funds between registered accounts
(define-public (send-funds-to-account (destination principal) (transfer-amount uint))
  (begin
    (asserts! (var-get platform-operational-status) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (verify-system-availability) ERR-MAINTENANCE-MODE-ACTIVE)
    (asserts! (not (var-get emergency-pause-active)) ERR-BANKING-SYSTEM-OFFLINE)
    (asserts! (validate-transaction-bounds transfer-amount) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (verify-account-registration tx-sender) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (verify-account-registration destination) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    (asserts! (not (is-eq tx-sender destination)) ERR-SELF-TRANSFER-NOT-ALLOWED)
    (asserts! (not (check-account-lock-status tx-sender)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-lock-status destination)) ERR-CUSTOMER-ACCOUNT-IS-LOCKED)
    (asserts! (not (check-account-suspension-status tx-sender)) ERR-ACCOUNT-FREEZE-ACTIVE)
    (asserts! (not (check-account-suspension-status destination)) ERR-ACCOUNT-FREEZE-ACTIVE)
    
    (let ((sender-current-balance (default-to u0 (map-get? user-balances tx-sender)))
          (recipient-current-balance (default-to u0 (map-get? user-balances destination)))
          (sender-stats (unwrap-panic (map-get? account-activity-stats tx-sender)))
          (recipient-stats (unwrap-panic (map-get? account-activity-stats destination))))
      
      (asserts! (>= sender-current-balance transfer-amount) ERR-INSUFFICIENT-FUNDS)
      (asserts! (>= (- sender-current-balance transfer-amount) (var-get required-minimum-balance)) 
        ERR-INSUFFICIENT-FUNDS)
      
      (map-set user-balances tx-sender (- sender-current-balance transfer-amount))
      (map-set user-balances destination (+ recipient-current-balance transfer-amount))
      (map-set account-activity-stats tx-sender (merge sender-stats { 
        lifetime-transfers-sent: (+ (get lifetime-transfers-sent sender-stats) transfer-amount), 
        last-activity-block: block-height 
      }))
      (map-set account-activity-stats destination (merge recipient-stats { 
        lifetime-transfers-received: (+ (get lifetime-transfers-received recipient-stats) transfer-amount), 
        last-activity-block: block-height 
      }))
      
      (var-set cumulative-platform-transfers (+ (var-get cumulative-platform-transfers) transfer-amount))
      (record-transaction-entry tx-sender "funds-sent" transfer-amount u0 (some destination))
      (record-transaction-entry destination "funds-received" transfer-amount u0 (some tx-sender))
      (ok transfer-amount))))

;; Toggle platform operational status
(define-public (modify-platform-status (new-status bool))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (var-set platform-operational-status new-status)
    (record-transaction-entry deployer-address "system-status-updated" (if new-status u1 u0) u0 none)
    (ok new-status)))

;; Enable or disable maintenance mode
(define-public (modify-maintenance-mode (enabled bool))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (var-set maintenance-mode-enabled enabled)
    (record-transaction-entry deployer-address "maintenance-mode-updated" (if enabled u1 u0) u0 none)
    (ok enabled)))

;; Configure withdrawal processing fee
(define-public (configure-withdrawal-fee (updated-fee uint))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= updated-fee maximum-transaction-fee-allowed) ERR-TRANSACTION-FEE-TOO-HIGH)
    (var-set active-withdrawal-fee updated-fee)
    (record-transaction-entry deployer-address "withdrawal-fee-updated" updated-fee u0 none)
    (ok updated-fee)))

;; Configure daily withdrawal limit
(define-public (configure-daily-limit (updated-limit uint))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (>= updated-limit minimum-withdrawal-limit-threshold) ERR-LIMIT-BELOW-MINIMUM-THRESHOLD)
    (asserts! (<= updated-limit maximum-withdrawal-limit-threshold) ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD)
    (var-set active-daily-withdrawal-limit updated-limit)
    (record-transaction-entry deployer-address "daily-limit-updated" updated-limit u0 none)
    (ok updated-limit)))

;; Administrative account unlock override
(define-public (force-unlock-user-account (locked-account principal))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-account-registration locked-account) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    
    (let ((existing-config (unwrap-panic (map-get? account-security-config locked-account))))
      (map-set account-security-config locked-account (merge existing-config { 
        is-locked: false, 
        failed-attempts: u0, 
        password-hash: empty-security-hash, 
        last-access-block: block-height 
      })))
    
    (if (check-account-lock-status locked-account)
        (begin
          (var-set locked-accounts-count (- (var-get locked-accounts-count) u1))
          (var-set active-accounts-count (+ (var-get active-accounts-count) u1)))
        true)
    
    (record-transaction-entry locked-account "admin-emergency-unlock" u0 u0 none)
    (ok true)))

;; Configure maximum unlock attempt limit
(define-public (configure-unlock-attempt-limit (updated-limit uint))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (>= updated-limit minimum-security-attempts-allowed) 
                   (<= updated-limit maximum-security-attempts-allowed)) 
      ERR-SECURITY-ATTEMPT-LIMIT-OUT-OF-BOUNDS)
    (var-set maximum-unlock-attempts updated-limit)
    (record-transaction-entry deployer-address "unlock-limit-updated" updated-limit u0 none)
    (ok updated-limit)))

;; Emergency contract fund extraction
(define-public (extract-emergency-funds (extraction-amount uint))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> extraction-amount u0) ERR-INVALID-TRANSACTION-AMOUNT)
    (asserts! (<= extraction-amount (stx-get-balance (as-contract tx-sender))) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? extraction-amount tx-sender deployer-address)))
    (record-transaction-entry deployer-address "emergency-fund-recovery" extraction-amount u0 none)
    (ok extraction-amount)))

;; Suspend or reactivate user account
(define-public (modify-account-suspension-status (target-account principal) (should-suspend bool))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (verify-account-registration target-account) ERR-CUSTOMER-ACCOUNT-NOT-EXISTS)
    
    (let ((existing-stats (unwrap-panic (map-get? account-activity-stats target-account))))
      (map-set account-activity-stats target-account 
        (merge existing-stats { account-suspended: should-suspend })))
    
    (record-transaction-entry target-account 
      (if should-suspend "account-frozen" "account-unfrozen") u0 u0 none)
    (ok should-suspend)))

;; Configure minimum balance requirement
(define-public (configure-minimum-balance-requirement (updated-minimum uint))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= updated-minimum (* u100 stx-micro-units)) ERR-LIMIT-EXCEEDS-MAXIMUM-THRESHOLD)
    (var-set required-minimum-balance updated-minimum)
    (record-transaction-entry deployer-address "minimum-balance-updated" updated-minimum u0 none)
    (ok updated-minimum)))

;; Toggle emergency pause for all transactions
(define-public (toggle-emergency-pause (should-pause bool))
  (begin
    (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
    (var-set emergency-pause-active should-pause)
    (record-transaction-entry deployer-address "emergency-pause-toggled" 
      (if should-pause u1 u0) u0 none)
    (ok should-pause)))