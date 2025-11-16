(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_INVALID_PARAMS (err u401))

(define-constant BASE_RATE u3)
(define-constant MAX_RATE u25)
(define-constant MIN_RATE u2)
(define-constant OPTIMAL_UTILIZATION u80)
(define-constant RATE_PRECISION u100)

(define-data-var contract-owner principal tx-sender)
(define-data-var current-utilization uint u0)
(define-data-var pool-total-capacity uint u10000000)
(define-data-var pool-borrowed-amount uint u0)
(define-data-var last-update-block uint u0)

(define-map utilization-history
  uint
  { utilization-rate: uint, interest-rate: uint, timestamp: uint }
)

(define-data-var history-index uint u0)

(define-public (update-pool-metrics (borrowed uint) (total-capacity uint))
  (let
    (
      (current-block stacks-block-height)
      (utilization-rate (calculate-utilization borrowed total-capacity))
      (new-interest-rate (calculate-dynamic-rate utilization-rate))
    )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (asserts! (and (>= total-capacity borrowed) (> total-capacity u0)) ERR_INVALID_PARAMS)
    
    (var-set pool-borrowed-amount borrowed)
    (var-set pool-total-capacity total-capacity)
    (var-set current-utilization utilization-rate)
    (var-set last-update-block current-block)
    
    (let ((idx (var-get history-index)))
      (map-set utilization-history idx
        { utilization-rate: utilization-rate, interest-rate: new-interest-rate, timestamp: current-block })
      (var-set history-index (+ idx u1))
    )
    
    (ok new-interest-rate)
  )
)

(define-read-only (get-current-interest-rate)
  (let ((utilization (var-get current-utilization)))
    (calculate-dynamic-rate utilization)
  )
)

(define-private (calculate-utilization (borrowed uint) (total uint))
  (if (> total u0)
    (/ (* borrowed RATE_PRECISION) total)
    u0)
)

(define-private (calculate-dynamic-rate (utilization uint))
  (if (<= utilization OPTIMAL_UTILIZATION)
    (+ MIN_RATE (/ (* utilization (- BASE_RATE MIN_RATE)) OPTIMAL_UTILIZATION))
    (let ((excess-util (- utilization OPTIMAL_UTILIZATION)))
      (+ BASE_RATE (/ (* excess-util (- MAX_RATE BASE_RATE)) (- RATE_PRECISION OPTIMAL_UTILIZATION)))
    )
  )
)

(define-read-only (get-pool-metrics)
  { utilization: (var-get current-utilization), borrowed: (var-get pool-borrowed-amount), 
    capacity: (var-get pool-total-capacity), last-update: (var-get last-update-block) }
)

(define-read-only (get-utilization-history (index uint))
  (map-get? utilization-history index)
)

(define-read-only (predict-rate-for-amount (additional-borrow uint))
  (let
    (
      (current-borrowed (var-get pool-borrowed-amount))
      (total-capacity (var-get pool-total-capacity))
      (new-borrowed (+ current-borrowed additional-borrow))
      (new-utilization (calculate-utilization new-borrowed total-capacity))
    )
    (calculate-dynamic-rate new-utilization)
  )
)
