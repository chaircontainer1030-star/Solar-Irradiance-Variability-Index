;; Floor Payouts Contract
;; Triggers when monthly irradiance/yield is below P50-P90 bands

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-unauthorized (err u301))
(define-constant err-invalid-data (err u302))
(define-constant err-insufficient-funds (err u303))
(define-constant err-policy-not-found (err u304))
(define-constant err-already-claimed (err u305))
(define-constant err-not-triggered (err u306))
(define-constant err-policy-expired (err u307))

;; Data Variables
(define-data-var admin principal tx-sender)
(define-data-var policy-counter uint u0)
(define-data-var claim-counter uint u0)
(define-data-var pool-balance uint u0)

;; Data Maps
(define-map authorized-managers principal bool)

(define-map hedge-policies
  uint
  {
    beneficiary: principal,
    system-id: uint,
    p50-threshold: uint,
    p90-threshold: uint,
    premium-paid: uint,
    coverage-amount: uint,
    start-period: uint,
    end-period: uint,
    active: bool
  }
)

(define-map period-triggers
  { policy-id: uint, period: uint }
  {
    triggered: bool,
    actual-yield: uint,
    expected-yield: uint,
    variance-percentage: int,
    trigger-date: uint,
    payout-amount: uint
  }
)

(define-map payout-claims
  uint
  {
    policy-id: uint,
    period: uint,
    claimant: principal,
    amount: uint,
    claim-date: uint,
    processed: bool
  }
)

(define-map monthly-pool-stats
  { year: uint, month: uint }
  {
    total-premiums: uint,
    total-payouts: uint,
    active-policies: uint,
    triggered-policies: uint
  }
)

(define-map beneficiary-policies principal (list 100 uint))

;; Authorization Functions
(define-public (add-manager (manager principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-set authorized-managers manager true))
  )
)

(define-public (remove-manager (manager principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-delete authorized-managers manager))
  )
)

;; Policy Management
(define-public (create-hedge-policy (system-id uint) (p50-threshold uint) (p90-threshold uint) (coverage-amount uint) (duration-periods uint))
  (let
    (
      (policy-id (+ (var-get policy-counter) u1))
      (premium (calculate-premium coverage-amount duration-periods))
    )
    (asserts! (> p50-threshold p90-threshold) err-invalid-data)
    (asserts! (> coverage-amount u0) err-invalid-data)
    (asserts! (> duration-periods u0) err-invalid-data)
    
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    (map-set hedge-policies policy-id
      {
        beneficiary: tx-sender,
        system-id: system-id,
        p50-threshold: p50-threshold,
        p90-threshold: p90-threshold,
        premium-paid: premium,
        coverage-amount: coverage-amount,
        start-period: stacks-block-height,
        end-period: (+ stacks-block-height duration-periods),
        active: true
      }
    )
    
    (var-set policy-counter policy-id)
    (var-set pool-balance (+ (var-get pool-balance) premium))
    
    ;; Add to beneficiary list
    (let
      (
        (current-policies (default-to (list) (map-get? beneficiary-policies tx-sender)))
      )
      (map-set beneficiary-policies tx-sender (unwrap-panic (as-max-len? (append current-policies policy-id) u100)))
    )
    
    (ok policy-id)
  )
)

(define-public (cancel-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? hedge-policies policy-id) err-policy-not-found))
    )
    (asserts! (is-eq tx-sender (get beneficiary policy)) err-unauthorized)
    (asserts! (get active policy) err-invalid-data)
    
    (ok (map-set hedge-policies policy-id (merge policy { active: false })))
  )
)

