;; Infrastructure Sharing Coordinator Contract
;; Coordinate telecom infrastructure sharing and tower utilization
;; Manage capacity allocation, track usage patterns, optimize network coverage, and reduce deployment costs

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-INFRASTRUCTURE-NOT-FOUND (err u501))
(define-constant ERR-INSUFFICIENT-CAPACITY (err u502))
(define-constant ERR-INVALID-ALLOCATION (err u503))
(define-constant ERR-CARRIER-NOT-FOUND (err u504))
(define-constant ERR-ALREADY-ALLOCATED (err u505))
(define-constant ERR-USAGE-NOT-FOUND (err u506))

;; Data Variables
(define-data-var infrastructure-id-counter uint u0)
(define-data-var allocation-id-counter uint u0)
(define-data-var usage-record-counter uint u0)

;; Data Maps
(define-map infrastructure-assets
  { infrastructure-id: uint }
  {
    asset-type: (string-ascii 50),
    location: (string-ascii 200),
    total-capacity: uint,
    available-capacity: uint,
    owner: principal,
    coordinates: { lat: uint, lng: uint },
    status: (string-ascii 20),
    deployment-date: uint,
    maintenance-cost: uint,
    coverage-radius: uint,
    technology-type: (string-ascii 50),
    last-updated: uint
  }
)

(define-map capacity-allocations
  { allocation-id: uint }
  {
    infrastructure-id: uint,
    carrier: principal,
    allocated-capacity: uint,
    allocation-date: uint,
    expiry-date: uint,
    cost-per-unit: uint,
    status: (string-ascii 20),
    usage-pattern: (string-ascii 100),
    sla-requirements: (string-ascii 200)
  }
)

(define-map usage-records
  { usage-id: uint }
  {
    allocation-id: uint,
    carrier: principal,
    infrastructure-id: uint,
    usage-amount: uint,
    usage-date: uint,
    billing-amount: uint,
    peak-usage: uint,
    off-peak-usage: uint,
    efficiency-score: uint
  }
)

(define-map carrier-profiles
  { carrier: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    service-areas: (list 20 (string-ascii 100)),
    credit-rating: uint,
    total-allocations: uint,
    total-usage: uint,
    payment-history: uint,
    registration-date: uint
  }
)

(define-map coverage-optimization
  { area-id: uint }
  {
    area-name: (string-ascii 100),
    coordinates: { lat: uint, lng: uint },
    radius: uint,
    current-coverage: uint,
    required-coverage: uint,
    serving-infrastructure: (list 10 uint),
    coverage-gaps: bool,
    optimization-score: uint
  }
)

(define-map billing-records
  { carrier: principal, billing-period: uint }
  {
    total-usage: uint,
    total-cost: uint,
    payment-status: (string-ascii 20),
    due-date: uint,
    discounts-applied: uint,
    penalties: uint,
    last-payment: uint
  }
)

(define-map authorized-operators
  { operator: principal }
  { is-authorized: bool }
)

;; Private Functions
(define-private (is-authorized-operator (operator principal))
  (or (is-eq operator CONTRACT-OWNER)
      (default-to false (get is-authorized (map-get? authorized-operators { operator: operator }))))
)

(define-private (increment-infrastructure-id)
  (let ((current-id (var-get infrastructure-id-counter)))
    (var-set infrastructure-id-counter (+ current-id u1))
    current-id
  )
)

(define-private (increment-allocation-id)
  (let ((current-id (var-get allocation-id-counter)))
    (var-set allocation-id-counter (+ current-id u1))
    current-id
  )
)

(define-private (increment-usage-id)
  (let ((current-id (var-get usage-record-counter)))
    (var-set usage-record-counter (+ current-id u1))
    current-id
  )
)

(define-private (calculate-billing-amount (usage uint) (cost-per-unit uint))
  (* usage cost-per-unit)
)

