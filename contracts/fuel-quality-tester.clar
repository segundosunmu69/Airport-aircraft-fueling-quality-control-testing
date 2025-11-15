;; Fuel Quality Tester
;; Aviation safety platform for fuel quality control and contamination testing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-failed-quality (err u105))
(define-constant err-action-incomplete (err u106))

;; Data Variables
(define-data-var tank-id-nonce uint u0)
(define-data-var sample-id-nonce uint u0)
(define-data-var test-id-nonce uint u0)
(define-data-var action-id-nonce uint u0)
(define-data-var batch-id-nonce uint u0)

;; Data Maps

;; Fuel Tanks
(define-map fuel-tanks
    { tank-id: uint }
    {
        tank-name: (string-ascii 100),
        capacity-gallons: uint,
        fuel-type: (string-ascii 50),
        location: (string-ascii 100),
        installation-date: (string-ascii 10),
        last-inspection: (string-ascii 10),
        status: (string-ascii 20),
        manager: principal,
        registered-at: uint
    }
)

;; Fuel Samples
(define-map fuel-samples
    { sample-id: uint }
    {
        tank-id: uint,
        batch-number: (string-ascii 50),
        sample-location: (string-ascii 100),
        sample-date: (string-ascii 10),
        sample-time: (string-ascii 8),
        temperature-f: uint,
        sample-volume-ml: uint,
        collected-by: principal,
        collected-at: uint
    }
)

;; Contamination Tests
(define-map contamination-tests
    { test-id: uint }
    {
        sample-id: uint,
        test-type: (string-ascii 50),
        test-method: (string-ascii 100),
        water-content-ppm: uint,
        particulate-count: uint,
        microbial-growth: bool,
        color-appearance: (string-ascii 50),
        test-result: (string-ascii 20),
        pass-fail: bool,
        tested-by: principal,
        tested-at: uint
    }
)

;; Quality Assessments
(define-map quality-assessments
    { assessment-id: uint }
    {
        test-id: uint,
        sample-id: uint,
        overall-quality: (string-ascii 20),
        meets-standards: bool,
        critical-issues: (string-ascii 500),
        recommendations: (string-ascii 500),
        requires-action: bool,
        assessed-by: principal,
        assessed-at: uint
    }
)

;; Corrective Actions
(define-map corrective-actions
    { action-id: uint }
    {
        test-id: uint,
        tank-id: uint,
        action-type: (string-ascii 50),
        description: (string-ascii 500),
        priority: (string-ascii 20),
        status: (string-ascii 20),
        initiated-by: principal,
        initiated-at: uint,
        completed-by: principal,
        completed-at: uint,
        resolution-notes: (string-ascii 500)
    }
)

;; Fuel Batches
(define-map fuel-batches
    { batch-id: uint }
    {
        batch-number: (string-ascii 50),
        tank-id: uint,
        supplier: (string-ascii 100),
        delivery-date: (string-ascii 10),
        volume-gallons: uint,
        certification-status: (string-ascii 20),
        certified-by: principal,
        certified-at: uint
    }
)

;; Tank Lookup
(define-map tank-lookup
    { manager: principal, tank-name: (string-ascii 100) }
    { tank-id: uint }
)

;; Private Functions

(define-private (is-tank-authorized (tank-id uint) (caller principal))
    (match (map-get? fuel-tanks { tank-id: tank-id })
        tank (or (is-eq caller (get manager tank)) (is-eq caller contract-owner))
        false
    )
)

;; Public Functions

;; Register Fuel Tank
(define-public (register-fuel-tank
    (tank-name (string-ascii 100))
    (capacity-gallons uint)
    (fuel-type (string-ascii 50))
    (location (string-ascii 100))
    (installation-date (string-ascii 10))
    (last-inspection (string-ascii 10)))
    (let
        (
            (new-tank-id (+ (var-get tank-id-nonce) u1))
        )
        (asserts! (> (len tank-name) u0) err-invalid-input)
        (asserts! (> capacity-gallons u0) err-invalid-input)
        
        (map-set fuel-tanks
            { tank-id: new-tank-id }
            {
                tank-name: tank-name,
                capacity-gallons: capacity-gallons,
                fuel-type: fuel-type,
                location: location,
                installation-date: installation-date,
                last-inspection: last-inspection,
                status: "active",
                manager: tx-sender,
                registered-at: block-height
            }
        )
        
        (map-set tank-lookup
            { manager: tx-sender, tank-name: tank-name }
            { tank-id: new-tank-id }
        )
        
        (var-set tank-id-nonce new-tank-id)
        (ok new-tank-id)
    )
)

