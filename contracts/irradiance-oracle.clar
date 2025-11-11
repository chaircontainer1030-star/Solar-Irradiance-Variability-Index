;; Irradiance Oracle Contract
;; Satellite-derived GHI/DNI with cloud mask QA

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-invalid-data (err u102))
(define-constant err-reading-exists (err u103))
(define-constant err-not-found (err u104))
(define-constant err-invalid-timestamp (err u105))

;; Data Variables
(define-data-var admin principal tx-sender)
(define-data-var reading-counter uint u0)
(define-data-var minimum-cloud-mask-quality uint u70)

;; Data Maps
(define-map authorized-oracles principal bool)
(define-map irradiance-readings
  uint
  {
    ghi: uint,
    dni: uint,
    cloud-mask: uint,
    timestamp: uint,
    latitude: int,
    longitude: int,
    submitter: principal,
    verified: bool
  }
)

(define-map daily-aggregates
  { year: uint, month: uint, day: uint }
  {
    avg-ghi: uint,
    avg-dni: uint,
    avg-cloud-mask: uint,
    reading-count: uint,
    total-ghi: uint,
    total-dni: uint
  }
)

(define-map location-history
  { latitude: int, longitude: int }
  { reading-count: uint, last-reading-id: uint }
)

;; Authorization Functions
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-set authorized-oracles oracle true))
  )
)

(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-delete authorized-oracles oracle))
  )
)

(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (var-set admin new-admin))
  )
)

;; Oracle Data Submission
(define-public (submit-reading (ghi uint) (dni uint) (cloud-mask uint) (timestamp uint) (latitude int) (longitude int))
  (let
    (
      (reading-id (+ (var-get reading-counter) u1))
      (is-authorized (default-to false (map-get? authorized-oracles tx-sender)))
      (is-admin (is-eq tx-sender (var-get admin)))
    )
    (asserts! (or is-authorized is-admin) err-unauthorized)
    (asserts! (<= cloud-mask u100) err-invalid-data)
    (asserts! (>= cloud-mask (var-get minimum-cloud-mask-quality)) err-invalid-data)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    (asserts! (> ghi u0) err-invalid-data)
    (asserts! (> dni u0) err-invalid-data)
    
    (map-set irradiance-readings reading-id
      {
        ghi: ghi,
        dni: dni,
        cloud-mask: cloud-mask,
        timestamp: timestamp,
        latitude: latitude,
        longitude: longitude,
        submitter: tx-sender,
        verified: false
      }
    )
    
    (var-set reading-counter reading-id)
    (update-location-history latitude longitude reading-id)
    (ok reading-id)
  )
)

(define-public (verify-reading (reading-id uint))
  (let
    (
      (reading (unwrap! (map-get? irradiance-readings reading-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (ok (map-set irradiance-readings reading-id (merge reading { verified: true })))
  )
)

;; Helper Functions
(define-private (update-location-history (latitude int) (longitude int) (reading-id uint))
  (begin
    (map-set location-history
      { latitude: latitude, longitude: longitude }
      {
        reading-count: (+ (get reading-count (default-to { reading-count: u0, last-reading-id: u0 }
          (map-get? location-history { latitude: latitude, longitude: longitude }))) u1),
        last-reading-id: reading-id
      }
    )
    true
  )
)

(define-public (update-daily-aggregate (year uint) (month uint) (day uint) (ghi uint) (dni uint) (cloud-mask uint))
  (let
    (
      (current-agg (default-to
        { avg-ghi: u0, avg-dni: u0, avg-cloud-mask: u0, reading-count: u0, total-ghi: u0, total-dni: u0 }
        (map-get? daily-aggregates { year: year, month: month, day: day })))
      (new-count (+ (get reading-count current-agg) u1))
      (new-total-ghi (+ (get total-ghi current-agg) ghi))
      (new-total-dni (+ (get total-dni current-agg) dni))
    )
    (asserts! (default-to false (map-get? authorized-oracles tx-sender)) err-unauthorized)
    (ok (map-set daily-aggregates
      { year: year, month: month, day: day }
      {
        avg-ghi: (/ new-total-ghi new-count),
        avg-dni: (/ new-total-dni new-count),
        avg-cloud-mask: cloud-mask,
        reading-count: new-count,
        total-ghi: new-total-ghi,
        total-dni: new-total-dni
      }
    ))
  )
)

;; Read-only Functions
(define-read-only (get-reading (reading-id uint))
  (ok (map-get? irradiance-readings reading-id))
)

(define-read-only (get-daily-aggregate (year uint) (month uint) (day uint))
  (ok (map-get? daily-aggregates { year: year, month: month, day: day }))
)

(define-read-only (get-location-history (latitude int) (longitude int))
  (ok (map-get? location-history { latitude: latitude, longitude: longitude }))
)

(define-read-only (is-oracle-authorized (oracle principal))
  (ok (default-to false (map-get? authorized-oracles oracle)))
)

(define-read-only (get-reading-count)
  (ok (var-get reading-counter))
)

(define-read-only (get-admin)
  (ok (var-get admin))
)

(define-read-only (get-minimum-quality)
  (ok (var-get minimum-cloud-mask-quality))
)

(define-public (set-minimum-quality (new-quality uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (asserts! (<= new-quality u100) err-invalid-data)
    (ok (var-set minimum-cloud-mask-quality new-quality))
  )
)

;; title: irradiance-oracle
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

