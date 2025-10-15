(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u101))
(define-constant ERR_LOAN_NOT_FOUND (err u102))
(define-constant ERR_LOAN_ALREADY_EXISTS (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_LIQUIDATION_NOT_ALLOWED (err u105))
(define-constant ERR_LOAN_ALREADY_REPAID (err u106))
(define-constant ERR_INVALID_AMOUNT (err u107))

(define-constant COLLATERAL_RATIO u150)
(define-constant LIQUIDATION_THRESHOLD u120)
(define-constant INTEREST_RATE u5)
(define-constant BLOCKS_PER_YEAR u52560)

(define-data-var loan-id-counter uint u0)
(define-data-var btc-price uint u50000)
(define-data-var stx-price uint u100)
(define-data-var total-stx-pool uint u0)

(define-constant COMMITMENT_BLOCKS u3)
(define-constant ERR_COMMITMENT_REQUIRED (err u200))
(define-constant ERR_COMMITMENT_NOT_READY (err u201))
(define-constant ERR_COMMITMENT_EXPIRED (err u202))

(define-map loans
  uint
  {
    borrower: principal,
    btc-collateral: uint,
    stx-borrowed: uint,
    interest-rate: uint,
    creation-block: uint,
    last-update-block: uint,
    is-active: bool
  }
)

(define-map user-loans principal (list 10 uint))

(define-map liquidators principal uint)

(define-public (initialize-pool (initial-stx uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (try! (stx-transfer? initial-stx tx-sender (as-contract tx-sender)))
    (var-set total-stx-pool (+ (var-get total-stx-pool) initial-stx))
    (ok true)
  )
)

(define-public (update-prices (new-btc-price uint) (new-stx-price uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set btc-price new-btc-price)
    (var-set stx-price new-stx-price)
    (ok true)
  )
)

(define-public (create-loan (btc-amount uint) (stx-amount uint))
  (let
    (
      (loan-id (+ (var-get loan-id-counter) u1))
      (current-block stacks-block-height)
      (collateral-value (* btc-amount (var-get btc-price)))
      (loan-value (* stx-amount (var-get stx-price)))
      (collateral-ratio-check (* loan-value COLLATERAL_RATIO))
      (user-loan-list (default-to (list) (map-get? user-loans tx-sender)))
    )
    (asserts! (> btc-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> stx-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (* collateral-value u100) collateral-ratio-check) ERR_INSUFFICIENT_COLLATERAL)
    (asserts! (<= stx-amount (var-get total-stx-pool)) ERR_INSUFFICIENT_BALANCE)
    
    (map-set loans loan-id
      {
        borrower: tx-sender,
        btc-collateral: btc-amount,
        stx-borrowed: stx-amount,
        interest-rate: INTEREST_RATE,
        creation-block: current-block,
        last-update-block: current-block,
        is-active: true
      }
    )
    
    (map-set user-loans tx-sender (unwrap! (as-max-len? (append user-loan-list loan-id) u10) ERR_INSUFFICIENT_BALANCE))
    (var-set loan-id-counter loan-id)
    (var-set total-stx-pool (- (var-get total-stx-pool) stx-amount))
    
    (try! (as-contract (stx-transfer? stx-amount tx-sender tx-sender)))
    (ok loan-id)
  )
)

(define-public (repay-loan (loan-id uint))
  (let
    (
      (loan-data (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
      (current-block stacks-block-height)
      (blocks-elapsed (- current-block (get last-update-block loan-data)))
      (interest-amount (calculate-interest (get stx-borrowed loan-data) (get interest-rate loan-data) blocks-elapsed))
      (total-repayment (+ (get stx-borrowed loan-data) interest-amount))
    )
    (asserts! (get is-active loan-data) ERR_LOAN_ALREADY_REPAID)
    (asserts! (is-eq tx-sender (get borrower loan-data)) ERR_UNAUTHORIZED)
    
    (try! (stx-transfer? total-repayment tx-sender (as-contract tx-sender)))
    
    (map-set loans loan-id (merge loan-data { is-active: false }))
    (var-set total-stx-pool (+ (var-get total-stx-pool) total-repayment))
    
    (ok total-repayment)
  )
)

(define-public (liquidate-loan (loan-id uint))
  (let
    (
      (loan-data (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
      (current-block stacks-block-height)
      (blocks-elapsed (- current-block (get last-update-block loan-data)))
      (interest-amount (calculate-interest (get stx-borrowed loan-data) (get interest-rate loan-data) blocks-elapsed))
      (total-debt (+ (get stx-borrowed loan-data) interest-amount))
      (collateral-value (* (get btc-collateral loan-data) (var-get btc-price)))
      (debt-value (* total-debt (var-get stx-price)))
      (current-ratio (* debt-value u100))
    )
    (asserts! (get is-active loan-data) ERR_LOAN_ALREADY_REPAID)
    (asserts! (< (* collateral-value u100) (* current-ratio LIQUIDATION_THRESHOLD)) ERR_LIQUIDATION_NOT_ALLOWED)
    
    (map-set loans loan-id (merge loan-data { is-active: false }))
    (var-set total-stx-pool (+ (var-get total-stx-pool) (get stx-borrowed loan-data)))
    
    (let ((liquidator-reward (/ (get btc-collateral loan-data) u10)))
      (map-set liquidators tx-sender 
        (+ (default-to u0 (map-get? liquidators tx-sender)) liquidator-reward))
    )
    
    (ok true)
  )
)

(define-public (add-collateral (loan-id uint) (additional-btc uint))
  (let
    (
      (loan-data (unwrap! (map-get? loans loan-id) ERR_LOAN_NOT_FOUND))
    )
    (asserts! (get is-active loan-data) ERR_LOAN_ALREADY_REPAID)
    (asserts! (is-eq tx-sender (get borrower loan-data)) ERR_UNAUTHORIZED)
    (asserts! (> additional-btc u0) ERR_INVALID_AMOUNT)
    
    (map-set loans loan-id 
      (merge loan-data 
        { 
          btc-collateral: (+ (get btc-collateral loan-data) additional-btc),
          last-update-block: stacks-block-height
        }
      )
    )
    (ok true)
  )
)

(define-public (withdraw-liquidation-reward)
  (let
    (
      (reward (default-to u0 (map-get? liquidators tx-sender)))
    )
    (asserts! (> reward u0) ERR_INSUFFICIENT_BALANCE)
    (map-delete liquidators tx-sender)
    (ok reward)
  )
)

(define-read-only (get-loan (loan-id uint))
  (map-get? loans loan-id)
)

(define-read-only (get-user-loans (user principal))
  (map-get? user-loans user)
)

(define-read-only (get-loan-health (loan-id uint))
  (match (map-get? loans loan-id)
    loan-data
    (let
      (
        (collateral-value (* (get btc-collateral loan-data) (var-get btc-price)))
        (debt-value (* (get stx-borrowed loan-data) (var-get stx-price)))
      )
      (if (> debt-value u0)
        (some (/ (* collateral-value u100) debt-value))
        none
      )
    )
    none
  )
)

(define-read-only (calculate-interest (principal-amount uint) (rate uint) (blocks uint))
  (/ (* (* principal-amount rate) blocks) (* u100 BLOCKS_PER_YEAR))
)

(define-read-only (get-total-debt (loan-id uint))
  (match (map-get? loans loan-id)
    loan-data
    (let
      (
        (current-block stacks-block-height)
        (blocks-elapsed (- current-block (get last-update-block loan-data)))
        (interest (calculate-interest (get stx-borrowed loan-data) (get interest-rate loan-data) blocks-elapsed))
      )
      (some (+ (get stx-borrowed loan-data) interest))
    )
    none
  )
)

(define-read-only (get-platform-stats)
  {
    total-loans: (var-get loan-id-counter),
    total-stx-pool: (var-get total-stx-pool),
    btc-price: (var-get btc-price),
    stx-price: (var-get stx-price),
    collateral-ratio: COLLATERAL_RATIO,
    liquidation-threshold: LIQUIDATION_THRESHOLD,
    interest-rate: INTEREST_RATE
  }
)

(define-read-only (is-loan-liquidatable (loan-id uint))
  (match (get-loan-health loan-id)
    health-ratio
    (< health-ratio LIQUIDATION_THRESHOLD)
    false
  )
)

(define-read-only (get-liquidation-reward (user principal))
  (map-get? liquidators user)
)

(define-read-only (get-max-borrowable (btc-collateral uint))
  (let
    (
      (collateral-value (* btc-collateral (var-get btc-price)))
      (max-loan-value (/ (* collateral-value u100) COLLATERAL_RATIO))
    )
    (/ max-loan-value (var-get stx-price))
  )
)

;; Flash Loan Protection System


(define-map loan-commitments
  principal
  {
    btc-amount: uint,
    stx-amount: uint,
    commitment-block: uint,
    expires-at: uint
  }
)

(define-map liquidation-commitments
  { liquidator: principal, loan-id: uint }
  {
    commitment-block: uint,
    expires-at: uint
  }
)

(define-public (commit-to-loan (btc-amount uint) (stx-amount uint))
  (let
    (
      (current-block stacks-block-height)
      (expires-at (+ current-block (* COMMITMENT_BLOCKS u3)))
    )
    (asserts! (> btc-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> stx-amount u0) ERR_INVALID_AMOUNT)
    
    (map-set loan-commitments tx-sender
      {
        btc-amount: btc-amount,
        stx-amount: stx-amount,
        commitment-block: current-block,
        expires-at: expires-at
      }
    )
    (ok true)
  )
)

(define-public (commit-to-liquidation (loan-id uint))
  (let
    (
      (current-block stacks-block-height)
      (expires-at (+ current-block (* COMMITMENT_BLOCKS u3)))
      (commitment-key { liquidator: tx-sender, loan-id: loan-id })
    )
    (asserts! (is-some (map-get? loans loan-id)) ERR_LOAN_NOT_FOUND)
    
    (map-set liquidation-commitments commitment-key
      {
        commitment-block: current-block,
        expires-at: expires-at
      }
    )
    (ok true)
  )
)

(define-public (execute-committed-loan)
  (let
    (
      (commitment (unwrap! (map-get? loan-commitments tx-sender) ERR_COMMITMENT_REQUIRED))
      (current-block stacks-block-height)
      (ready-block (+ (get commitment-block commitment) COMMITMENT_BLOCKS))
    )
    (asserts! (>= current-block ready-block) ERR_COMMITMENT_NOT_READY)
    (asserts! (<= current-block (get expires-at commitment)) ERR_COMMITMENT_EXPIRED)
    
    (map-delete loan-commitments tx-sender)
    (create-loan (get btc-amount commitment) (get stx-amount commitment))
  )
)

(define-public (execute-committed-liquidation (loan-id uint))
  (let
    (
      (commitment-key { liquidator: tx-sender, loan-id: loan-id })
      (commitment (unwrap! (map-get? liquidation-commitments commitment-key) ERR_COMMITMENT_REQUIRED))
      (current-block stacks-block-height)
      (ready-block (+ (get commitment-block commitment) COMMITMENT_BLOCKS))
    )
    (asserts! (>= current-block ready-block) ERR_COMMITMENT_NOT_READY)
    (asserts! (<= current-block (get expires-at commitment)) ERR_COMMITMENT_EXPIRED)
    
    (map-delete liquidation-commitments commitment-key)
    (liquidate-loan loan-id)
  )
)

(define-read-only (get-loan-commitment (user principal))
  (map-get? loan-commitments user)
)

(define-read-only (get-liquidation-commitment (liquidator principal) (loan-id uint))
  (map-get? liquidation-commitments { liquidator: liquidator, loan-id: loan-id })
)