(define-private (validate-capacity-request (infrastructure-id uint) (requested-capacity uint))
  (match (map-get? infrastructure-assets { infrastructure-id: infrastructure-id })
    infrastructure-data
    (<= requested-capacity (get available-capacity infrastructure-data))
    false
  )
)

;; Public Functions

;; Register new telecommunications infrastructure
(define-public (register-infrastructure
    (asset-type (string-ascii 50))
    (location (string-ascii 200))
    (total-capacity uint)
    (lat uint)
    (lng uint)
    (coverage-radius uint)
    (technology-type (string-ascii 50))
    (maintenance-cost uint)
  )
  (let ((new-infrastructure-id (increment-infrastructure-id)))
    (asserts! (is-authorized-operator tx-sender) ERR-NOT-AUTHORIZED)
    (map-set infrastructure-assets
      { infrastructure-id: new-infrastructure-id }
      {
        asset-type: asset-type,
        location: location,
        total-capacity: total-capacity,
        available-capacity: total-capacity,
        owner: tx-sender,
        coordinates: { lat: lat, lng: lng },
        status: "active",
        deployment-date: stacks-block-height,
        maintenance-cost: maintenance-cost,
        coverage-radius: coverage-radius,
        technology-type: technology-type,
        last-updated: stacks-block-height
      }
    )
    (ok new-infrastructure-id)
  )
)

