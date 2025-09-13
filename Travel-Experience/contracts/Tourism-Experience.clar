;; Decentralized Tourism Experience Analytics Platform Smart Contract
;; A comprehensive blockchain-based system for tourism destination management, visitor experience tracking,
;; and real-time analytics. Enables tourism operators to manage destinations, track visitor behavior,
;; analyze performance metrics, implement loyalty programs, and generate detailed business intelligence reports.
;; Features include automated capacity management, experience rating systems, revenue analytics, and visitor profiling.

;; Error handling constants for various operational scenarios
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-DESTINATION-INFORMATION (err u101))
(define-constant ERR-INVALID-VISITOR-INFORMATION (err u102))
(define-constant ERR-INVALID-RATING-RANGE (err u103))
(define-constant ERR-DUPLICATE-RECORD-EXISTS (err u104))
(define-constant ERR-RECORD-DOES-NOT-EXIST (err u105))
(define-constant ERR-INVALID-NUMERICAL-VALUE (err u106))
(define-constant ERR-DESTINATION-AT-FULL-CAPACITY (err u107))

;; Platform configuration and operational parameters
(define-constant platform-administrator tx-sender)
(define-constant maximum-trackable-destinations u100)
(define-constant maximum-admission-fee-allowed u1000000)
(define-constant maximum-visit-duration-limit u86400)
(define-constant loyalty-points-for-excellent-rating u10)
(define-constant loyalty-points-for-standard-rating u5)
(define-constant estimated-blocks-per-day u144)
(define-constant minimum-rating-for-bonus-points u3)

;; Platform-wide state tracking variables
(define-data-var total-registered-visitors uint u0)
(define-data-var total-active-destinations uint u0)
(define-data-var cumulative-platform-revenue uint u0)
(define-data-var active-destination-registry (list 100 uint) (list))
(define-data-var next-destination-identifier uint u1)
(define-data-var next-visit-record-identifier uint u1)

;; Comprehensive destination information storage structure
(define-map destination-management-registry
  { destination-id: uint }
  {
    business-name: (string-ascii 100),
    tourism-category: (string-ascii 50),
    physical-address: (string-ascii 100),
    entry-fee-amount: uint,
    visitor-capacity-limit: uint,
    current-visitor-count: uint,
    total-historical-visits: uint,
    total-revenue-generated: uint,
    average-visitor-rating: uint,
    number-of-ratings-received: uint,
    currently-accepting-visitors: bool,
    registration-block-height: uint
  }
)

;; Detailed visitor behavior and preference tracking
(define-map visitor-behavior-analytics
  { user-wallet-address: principal }
  {
    total-visits-completed: uint,
    total-amount-spent: uint,
    preferred-destination-types: (list 5 (string-ascii 50)),
    last-visit-block-height: uint,
    loyalty-points-balance: uint,
    account-verification-status: bool
  }
)

;; Individual visit experience and transaction records
(define-map visit-experience-database
  { visit-record-id: uint }
  {
    visitor-principal-address: principal,
    destination-visited: uint,
    visit-start-block-height: uint,
    duration-in-seconds: uint,
    payment-amount: uint,
    visitor-satisfaction-rating: uint,
    detailed-review-text: (optional (string-ascii 500))
  }
)

;; Daily operational metrics for each destination
(define-map daily-performance-tracking
  { reporting-date: uint, destination-being-tracked: uint }
  {
    visitors-served-today: uint,
    revenue-earned-today: uint,
    average-visit-duration: uint,
    average-satisfaction-score: uint
  }
)

;; Monthly aggregated business intelligence data
(define-map monthly-business-intelligence
  { report-year: uint, report-month: uint, destination-under-analysis: uint }
  {
    total-monthly-visitors: uint,
    total-monthly-revenue: uint,
    monthly-average-rating: uint,
    busiest-day-of-month: uint
  }
)

;; Validates text input meets length requirements for destination names and locations
(define-private (is-valid-destination-text (text-to-validate (string-ascii 100)))
  (and (> (len text-to-validate) u0) (<= (len text-to-validate) u100))
)

