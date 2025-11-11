;; PV Yield Model Contract
;; PR-adjusted expected yield vs measured inverter output

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-unauthorized (err u201))
(define-constant err-invalid-data (err u202))
(define-constant err-system-exists (err u203))
(define-constant err-system-not-found (err u204))
(define-constant err-invalid-performance (err u205))

;; Data Variables
(define-data-var admin principal tx-sender)
(define-data-var system-counter uint u0)
(define-data-var measurement-counter uint u0)

;; Data Maps
(define-map authorized-operators principal bool)

(define-map pv-systems
  uint
  {
    owner: principal,
    capacity-kw: uint,
    performance-ratio: uint,
    location-lat: int,
    location-lon: int,
    installation-date: uint,
    active: bool
  }
)

(define-map yield-measurements
  uint
  {
    system-id: uint,
    timestamp: uint,
    expected-kwh: uint,
    actual-kwh: uint,
    irradiance-ghi: uint,
    temperature: int,
    performance-index: uint,
    variance-percentage: int,
    operator: principal
  }
)

(define-map monthly-performance
  { system-id: uint, year: uint, month: uint }
  {
    total-expected: uint,
    total-actual: uint,
    measurement-count: uint,
    avg-performance: uint,
    underperformance-days: uint
  }
)

(define-map system-alerts
  { system-id: uint, alert-id: uint }
  {
    timestamp: uint,
    alert-type: (string-ascii 50),
    severity: uint,
    variance: int,
    resolved: bool
  }
)

;; Authorization Functions
(define-public (add-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-set authorized-operators operator true))
  )
)

(define-public (remove-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-delete authorized-operators operator))
  )
)

;; System Registration
(define-public (register-pv-system (capacity-kw uint) (performance-ratio uint) (location-lat int) (location-lon int))
  (let
    (
      (system-id (+ (var-get system-counter) u1))
    )
    (asserts! (> capacity-kw u0) err-invalid-data)
    (asserts! (and (> performance-ratio u0) (<= performance-ratio u100)) err-invalid-data)
    
    (map-set pv-systems system-id
      {
        owner: tx-sender,
        capacity-kw: capacity-kw,
        performance-ratio: performance-ratio,
        location-lat: location-lat,
        location-lon: location-lon,
        installation-date: stacks-block-height,
        active: true
      }
    )
    
    (var-set system-counter system-id)
    (ok system-id)
  )
)

(define-public (deactivate-system (system-id uint))
  (let
    (
      (system (unwrap! (map-get? pv-systems system-id) err-system-not-found))
    )
    (asserts! (is-eq tx-sender (get owner system)) err-unauthorized)
    (ok (map-set pv-systems system-id (merge system { active: false })))
  )
)

;; Yield Measurement and Performance Calculation
(define-public (submit-measurement (system-id uint) (expected-kwh uint) (actual-kwh uint) (irradiance-ghi uint) (temperature int))
  (let
    (
      (measurement-id (+ (var-get measurement-counter) u1))
      (system (unwrap! (map-get? pv-systems system-id) err-system-not-found))
      (is-operator (default-to false (map-get? authorized-operators tx-sender)))
      (is-owner (is-eq tx-sender (get owner system)))
      (performance-index (if (> expected-kwh u0)
        (/ (* actual-kwh u100) expected-kwh)
        u0))
      (variance (if (> expected-kwh u0)
        (- (to-int actual-kwh) (to-int expected-kwh))
        0))
      (variance-pct (if (> expected-kwh u0)
        (/ (* variance 100) (to-int expected-kwh))
        0))
    )
    (asserts! (or is-operator is-owner) err-unauthorized)
    (asserts! (get active system) err-invalid-data)
    (asserts! (> expected-kwh u0) err-invalid-data)
    
    (map-set yield-measurements measurement-id
      {
        system-id: system-id,
        timestamp: stacks-block-height,
        expected-kwh: expected-kwh,
        actual-kwh: actual-kwh,
        irradiance-ghi: irradiance-ghi,
        temperature: temperature,
        performance-index: performance-index,
        variance-percentage: variance-pct,
        operator: tx-sender
      }
    )
    
    (var-set measurement-counter measurement-id)
    
    ;; Check for underperformance and create alert if needed
    (if (< performance-index u90)
      (create-underperformance-alert system-id variance-pct)
      true
    )
    
    (ok measurement-id)
  )
)

;; Calculate Expected Yield
(define-public (calculate-expected-yield (system-id uint) (irradiance-ghi uint) (hours uint))
  (let
    (
      (system (unwrap! (map-get? pv-systems system-id) err-system-not-found))
      (capacity (get capacity-kw system))
      (pr (get performance-ratio system))
      ;; Expected = Capacity * Irradiance * Hours * PR / 1000
      (base-yield (/ (* (* capacity irradiance-ghi) hours) u1000))
      (expected-yield (/ (* base-yield pr) u100))
    )
    (ok expected-yield)
  )
)

;; Performance Tracking
(define-public (update-monthly-performance (system-id uint) (year uint) (month uint) (expected uint) (actual uint))
  (let
    (
      (current-perf (default-to
        { total-expected: u0, total-actual: u0, measurement-count: u0, avg-performance: u0, underperformance-days: u0 }
        (map-get? monthly-performance { system-id: system-id, year: year, month: month })))
      (new-total-expected (+ (get total-expected current-perf) expected))
      (new-total-actual (+ (get total-actual current-perf) actual))
      (new-count (+ (get measurement-count current-perf) u1))
      (new-avg (if (> new-total-expected u0)
        (/ (* new-total-actual u100) new-total-expected)
        u0))
      (is-underperforming (< actual (/ (* expected u90) u100)))
    )
    (asserts! (default-to false (map-get? authorized-operators tx-sender)) err-unauthorized)
    
    (ok (map-set monthly-performance
      { system-id: system-id, year: year, month: month }
      {
        total-expected: new-total-expected,
        total-actual: new-total-actual,
        measurement-count: new-count,
        avg-performance: new-avg,
        underperformance-days: (if is-underperforming
          (+ (get underperformance-days current-perf) u1)
          (get underperformance-days current-perf))
      }
    ))
  )
)

;; Alert Management
(define-private (create-underperformance-alert (system-id uint) (variance int))
  (begin
    (map-set system-alerts
      { system-id: system-id, alert-id: stacks-block-height }
      {
        timestamp: stacks-block-height,
        alert-type: "underperformance",
        severity: (if (< variance -30) u3 (if (< variance -20) u2 u1)),
        variance: variance,
        resolved: false
      }
    )
    true
  )
)

;; Read-only Functions
(define-read-only (get-pv-system (system-id uint))
  (ok (map-get? pv-systems system-id))
)

(define-read-only (get-measurement (measurement-id uint))
  (ok (map-get? yield-measurements measurement-id))
)

(define-read-only (get-monthly-performance (system-id uint) (year uint) (month uint))
  (ok (map-get? monthly-performance { system-id: system-id, year: year, month: month }))
)

(define-read-only (get-system-alert (system-id uint) (alert-id uint))
  (ok (map-get? system-alerts { system-id: system-id, alert-id: alert-id }))
)

(define-read-only (is-operator-authorized (operator principal))
  (ok (default-to false (map-get? authorized-operators operator)))
)

(define-read-only (get-system-count)
  (ok (var-get system-counter))
)

(define-read-only (get-measurement-count)
  (ok (var-get measurement-counter))
)

;; title: pv-yield-model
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

