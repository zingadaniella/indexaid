;; IndexAid - Blockchain Poverty Index Contract
;; A decentralized system for tracking regional development indicators and poverty metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-region-exists (err u102))
(define-constant err-region-not-found (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-invalid-population (err u105))
(define-constant err-provider-exists (err u106))
(define-constant err-provider-not-found (err u107))
(define-constant err-no-records (err u108))
(define-constant err-invalid-indicator (err u109))

;; Data Variables
(define-data-var region-counter uint u0)
(define-data-var record-counter uint u0)
(define-data-var provider-counter uint u0)

;; Data Maps

;; Regional information storage
(define-map regions
  { region-id: uint }
  {
    name: (string-ascii 100),
    country: (string-ascii 50),
    population: uint,
    area-sq-km: uint,
    registered-at: uint,
    registered-by: principal,
    active: bool
  }
)

;; Development indicators for each region
(define-map regional-indicators
  { region-id: uint }
  {
    economic-score: uint,
    health-score: uint,
    education-score: uint,
    infrastructure-score: uint,
    food-security-score: uint,
    composite-index: uint,
    last-updated: uint,
    update-count: uint
  }
)

;; Historical records of metric updates
(define-map metric-records
  { record-id: uint }
  {
    region-id: uint,
    indicator-type: (string-ascii 30),
    score: uint,
    timestamp: uint,
    provider: principal,
    notes: (string-ascii 200)
  }
)

;; Authorized data providers
(define-map data-providers
  { provider: principal }
  {
    provider-id: uint,
    organization: (string-ascii 100),
    authorized: bool,
    total-submissions: uint,
    registered-at: uint
  }
)

;; Provider ID lookup
(define-map provider-ids
  { provider-id: uint }
  { provider: principal }
)

;; Regional record tracking
(define-map region-records
  { region-id: uint, record-index: uint }
  { record-id: uint }
)

(define-map region-record-counts
  { region-id: uint }
  { count: uint }
)

;; Read-only functions

;; Get region information
(define-read-only (get-region (region-id uint))
  (map-get? regions { region-id: region-id })
)

;; Get regional indicators
(define-read-only (get-regional-indicators (region-id uint))
  (map-get? regional-indicators { region-id: region-id })
)

;; Get metric record
(define-read-only (get-metric-record (record-id uint))
  (map-get? metric-records { record-id: record-id })
)

;; Get data provider info
(define-read-only (get-data-provider (provider principal))
  (map-get? data-providers { provider: provider })
)

;; Get total regions
(define-read-only (get-region-count)
  (ok (var-get region-counter))
)

;; Get total records
(define-read-only (get-record-count)
  (ok (var-get record-counter))
)

;; Get total providers
(define-read-only (get-provider-count)
  (ok (var-get provider-counter))
)

;; Check if provider is authorized
(define-read-only (is-authorized-provider (provider principal))
  (match (map-get? data-providers { provider: provider })
    provider-data (ok (get authorized provider-data))
    (ok false)
  )
)

;; Get region record by index
(define-read-only (get-region-record-at-index (region-id uint) (record-index uint))
  (match (map-get? region-records { region-id: region-id, record-index: record-index })
    record-ref (map-get? metric-records { record-id: (get record-id record-ref) })
    none
  )
)

;; Get region record count
(define-read-only (get-region-record-count (region-id uint))
  (match (map-get? region-record-counts { region-id: region-id })
    count-data (ok (get count count-data))
    (ok u0)
  )
)

;; Calculate poverty level based on composite index (0-100 scale)
(define-read-only (calculate-poverty-level (region-id uint))
  (match (map-get? regional-indicators { region-id: region-id })
    indicators 
      (let ((composite (get composite-index indicators)))
        (if (>= composite u80)
          (ok "low-poverty")
          (if (>= composite u50)
            (ok "moderate-poverty")
            (if (>= composite u20)
              (ok "high-poverty")
              (ok "extreme-poverty")
            )
          )
        )
      )
    err-region-not-found
  )
)

;; Public functions

;; Register a new region
(define-public (register-region 
    (name (string-ascii 100))
    (country (string-ascii 50))
    (population uint)
    (area-sq-km uint)
  )
  (let
    (
      (new-region-id (+ (var-get region-counter) u1))
    )
    (asserts! (> population u0) err-invalid-population)
    (asserts! (is-none (map-get? regions { region-id: new-region-id })) err-region-exists)
    
    (map-set regions
      { region-id: new-region-id }
      {
        name: name,
        country: country,
        population: population,
        area-sq-km: area-sq-km,
        registered-at: burn-block-height,
        registered-by: tx-sender,
        active: true
      }
    )
    
    (map-set regional-indicators
      { region-id: new-region-id }
      {
        economic-score: u0,
        health-score: u0,
        education-score: u0,
        infrastructure-score: u0,
        food-security-score: u0,
        composite-index: u0,
        last-updated: burn-block-height,
        update-count: u0
      }
    )
    
    (map-set region-record-counts
      { region-id: new-region-id }
      { count: u0 }
    )
    
    (var-set region-counter new-region-id)
    (ok new-region-id)
  )
)

;; Register a data provider
(define-public (register-data-provider 
    (provider principal)
    (organization (string-ascii 100))
  )
  (let
    (
      (new-provider-id (+ (var-get provider-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? data-providers { provider: provider })) err-provider-exists)
    
    (map-set data-providers
      { provider: provider }
      {
        provider-id: new-provider-id,
        organization: organization,
        authorized: true,
        total-submissions: u0,
        registered-at: burn-block-height
      }
    )
    
    (map-set provider-ids
      { provider-id: new-provider-id }
      { provider: provider }
    )
    
    (var-set provider-counter new-provider-id)
    (ok new-provider-id)
  )
)

;; Update a specific indicator for a region
(define-public (update-indicator
    (region-id uint)
    (indicator-type (string-ascii 30))
    (score uint)
    (notes (string-ascii 200))
  )
  (let
    (
      (provider-data (unwrap! (map-get? data-providers { provider: tx-sender }) err-not-authorized))
      (region-data (unwrap! (map-get? regions { region-id: region-id }) err-region-not-found))
      (indicators (unwrap! (map-get? regional-indicators { region-id: region-id }) err-region-not-found))
      (new-record-id (+ (var-get record-counter) u1))
      (current-record-count (default-to u0 (get count (map-get? region-record-counts { region-id: region-id }))))
    )
    (asserts! (get authorized provider-data) err-not-authorized)
    (asserts! (<= score u100) err-invalid-score)
    (asserts! (get active region-data) err-region-not-found)
    
    ;; Create metric record
    (map-set metric-records
      { record-id: new-record-id }
      {
        region-id: region-id,
        indicator-type: indicator-type,
        score: score,
        timestamp: burn-block-height,
        provider: tx-sender,
        notes: notes
      }
    )
    
    ;; Link record to region
    (map-set region-records
      { region-id: region-id, record-index: current-record-count }
      { record-id: new-record-id }
    )
    
    (map-set region-record-counts
      { region-id: region-id }
      { count: (+ current-record-count u1) }
    )
    
    ;; Update provider submission count
    (map-set data-providers
      { provider: tx-sender }
      (merge provider-data { total-submissions: (+ (get total-submissions provider-data) u1) })
    )
    
    (var-set record-counter new-record-id)
    
    ;; Update the specific indicator and recalculate composite
    (update-regional-indicator region-id indicator-type score indicators)
    
    (ok new-record-id)
  )
)

;; Private helper to update regional indicators
(define-private (update-regional-indicator
    (region-id uint)
    (indicator-type (string-ascii 30))
    (score uint)
    (current-indicators (tuple 
      (economic-score uint)
      (health-score uint)
      (education-score uint)
      (infrastructure-score uint)
      (food-security-score uint)
      (composite-index uint)
      (last-updated uint)
      (update-count uint)
    ))
  )
  (let
    (
      (new-economic (if (is-eq indicator-type "economic") score (get economic-score current-indicators)))
      (new-health (if (is-eq indicator-type "health") score (get health-score current-indicators)))
      (new-education (if (is-eq indicator-type "education") score (get education-score current-indicators)))
      (new-infrastructure (if (is-eq indicator-type "infrastructure") score (get infrastructure-score current-indicators)))
      (new-food-security (if (is-eq indicator-type "food-security") score (get food-security-score current-indicators)))
      (new-composite (/ (+ new-economic new-health new-education new-infrastructure new-food-security) u5))
    )
    
    (map-set regional-indicators
      { region-id: region-id }
      {
        economic-score: new-economic,
        health-score: new-health,
        education-score: new-education,
        infrastructure-score: new-infrastructure,
        food-security-score: new-food-security,
        composite-index: new-composite,
        last-updated: burn-block-height,
        update-count: (+ (get update-count current-indicators) u1)
      }
    )
    
    true
  )
)

;; Deactivate a region
(define-public (deactivate-region (region-id uint))
  (let
    (
      (region-data (unwrap! (map-get? regions { region-id: region-id }) err-region-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active region-data) err-region-not-found)
    
    (map-set regions
      { region-id: region-id }
      (merge region-data { active: false })
    )
    
    (ok true)
  )
)

;; Revoke provider authorization
(define-public (revoke-provider (provider principal))
  (let
    (
      (provider-data (unwrap! (map-get? data-providers { provider: provider }) err-provider-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set data-providers
      { provider: provider }
      (merge provider-data { authorized: false })
    )
    
    (ok true)
  )
)

;; Restore provider authorization
(define-public (restore-provider (provider principal))
  (let
    (
      (provider-data (unwrap! (map-get? data-providers { provider: provider }) err-provider-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set data-providers
      { provider: provider }
      (merge provider-data { authorized: true })
    )
    
    (ok true)
  )
)

;; Update region population (for demographic changes)
(define-public (update-region-population (region-id uint) (new-population uint))
  (let
    (
      (region-data (unwrap! (map-get? regions { region-id: region-id }) err-region-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-population u0) err-invalid-population)
    
    (map-set regions
      { region-id: region-id }
      (merge region-data { population: new-population })
    )
    
    (ok true)
  )
)