;; Validates category text input for tourism classification
(define-private (is-valid-category-text (category-to-validate (string-ascii 50)))
  (and (> (len category-to-validate) u0) (<= (len category-to-validate) u50))
)

;; Validates review text content for visitor feedback
(define-private (is-valid-review-text (review-to-validate (string-ascii 500)))
  (and (> (len review-to-validate) u0) (<= (len review-to-validate) u500))
)

;; Gets current blockchain block height for timestamp purposes
(define-private (get-current-block-timestamp)
  burn-block-height
)

;; Safely calculates average to prevent division by zero
(define-private (calculate-safe-mathematical-average (total-sum uint) (count-of-items uint))
  (if (is-eq count-of-items u0)
    u0
    (/ total-sum count-of-items)
  )
)

;; Converts block height to simplified date format for reporting
(define-private (convert-block-height-to-date (block-number uint))
  (/ block-number estimated-blocks-per-day)
)

;; Adds destination to active tracking registry for monitoring
(define-private (add-destination-to-active-registry (destination-to-track uint))
  (let ((current-registry-list (var-get active-destination-registry)))
    (match (as-max-len? (append current-registry-list destination-to-track) u100)
      updated-registry-list (begin (var-set active-destination-registry updated-registry-list) true)
      false
    )
  )
)

;; Deactivates a single destination using fold operation pattern
(define-private (deactivate-destination-operation (destination-to-deactivate uint) (operation-success-status bool))
  (begin
    (match (map-get? destination-management-registry { destination-id: destination-to-deactivate })
      found-destination-record
      (map-set destination-management-registry
        { destination-id: destination-to-deactivate }
        (merge found-destination-record { currently-accepting-visitors: false })
      )
      false
    )
    operation-success-status
  )
)

;; Reactivates a single destination using fold operation pattern
(define-private (reactivate-destination-operation (destination-to-reactivate uint) (operation-success-status bool))
  (begin
    (match (map-get? destination-management-registry { destination-id: destination-to-reactivate })
      found-destination-record
      (map-set destination-management-registry
        { destination-id: destination-to-reactivate }
        (merge found-destination-record { currently-accepting-visitors: true })
      )
      false
    )
    operation-success-status
  )
)

;; Creates new tourism destination with comprehensive validation (administrator only)
(define-public (register-new-tourism-destination 
  (business-name (string-ascii 100))
  (tourism-category (string-ascii 50))
  (physical-address (string-ascii 100))
  (entry-fee-amount uint)
  (visitor-capacity-limit uint))
  (let ((new-destination-identifier (var-get next-destination-identifier)))
    ;; Verify administrator privileges and validate all input parameters
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-destination-text business-name) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (is-valid-category-text tourism-category) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (is-valid-destination-text physical-address) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (> visitor-capacity-limit u0) ERR-INVALID-NUMERICAL-VALUE)
    (asserts! (<= entry-fee-amount maximum-admission-fee-allowed) ERR-INVALID-NUMERICAL-VALUE)
    
    ;; Initialize new destination record with default values
    (map-set destination-management-registry
      { destination-id: new-destination-identifier }
      {
        business-name: business-name,
        tourism-category: tourism-category,
        physical-address: physical-address,
        entry-fee-amount: entry-fee-amount,
        visitor-capacity-limit: visitor-capacity-limit,
        current-visitor-count: u0,
        total-historical-visits: u0,
        total-revenue-generated: u0,
        average-visitor-rating: u0,
        number-of-ratings-received: u0,
        currently-accepting-visitors: true,
        registration-block-height: (get-current-block-timestamp)
      }
    )
    
    ;; Update global state variables and tracking registry
    (var-set next-destination-identifier (+ new-destination-identifier u1))
    (var-set total-active-destinations (+ (var-get total-active-destinations) u1))
    (add-destination-to-active-registry new-destination-identifier)
    
    (ok new-destination-identifier)
  )
)