;; Collect Fuel Sample
(define-public (collect-fuel-sample
    (tank-id uint)
    (batch-number (string-ascii 50))
    (sample-location (string-ascii 100))
    (sample-date (string-ascii 10))
    (sample-time (string-ascii 8))
    (temperature-f uint)
    (sample-volume-ml uint))
    (let
        (
            (new-sample-id (+ (var-get sample-id-nonce) u1))
        )
        (asserts! (is-tank-authorized tank-id tx-sender) err-unauthorized)
        (asserts! (> (len batch-number) u0) err-invalid-input)
        
        (map-set fuel-samples
            { sample-id: new-sample-id }
            {
                tank-id: tank-id,
                batch-number: batch-number,
                sample-location: sample-location,
                sample-date: sample-date,
                sample-time: sample-time,
                temperature-f: temperature-f,
                sample-volume-ml: sample-volume-ml,
                collected-by: tx-sender,
                collected-at: block-height
            }
        )
        
        (var-set sample-id-nonce new-sample-id)
        (ok new-sample-id)
    )
)

;; Record Contamination Test
(define-public (record-contamination-test
    (sample-id uint)
    (test-type (string-ascii 50))
    (test-method (string-ascii 100))
    (water-content-ppm uint)
    (particulate-count uint)
    (microbial-growth bool)
    (color-appearance (string-ascii 50))
    (pass-fail bool))
    (let
        (
            (new-test-id (+ (var-get test-id-nonce) u1))
            (sample (unwrap! (map-get? fuel-samples { sample-id: sample-id }) err-not-found))
            (test-result (if pass-fail "pass" "fail"))
        )
        (asserts! (is-tank-authorized (get tank-id sample) tx-sender) err-unauthorized)
        (asserts! (> (len test-type) u0) err-invalid-input)
        
        (map-set contamination-tests
            { test-id: new-test-id }
            {
                sample-id: sample-id,
                test-type: test-type,
                test-method: test-method,
                water-content-ppm: water-content-ppm,
                particulate-count: particulate-count,
                microbial-growth: microbial-growth,
                color-appearance: color-appearance,
                test-result: test-result,
                pass-fail: pass-fail,
                tested-by: tx-sender,
                tested-at: block-height
            }
        )
        
        (var-set test-id-nonce new-test-id)
        (ok new-test-id)
    )
)

;; Assess Fuel Quality
(define-public (assess-fuel-quality
    (test-id uint)
    (overall-quality (string-ascii 20))
    (meets-standards bool)
    (critical-issues (string-ascii 500))
    (recommendations (string-ascii 500))
    (requires-action bool))
    (let
        (
            (test (unwrap! (map-get? contamination-tests { test-id: test-id }) err-not-found))
            (sample (unwrap! (map-get? fuel-samples { sample-id: (get sample-id test) }) err-not-found))
        )
        (asserts! (is-tank-authorized (get tank-id sample) tx-sender) err-unauthorized)
        
        (map-set quality-assessments
            { assessment-id: test-id }
            {
                test-id: test-id,
                sample-id: (get sample-id test),
                overall-quality: overall-quality,
                meets-standards: meets-standards,
                critical-issues: critical-issues,
                recommendations: recommendations,
                requires-action: requires-action,
                assessed-by: tx-sender,
                assessed-at: block-height
            }
        )
        (ok true)
    )
)