;; Register carrier profile
(define-public (register-carrier
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (service-areas (list 20 (string-ascii 100)))
    (credit-rating uint)
  )
  (begin
    (map-set carrier-profiles
      { carrier: tx-sender }
      {
        name: name,
        license-number: license-number,
        service-areas: service-areas,
        credit-rating: credit-rating,
        total-allocations: u0,
        total-usage: u0,
        payment-history: u100,
        registration-date: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Allocate infrastructure capacity to carrier
(define-public (allocate-capacity
    (infrastructure-id uint)
    (carrier principal)
    (requested-capacity uint)
    (duration uint)
    (cost-per-unit uint)
    (sla-requirements (string-ascii 200))
  )
  (let ((allocation-id (increment-allocation-id)))
    (asserts! (is-authorized-operator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? infrastructure-assets { infrastructure-id: infrastructure-id })) ERR-INFRASTRUCTURE-NOT-FOUND)
    (asserts! (is-some (map-get? carrier-profiles { carrier: carrier })) ERR-CARRIER-NOT-FOUND)
    (asserts! (validate-capacity-request infrastructure-id requested-capacity) ERR-INSUFFICIENT-CAPACITY)
    
    ;; Update available capacity
    (match (map-get? infrastructure-assets { infrastructure-id: infrastructure-id })
      infrastructure-data
      (map-set infrastructure-assets
        { infrastructure-id: infrastructure-id }
        (merge infrastructure-data {
          available-capacity: (- (get available-capacity infrastructure-data) requested-capacity),
          last-updated: stacks-block-height
        })
      )
      false
    )
    
    ;; Create allocation record
    (map-set capacity-allocations
      { allocation-id: allocation-id }
      {
        infrastructure-id: infrastructure-id,
        carrier: carrier,
        allocated-capacity: requested-capacity,
        allocation-date: stacks-block-height,
        expiry-date: (+ stacks-block-height duration),
        cost-per-unit: cost-per-unit,
        status: "active",
        usage-pattern: "",
        sla-requirements: sla-requirements
      }
    )
    (ok allocation-id)
  )
)

;; Track infrastructure usage
(define-public (track-usage
    (allocation-id uint)
    (usage-amount uint)
    (peak-usage uint)
    (off-peak-usage uint)
  )
  (let ((usage-id (increment-usage-id)))
    (match (map-get? capacity-allocations { allocation-id: allocation-id })
      allocation-data
      (let (
        (carrier (get carrier allocation-data))
        (infrastructure-id (get infrastructure-id allocation-data))
        (cost-per-unit (get cost-per-unit allocation-data))
        (billing-amount (calculate-billing-amount usage-amount cost-per-unit))
        (efficiency-score (/ (* usage-amount u100) (get allocated-capacity allocation-data)))
      )
        (asserts! (or (is-eq tx-sender carrier) (is-authorized-operator tx-sender)) ERR-NOT-AUTHORIZED)
        
        ;; Record usage
        (map-set usage-records
          { usage-id: usage-id }
          {
            allocation-id: allocation-id,
            carrier: carrier,
            infrastructure-id: infrastructure-id,
            usage-amount: usage-amount,
            usage-date: stacks-block-height,
            billing-amount: billing-amount,
            peak-usage: peak-usage,
            off-peak-usage: off-peak-usage,
            efficiency-score: efficiency-score
          }
        )
        (ok usage-id)
      )
      ERR-INFRASTRUCTURE-NOT-FOUND
    )
  )
)

;; Calculate billing for carrier
(define-public (calculate-billing
    (carrier principal)
    (billing-period uint)
  )
  (let (
    (current-billing (default-to 
      { total-usage: u0, total-cost: u0, payment-status: "pending", 
        due-date: u0, discounts-applied: u0, penalties: u0, last-payment: u0 }
      (map-get? billing-records { carrier: carrier, billing-period: billing-period })
    ))
  )
    (asserts! (is-authorized-operator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? carrier-profiles { carrier: carrier })) ERR-CARRIER-NOT-FOUND)
    
    ;; Update billing record (simplified - would aggregate actual usage records in full implementation)
    (map-set billing-records
      { carrier: carrier, billing-period: billing-period }
      (merge current-billing {
        due-date: (+ stacks-block-height u144), ;; ~1 day in blocks
        payment-status: "pending"
      })
    )
    (ok true)
  )
)

;; Optimize network coverage
(define-public (optimize-coverage
    (area-name (string-ascii 100))
    (lat uint)
    (lng uint)
    (radius uint)
    (required-coverage uint)
    (serving-infrastructure (list 10 uint))
  )
  (let ((area-id (+ (var-get infrastructure-id-counter) u1000)))
    (asserts! (is-authorized-operator tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Calculate current coverage (simplified)
    (let ((current-coverage (/ (* (len serving-infrastructure) u100) u10)))
      (map-set coverage-optimization
        { area-id: area-id }
        {
          area-name: area-name,
          coordinates: { lat: lat, lng: lng },
          radius: radius,
          current-coverage: current-coverage,
          required-coverage: required-coverage,
          serving-infrastructure: serving-infrastructure,
          coverage-gaps: (< current-coverage required-coverage),
          optimization-score: (if (>= current-coverage required-coverage) u100 current-coverage)
        }
      )
      (ok area-id)
    )
  )
)

;; Authorize infrastructure operator
(define-public (authorize-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-operators
      { operator: operator }
      { is-authorized: true }
    )
    (ok true)
  )
)

;; Read-only functions

;; Get infrastructure status
(define-read-only (get-infrastructure-status (infrastructure-id uint))
  (map-get? infrastructure-assets { infrastructure-id: infrastructure-id })
)

;; Get capacity allocation details
(define-read-only (get-allocation-details (allocation-id uint))
  (map-get? capacity-allocations { allocation-id: allocation-id })
)

;; Get usage record
(define-read-only (get-usage-record (usage-id uint))
  (map-get? usage-records { usage-id: usage-id })
)

;; Get carrier profile
(define-read-only (get-carrier-profile (carrier principal))
  (map-get? carrier-profiles { carrier: carrier })
)

;; Get coverage optimization data
(define-read-only (get-coverage-data (area-id uint))
  (map-get? coverage-optimization { area-id: area-id })
)

;; Get billing information
(define-read-only (get-billing-info (carrier principal) (billing-period uint))
  (map-get? billing-records { carrier: carrier, billing-period: billing-period })
)

;; Get counters
(define-read-only (get-infrastructure-counter)
  (var-get infrastructure-id-counter)
)

(define-read-only (get-allocation-counter)
  (var-get allocation-id-counter)
)

(define-read-only (get-usage-counter)
  (var-get usage-record-counter)
)