;; Records comprehensive visitor experience with analytics and loyalty program integration
(define-public (log-visitor-experience-and-feedback 
  (destination-id uint)
  (duration-in-seconds uint)
  (visitor-satisfaction-rating uint)
  (detailed-review-text (optional (string-ascii 500))))
  (let (
    (new-visit-identifier (var-get next-visit-record-identifier))
    (current-block-timestamp (get-current-block-timestamp))
    (current-date (convert-block-height-to-date current-block-timestamp))
    (destination-information (unwrap! (map-get? destination-management-registry { destination-id: destination-id }) ERR-INVALID-DESTINATION-INFORMATION))
    (visitor-profile-data (default-to 
      { total-visits-completed: u0, total-amount-spent: u0, preferred-destination-types: (list), last-visit-block-height: u0, loyalty-points-balance: u0, account-verification-status: false }
      (map-get? visitor-behavior-analytics { user-wallet-address: tx-sender })
    ))
    (required-payment-amount (get entry-fee-amount destination-information))
  )
    
    ;; Comprehensive validation of all input parameters and business rules
    (asserts! (get currently-accepting-visitors destination-information) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (<= visitor-satisfaction-rating u5) ERR-INVALID-RATING-RANGE)
    (asserts! (> visitor-satisfaction-rating u0) ERR-INVALID-RATING-RANGE)
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (<= duration-in-seconds maximum-visit-duration-limit) ERR-INVALID-NUMERICAL-VALUE)
    (asserts! (< (get current-visitor-count destination-information) (get visitor-capacity-limit destination-information)) ERR-DESTINATION-AT-FULL-CAPACITY)
    
    ;; Validate optional review content if provided
    (asserts! (match detailed-review-text
      review-content (is-valid-review-text review-content)
      true
    ) ERR-INVALID-DESTINATION-INFORMATION)
    
    ;; Store detailed visit experience record
    (map-set visit-experience-database
      { visit-record-id: new-visit-identifier }
      {
        visitor-principal-address: tx-sender,
        destination-visited: destination-id,
        visit-start-block-height: current-block-timestamp,
        duration-in-seconds: duration-in-seconds,
        payment-amount: required-payment-amount,
        visitor-satisfaction-rating: visitor-satisfaction-rating,
        detailed-review-text: detailed-review-text
      }
    )
    
    ;; Update destination metrics with new visit data and recalculate averages
    (map-set destination-management-registry
      { destination-id: destination-id }
      (merge destination-information {
        current-visitor-count: (+ (get current-visitor-count destination-information) u1),
        total-historical-visits: (+ (get total-historical-visits destination-information) u1),
        total-revenue-generated: (+ (get total-revenue-generated destination-information) required-payment-amount),
        average-visitor-rating: (calculate-safe-mathematical-average 
          (+ (* (get average-visitor-rating destination-information) (get number-of-ratings-received destination-information)) visitor-satisfaction-rating)
          (+ (get number-of-ratings-received destination-information) u1)
        ),
        number-of-ratings-received: (+ (get number-of-ratings-received destination-information) u1)
      })
    )
    
    ;; Update visitor profile with loyalty points and visit history
    (map-set visitor-behavior-analytics
      { user-wallet-address: tx-sender }
      (merge visitor-profile-data {
        total-visits-completed: (+ (get total-visits-completed visitor-profile-data) u1),
        total-amount-spent: (+ (get total-amount-spent visitor-profile-data) required-payment-amount),
        last-visit-block-height: current-block-timestamp,
        loyalty-points-balance: (+ (get loyalty-points-balance visitor-profile-data) 
          (if (> visitor-satisfaction-rating minimum-rating-for-bonus-points) loyalty-points-for-excellent-rating loyalty-points-for-standard-rating))
      })
    )
    
    ;; Update or create daily performance metrics
    (let ((existing-daily-performance (default-to 
      { visitors-served-today: u0, revenue-earned-today: u0, average-visit-duration: u0, average-satisfaction-score: u0 }
      (map-get? daily-performance-tracking { reporting-date: current-date, destination-being-tracked: destination-id })
    )))
      (map-set daily-performance-tracking
        { reporting-date: current-date, destination-being-tracked: destination-id }
        {
          visitors-served-today: (+ (get visitors-served-today existing-daily-performance) u1),
          revenue-earned-today: (+ (get revenue-earned-today existing-daily-performance) required-payment-amount),
          average-visit-duration: (calculate-safe-mathematical-average 
            (+ (* (get average-visit-duration existing-daily-performance) (get visitors-served-today existing-daily-performance)) duration-in-seconds)
            (+ (get visitors-served-today existing-daily-performance) u1)
          ),
          average-satisfaction-score: (calculate-safe-mathematical-average 
            (+ (* (get average-satisfaction-score existing-daily-performance) (get visitors-served-today existing-daily-performance)) visitor-satisfaction-rating)
            (+ (get visitors-served-today existing-daily-performance) u1)
          )
        }
      )
    )
    
    ;; Update platform-wide statistics
    (var-set next-visit-record-identifier (+ new-visit-identifier u1))
    (var-set total-registered-visitors (+ (var-get total-registered-visitors) u1))
    (var-set cumulative-platform-revenue (+ (var-get cumulative-platform-revenue) required-payment-amount))
    
    (ok new-visit-identifier)
  )
)