;; Initiate Corrective Action
(define-public (initiate-corrective-action
    (test-id uint)
    (tank-id uint)
    (action-type (string-ascii 50))
    (description (string-ascii 500))
    (priority (string-ascii 20)))
    (let
        (
            (new-action-id (+ (var-get action-id-nonce) u1))
        )
        (asserts! (is-tank-authorized tank-id tx-sender) err-unauthorized)
        (asserts! (> (len action-type) u0) err-invalid-input)
        
        (map-set corrective-actions
            { action-id: new-action-id }
            {
                test-id: test-id,
                tank-id: tank-id,
                action-type: action-type,
                description: description,
                priority: priority,
                status: "open",
                initiated-by: tx-sender,
                initiated-at: block-height,
                completed-by: tx-sender,
                completed-at: u0,
                resolution-notes: ""
            }
        )
        
        (var-set action-id-nonce new-action-id)
        (ok new-action-id)
    )
)

;; Complete Corrective Action
(define-public (complete-corrective-action
    (action-id uint)
    (resolution-notes (string-ascii 500)))
    (let
        (
            (action (unwrap! (map-get? corrective-actions { action-id: action-id }) err-not-found))
        )
        (asserts! (is-tank-authorized (get tank-id action) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status action) "open") err-action-incomplete)
        
        (map-set corrective-actions
            { action-id: action-id }
            (merge action {
                status: "completed",
                completed-by: tx-sender,
                completed-at: block-height,
                resolution-notes: resolution-notes
            })
        )
        (ok true)
    )
)

;; Certify Fuel Batch
(define-public (certify-fuel-batch
    (batch-number (string-ascii 50))
    (tank-id uint)
    (supplier (string-ascii 100))
    (delivery-date (string-ascii 10))
    (volume-gallons uint))
    (let
        (
            (new-batch-id (+ (var-get batch-id-nonce) u1))
        )
        (asserts! (is-tank-authorized tank-id tx-sender) err-unauthorized)
        (asserts! (> (len batch-number) u0) err-invalid-input)
        
        (map-set fuel-batches
            { batch-id: new-batch-id }
            {
                batch-number: batch-number,
                tank-id: tank-id,
                supplier: supplier,
                delivery-date: delivery-date,
                volume-gallons: volume-gallons,
                certification-status: "certified",
                certified-by: tx-sender,
                certified-at: block-height
            }
        )
        
        (var-set batch-id-nonce new-batch-id)
        (ok new-batch-id)
    )
)

;; Update Tank Status
(define-public (update-tank-status (tank-id uint) (new-status (string-ascii 20)))
    (let
        (
            (tank (unwrap! (map-get? fuel-tanks { tank-id: tank-id }) err-not-found))
        )
        (asserts! (is-tank-authorized tank-id tx-sender) err-unauthorized)
        
        (map-set fuel-tanks
            { tank-id: tank-id }
            (merge tank { status: new-status })
        )
        (ok true)
    )
)

;; Read-only Functions

;; Get Fuel Tank
(define-read-only (get-fuel-tank (tank-id uint))
    (ok (map-get? fuel-tanks { tank-id: tank-id }))
)

;; Get Fuel Sample
(define-read-only (get-fuel-sample (sample-id uint))
    (ok (map-get? fuel-samples { sample-id: sample-id }))
)

;; Get Contamination Test
(define-read-only (get-contamination-test (test-id uint))
    (ok (map-get? contamination-tests { test-id: test-id }))
)

;; Get Quality Assessment
(define-read-only (get-quality-assessment (assessment-id uint))
    (ok (map-get? quality-assessments { assessment-id: assessment-id }))
)

;; Get Corrective Action
(define-read-only (get-corrective-action (action-id uint))
    (ok (map-get? corrective-actions { action-id: action-id }))
)

;; Get Fuel Batch
(define-read-only (get-fuel-batch (batch-id uint))
    (ok (map-get? fuel-batches { batch-id: batch-id }))
)

;; Get Tank by Lookup
(define-read-only (get-tank-by-lookup (manager principal) (tank-name (string-ascii 100)))
    (ok (map-get? tank-lookup { manager: manager, tank-name: tank-name }))
)

;; Get Current Nonces
(define-read-only (get-nonces)
    (ok {
        tank-id-nonce: (var-get tank-id-nonce),
        sample-id-nonce: (var-get sample-id-nonce),
        test-id-nonce: (var-get test-id-nonce),
        action-id-nonce: (var-get action-id-nonce),
        batch-id-nonce: (var-get batch-id-nonce)
    })
)

