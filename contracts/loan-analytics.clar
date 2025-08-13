(define-map loan-performance
  uint
  {
    initial-health-ratio: uint,
    min-health-ratio: uint,
    max-collateral-added: uint,
    performance-score: uint,
    risk-events: uint
  }
)

(define-map borrower-analytics
  principal
  {
    total-loans-created: uint,
    total-loans-repaid: uint,
    total-loans-liquidated: uint,
    avg-loan-duration: uint,
    total-interest-paid: uint,
    reliability-score: uint
  }
)

(define-data-var platform-metrics-total-volume uint u0)
(define-data-var platform-metrics-successful-loans uint u0)
(define-data-var platform-metrics-liquidated-loans uint u0)
(define-data-var platform-metrics-avg-collateral-ratio uint u0)

(define-public (record-loan-creation (loan-id uint) (borrower principal) (initial-health uint))
  (let
    (
      (borrower-stats (default-to 
        { total-loans-created: u0, total-loans-repaid: u0, total-loans-liquidated: u0, 
          avg-loan-duration: u0, total-interest-paid: u0, reliability-score: u100 }
        (map-get? borrower-analytics borrower)))
    )
    (map-set loan-performance loan-id
      {
        initial-health-ratio: initial-health,
        min-health-ratio: initial-health,
        max-collateral-added: u0,
        performance-score: u100,
        risk-events: u0
      }
    )
    (map-set borrower-analytics borrower
      (merge borrower-stats { total-loans-created: (+ (get total-loans-created borrower-stats) u1) })
    )
    (var-set platform-metrics-total-volume (+ (var-get platform-metrics-total-volume) u1))
    (ok true)
  )
)

(define-public (update-loan-health-tracking (loan-id uint) (current-health uint))
  (match (map-get? loan-performance loan-id)
    performance-data
    (let
      (
        (new-min-health (if (< current-health (get min-health-ratio performance-data))
                           current-health
                           (get min-health-ratio performance-data)))
        (risk-increment (if (< current-health u130) u1 u0))
      )
      (map-set loan-performance loan-id
        (merge performance-data 
          { 
            min-health-ratio: new-min-health,
            risk-events: (+ (get risk-events performance-data) risk-increment)
          }
        )
      )
      (ok true)
    )
    (ok false)
  )
)

(define-read-only (get-loan-performance-score (loan-id uint))
  (match (map-get? loan-performance loan-id)
    performance-data
    (let
      (
        (health-stability (if (> (get min-health-ratio performance-data) u140) u40 u20))
        (risk-penalty (* (get risk-events performance-data) u5))
        (base-score u100)
      )
      (some (if (> (+ health-stability base-score) risk-penalty)
               (- (+ health-stability base-score) risk-penalty)
               u0))
    )
    none
  )
)

(define-read-only (get-borrower-reliability-score (borrower principal))
  (match (map-get? borrower-analytics borrower)
    analytics-data
    (let
      (
        (total-loans (get total-loans-created analytics-data))
        (repaid-loans (get total-loans-repaid analytics-data))
        (liquidated-loans (get total-loans-liquidated analytics-data))
      )
      (if (> total-loans u0)
        (some (/ (* repaid-loans u100) total-loans))
        (some u100)
      )
    )
    (some u100)
  )
)

(define-read-only (get-platform-performance-metrics)
  (let
    (
      (total-volume (var-get platform-metrics-total-volume))
      (successful-rate (if (> total-volume u0)
                         (/ (* (var-get platform-metrics-successful-loans) u100) total-volume)
                         u0))
      (liquidation-rate (if (> total-volume u0)
                          (/ (* (var-get platform-metrics-liquidated-loans) u100) total-volume)
                          u0))
    )
    {
      total-loans-processed: total-volume,
      successful-loan-rate: successful-rate,
      liquidation-rate: liquidation-rate,
      avg-platform-collateral-ratio: (var-get platform-metrics-avg-collateral-ratio)
    }
  )
)

(define-read-only (calculate-loan-efficiency-ratio (loan-id uint))
  (match (map-get? loan-performance loan-id)
    performance-data
    (let
      (
        (initial-health (get initial-health-ratio performance-data))
        (min-health (get min-health-ratio performance-data))
        (health-variance (if (> initial-health min-health) (- initial-health min-health) u0))
      )
      (some (if (> initial-health u0)
               (/ (* min-health u100) initial-health)
               u0))
    )
    none
  )
)