;; Handles visitor checkout and capacity management
(define-public (handle-visitor-departure-checkout (destination-id uint))
  (let ((destination-information (unwrap! (map-get? destination-management-registry { destination-id: destination-id }) ERR-INVALID-DESTINATION-INFORMATION)))
    ;; Validate input parameters and current occupancy
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (> (get current-visitor-count destination-information) u0) ERR-RECORD-DOES-NOT-EXIST)
    
    ;; Decrease current visitor count
    (map-set destination-management-registry
      { destination-id: destination-id }
      (merge destination-information {
        current-visitor-count: (- (get current-visitor-count destination-information) u1)
      })
    )
    
    (ok true)
  )
)

;; Updates destination operational status (administrator function)
(define-public (update-destination-operational-status (destination-id uint) (new-operational-status bool))
  (let ((destination-information (unwrap! (map-get? destination-management-registry { destination-id: destination-id }) ERR-INVALID-DESTINATION-INFORMATION)))
    ;; Verify administrator privileges and validate input
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    
    ;; Update operational status
    (map-set destination-management-registry
      { destination-id: destination-id }
      (merge destination-information { currently-accepting-visitors: new-operational-status })
    )
    
    (ok true)
  )
)

;; Grants verified status to visitor account (administrator function)
(define-public (approve-visitor-account-verification (user-wallet-address principal))
  (let ((visitor-profile-data (unwrap! (map-get? visitor-behavior-analytics { user-wallet-address: user-wallet-address }) ERR-INVALID-VISITOR-INFORMATION)))
    ;; Verify administrator privileges and validate request
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq user-wallet-address platform-administrator)) ERR-INVALID-VISITOR-INFORMATION)
    
    ;; Update verification status
    (map-set visitor-behavior-analytics
      { user-wallet-address: user-wallet-address }
      (merge visitor-profile-data { account-verification-status: true })
    )
    
    (ok true)
  )
)

;; Emergency function to deactivate all destinations for maintenance or crisis management
(define-public (emergency-shutdown-all-destinations)
  (begin
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (fold deactivate-destination-operation (var-get active-destination-registry) true)
    (ok true)
  )
)

;; Emergency function to reactivate all destinations after maintenance
(define-public (emergency-restore-all-destinations)
  (begin
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (fold reactivate-destination-operation (var-get active-destination-registry) true)
    (ok true)
  )
)