;; Trigger and Payout Logic
(define-public (evaluate-trigger (policy-id uint) (period uint) (actual-yield uint) (expected-yield uint))
  (let
    (
      (policy (unwrap! (map-get? hedge-policies policy-id) err-policy-not-found))
      (variance-pct (if (> expected-yield u0)
        (/ (* (- (to-int actual-yield) (to-int expected-yield)) 100) (to-int expected-yield))
        0))
      (performance-ratio (if (> expected-yield u0)
        (/ (* actual-yield u100) expected-yield)
        u0))
      (is-below-p90 (< performance-ratio (get p90-threshold policy)))
      (is-below-p50 (< performance-ratio (get p50-threshold policy)))
      (payout-amount (calculate-payout-amount policy performance-ratio))
    )
    (asserts! (default-to false (map-get? authorized-managers tx-sender)) err-unauthorized)
    (asserts! (get active policy) err-invalid-data)
    (asserts! (and (>= period (get start-period policy)) (<= period (get end-period policy))) err-policy-expired)
    
    (if (or is-below-p90 is-below-p50)
      (begin
        (map-set period-triggers
          { policy-id: policy-id, period: period }
          {
            triggered: true,
            actual-yield: actual-yield,
            expected-yield: expected-yield,
            variance-percentage: variance-pct,
            trigger-date: stacks-block-height,
            payout-amount: payout-amount
          }
        )
        (ok true)
      )
      (ok false)
    )
  )
)

(define-public (claim-payout (policy-id uint) (period uint))
  (let
    (
      (policy (unwrap! (map-get? hedge-policies policy-id) err-policy-not-found))
      (trigger (unwrap! (map-get? period-triggers { policy-id: policy-id, period: period }) err-not-triggered))
      (claim-id (+ (var-get claim-counter) u1))
      (payout-amount (get payout-amount trigger))
    )
    (asserts! (is-eq tx-sender (get beneficiary policy)) err-unauthorized)
    (asserts! (get triggered trigger) err-not-triggered)
    (asserts! (<= payout-amount (var-get pool-balance)) err-insufficient-funds)
    
    ;; Check if already claimed
    (asserts! (is-none (map-get? payout-claims claim-id)) err-already-claimed)
    
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get beneficiary policy))))
    
    (map-set payout-claims claim-id
      {
        policy-id: policy-id,
        period: period,
        claimant: tx-sender,
        amount: payout-amount,
        claim-date: stacks-block-height,
        processed: true
      }
    )
    
    (var-set claim-counter claim-id)
    (var-set pool-balance (- (var-get pool-balance) payout-amount))
    
    (ok payout-amount)
  )
)

;; Helper Functions
(define-private (calculate-premium (coverage uint) (duration uint))
  ;; Simple premium calculation: 5% of coverage per period
  (/ (* coverage duration u5) u100)
)

(define-private (calculate-payout-amount (policy (tuple (beneficiary principal) (system-id uint) (p50-threshold uint) (p90-threshold uint) (premium-paid uint) (coverage-amount uint) (start-period uint) (end-period uint) (active bool))) (performance uint))
  (let
    (
      (coverage (get coverage-amount policy))
      (p50 (get p50-threshold policy))
      (p90 (get p90-threshold policy))
    )
    (if (< performance p90)
      (if (< performance p50)
        ;; Full payout if below P50
        coverage
        ;; Partial payout between P50 and P90
        (/ (* coverage (- p50 performance)) (- p50 p90))
      )
      u0
    )
  )
)

(define-public (fund-pool (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set pool-balance (+ (var-get pool-balance) amount))
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-policy (policy-id uint))
  (ok (map-get? hedge-policies policy-id))
)

(define-read-only (get-trigger (policy-id uint) (period uint))
  (ok (map-get? period-triggers { policy-id: policy-id, period: period }))
)

(define-read-only (get-claim (claim-id uint))
  (ok (map-get? payout-claims claim-id))
)

(define-read-only (get-pool-balance)
  (ok (var-get pool-balance))
)

(define-read-only (get-policy-count)
  (ok (var-get policy-counter))
)

(define-read-only (get-claim-count)
  (ok (var-get claim-counter))
)

(define-read-only (get-beneficiary-policies (beneficiary principal))
  (ok (map-get? beneficiary-policies beneficiary))
)

(define-read-only (is-manager-authorized (manager principal))
  (ok (default-to false (map-get? authorized-managers manager)))
)

;; title: floor-payouts
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

