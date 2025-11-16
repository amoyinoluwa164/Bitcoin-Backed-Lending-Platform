(define-constant ERR_UNAUTHORIZED (err u500))
(define-constant ERR_LOAN_NOT_FOUND (err u501))
(define-constant ERR_EXTENSION_LIMIT_REACHED (err u502))
(define-constant ERR_INVALID_AMOUNT (err u503))
(define-constant ERR_GRACE_PERIOD_ACTIVE (err u504))
(define-constant ERR_INSUFFICIENT_FEE (err u505))

(define-constant EXTENSION_FEE_RATE u2)
(define-constant EXTENSION_BLOCKS u1440)
(define-constant MAX_EXTENSIONS u3)
(define-constant FEE_PRECISION u100)

(define-data-var contract-owner principal tx-sender)
(define-data-var total-fees-collected uint u0)

(define-map loan-extensions
  uint
  {
    borrower: principal,
    extensions-used: uint,
    last-extension-block: uint,
    grace-period-end: uint,
    total-fees-paid: uint,
    is-grace-active: bool
  }
)

(define-map borrower-extension-stats
  principal
  {
    total-extensions: uint,
    total-fees-paid: uint,
    avg-extension-amount: uint
  }
)

(define-public (request-loan-extension (loan-id uint) (loan-amount uint))
  (let
    (
      (extension-data (default-to 
        { borrower: tx-sender, extensions-used: u0, last-extension-block: u0, 
          grace-period-end: u0, total-fees-paid: u0, is-grace-active: false }
        (map-get? loan-extensions loan-id)))
      (current-block stacks-block-height)
      (extension-fee (/ (* loan-amount EXTENSION_FEE_RATE) FEE_PRECISION))
      (new-grace-end (+ current-block EXTENSION_BLOCKS))
      (borrower-stats (default-to 
        { total-extensions: u0, total-fees-paid: u0, avg-extension-amount: u0 }
        (map-get? borrower-extension-stats tx-sender)))
    )
    (asserts! (> loan-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (< (get extensions-used extension-data) MAX_EXTENSIONS) ERR_EXTENSION_LIMIT_REACHED)
    (asserts! (> extension-fee u0) ERR_INSUFFICIENT_FEE)
    
    (try! (stx-transfer? extension-fee tx-sender (as-contract tx-sender)))
    
    (map-set loan-extensions loan-id
      {
        borrower: tx-sender,
        extensions-used: (+ (get extensions-used extension-data) u1),
        last-extension-block: current-block,
        grace-period-end: new-grace-end,
        total-fees-paid: (+ (get total-fees-paid extension-data) extension-fee),
        is-grace-active: true
      }
    )
    
    (map-set borrower-extension-stats tx-sender
      {
        total-extensions: (+ (get total-extensions borrower-stats) u1),
        total-fees-paid: (+ (get total-fees-paid borrower-stats) extension-fee),
        avg-extension-amount: loan-amount
      }
    )
    
    (var-set total-fees-collected (+ (var-get total-fees-collected) extension-fee))
    (ok new-grace-end)
  )
)

(define-read-only (is-loan-in-grace-period (loan-id uint))
  (match (map-get? loan-extensions loan-id)
    extension-data
    (and 
      (get is-grace-active extension-data)
      (< stacks-block-height (get grace-period-end extension-data)))
    false
  )
)

(define-read-only (get-extension-details (loan-id uint))
  (map-get? loan-extensions loan-id)
)

(define-read-only (get-borrower-stats (borrower principal))
  (map-get? borrower-extension-stats borrower)
)

(define-read-only (calculate-extension-fee (loan-amount uint))
  (/ (* loan-amount EXTENSION_FEE_RATE) FEE_PRECISION)
)

(define-read-only (get-remaining-extensions (loan-id uint))
  (match (map-get? loan-extensions loan-id)
    extension-data
    (- MAX_EXTENSIONS (get extensions-used extension-data))
    MAX_EXTENSIONS
  )
)

(define-read-only (get-platform-extension-stats)
  {
    total-fees-collected: (var-get total-fees-collected),
    extension-fee-rate: EXTENSION_FEE_RATE,
    extension-duration-blocks: EXTENSION_BLOCKS,
    max-extensions-per-loan: MAX_EXTENSIONS
  }
)
