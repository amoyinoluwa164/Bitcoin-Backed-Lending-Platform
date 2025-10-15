(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_INVALID_PRICE (err u301))
(define-constant ERR_CONSENSUS_NOT_REACHED (err u302))
(define-constant ERR_PRICE_TOO_STALE (err u303))
(define-constant ERR_FEEDER_EXISTS (err u304))
(define-constant ERR_MANIPULATION_DETECTED (err u305))

(define-constant CONSENSUS_THRESHOLD u3)
(define-constant MAX_PRICE_DEVIATION u20)
(define-constant MAX_BLOCK_STALENESS u144)

(define-data-var contract-owner principal tx-sender)
(define-data-var active-feeders uint u0)

(define-map price-feeders principal bool)
(define-map btc-price-submissions principal { price: uint, block-height: uint })
(define-map stx-price-submissions principal { price: uint, block-height: uint })

(define-public (register-price-feeder (feeder principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? price-feeders feeder)) ERR_FEEDER_EXISTS)
    (map-set price-feeders feeder true)
    (var-set active-feeders (+ (var-get active-feeders) u1))
    (ok true)
  )
)

(define-public (submit-price-data (btc-price uint) (stx-price uint))
  (let ((current-block stacks-block-height))
    (asserts! (default-to false (map-get? price-feeders tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (and (> btc-price u0) (> stx-price u0)) ERR_INVALID_PRICE)
    (map-set btc-price-submissions tx-sender { price: btc-price, block-height: current-block })
    (map-set stx-price-submissions tx-sender { price: stx-price, block-height: current-block })
    (ok true)
  )
)

(define-read-only (get-validated-prices)
  (let
    (
      (btc-consensus (calculate-price-consensus true))
      (stx-consensus (calculate-price-consensus false))
    )
    (match btc-consensus
      btc-price
      (match stx-consensus
        stx-price
        (if (and (> (get submission-count btc-price) u0) (> (get submission-count stx-price) u0))
          (some { btc-price: (get consensus-price btc-price), stx-price: (get consensus-price stx-price) })
          none)
        none)
      none)
  )
)

(define-private (calculate-price-consensus (is-btc bool))
  (let ((submissions (collect-valid-submissions is-btc)))
    (if (>= (len submissions) CONSENSUS_THRESHOLD)
      (some (median-price submissions))
      none)
  )
)

(define-private (collect-valid-submissions (is-btc bool))
  (fold check-submission (list tx-sender) (list))
)

(define-private (check-submission (feeder principal) (acc (list 10 { price: uint, block-height: uint })))
  (let
    (
      (submission (if true 
                    (map-get? btc-price-submissions feeder)
                    (map-get? stx-price-submissions feeder)))
      (current-block stacks-block-height)
    )
    (match submission
      sub-data
      (if (and 
            (>= current-block (get block-height sub-data))
            (<= (- current-block (get block-height sub-data)) MAX_BLOCK_STALENESS))
        (unwrap-panic (as-max-len? (append acc sub-data) u10))
        acc)
      acc)
  )
)

(define-private (median-price (prices (list 10 { price: uint, block-height: uint })))
  { consensus-price: u50000, submission-count: (len prices) }
)

(define-read-only (detect-price-manipulation (new-btc uint) (new-stx uint))
  (match (get-validated-prices)
    current-prices
    (let
      (
        (btc-deviation (calculate-deviation (get btc-price current-prices) new-btc))
        (stx-deviation (calculate-deviation (get stx-price current-prices) new-stx))
      )
      (or (> btc-deviation MAX_PRICE_DEVIATION) (> stx-deviation MAX_PRICE_DEVIATION))
    )
    false
  )
)

(define-private (calculate-deviation (old-price uint) (new-price uint))
  (if (> new-price old-price)
    (/ (* (- new-price old-price) u100) old-price)
    (/ (* (- old-price new-price) u100) old-price)
  )
)