;; Retrieves comprehensive destination information including all metrics
(define-read-only (fetch-destination-complete-information (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (ok (map-get? destination-management-registry { destination-id: destination-id }))
  )
)

;; Retrieves detailed visitor profile including behavior analytics
(define-read-only (fetch-visitor-profile-information (user-wallet-address principal))
  (map-get? visitor-behavior-analytics { user-wallet-address: user-wallet-address })
)

;; Retrieves specific visit experience record with all details
(define-read-only (fetch-visit-experience-record (visit-record-id uint))
  (begin
    (asserts! (> visit-record-id u0) ERR-RECORD-DOES-NOT-EXIST)
    (ok (map-get? visit-experience-database { visit-record-id: visit-record-id }))
  )
)

;; Retrieves daily performance metrics for specific destination and date
(define-read-only (fetch-daily-performance-metrics (reporting-date uint) (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (> reporting-date u0) ERR-INVALID-NUMERICAL-VALUE)
    (ok (map-get? daily-performance-tracking { reporting-date: reporting-date, destination-being-tracked: destination-id }))
  )
)

;; Retrieves monthly business intelligence summary
(define-read-only (fetch-monthly-business-intelligence-report (report-year uint) (report-month uint) (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (asserts! (> report-year u2020) ERR-INVALID-NUMERICAL-VALUE)
    (asserts! (and (> report-month u0) (<= report-month u12)) ERR-INVALID-NUMERICAL-VALUE)
    (ok (map-get? monthly-business-intelligence { report-year: report-year, report-month: report-month, destination-under-analysis: destination-id }))
  )
)

;; Provides comprehensive platform-wide statistics and key performance indicators
(define-read-only (get-platform-wide-statistics)
  {
    total-registered-visitors: (var-get total-registered-visitors),
    total-active-destinations: (var-get total-active-destinations),
    cumulative-platform-revenue: (var-get cumulative-platform-revenue),
    next-visit-record-identifier: (var-get next-visit-record-identifier),
    next-destination-identifier: (var-get next-destination-identifier)
  }
)

;; Calculates current occupancy rate as percentage for capacity management
(define-read-only (calculate-destination-occupancy-rate (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (match (map-get? destination-management-registry { destination-id: destination-id })
      destination-information (ok (/ (* (get current-visitor-count destination-information) u100) (get visitor-capacity-limit destination-information)))
      ERR-INVALID-DESTINATION-INFORMATION
    )
  )
)

;; Determines visitor loyalty membership tier based on accumulated points
(define-read-only (calculate-visitor-loyalty-membership-tier (user-wallet-address principal))
  (match (map-get? visitor-behavior-analytics { user-wallet-address: user-wallet-address })
    visitor-profile-data 
    (let ((current-loyalty-points (get loyalty-points-balance visitor-profile-data)))
      (ok (if (>= current-loyalty-points u100)
        "platinum-tier-member"
        (if (>= current-loyalty-points u50)
          "gold-tier-member"
          (if (>= current-loyalty-points u20)
            "silver-tier-member"
            "bronze-tier-member"
          )
        )
      ))
    )
    ERR-INVALID-VISITOR-INFORMATION
  )
)

;; Computes comprehensive destination popularity score using multiple weighted factors
(define-read-only (calculate-destination-popularity-score (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (match (map-get? destination-management-registry { destination-id: destination-id })
      destination-information 
      (let (
        (visit-volume-weight (* (get total-historical-visits destination-information) u3))
        (satisfaction-quality-weight (* (get average-visitor-rating destination-information) u2))
        (revenue-performance-weight (/ (get total-revenue-generated destination-information) u1000))
      )
        (ok (+ visit-volume-weight satisfaction-quality-weight revenue-performance-weight))
      )
      ERR-INVALID-DESTINATION-INFORMATION
    )
  )
)

;; Gets destination visit count for ranking and comparison purposes
(define-read-only (get-destination-total-visit-count (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (match (map-get? destination-management-registry { destination-id: destination-id })
      destination-information (ok (get total-historical-visits destination-information))
      ERR-INVALID-DESTINATION-INFORMATION
    )
  )
)

;; Generates comprehensive business intelligence report with key performance metrics
(define-read-only (generate-comprehensive-destination-business-report (destination-id uint))
  (begin
    (asserts! (> destination-id u0) ERR-INVALID-DESTINATION-INFORMATION)
    (match (map-get? destination-management-registry { destination-id: destination-id })
      destination-information
      (ok {
        complete-destination-information: destination-information,
        current-occupancy-percentage: (unwrap-panic (calculate-destination-occupancy-rate destination-id)),
        popularity-score-rating: (unwrap-panic (calculate-destination-popularity-score destination-id)),
        average-revenue-per-visitor: (if (> (get total-historical-visits destination-information) u0)
          (/ (get total-revenue-generated destination-information) (get total-historical-visits destination-information))
          u0
        )
      })
      ERR-INVALID-DESTINATION-INFORMATION
    )
  )
)