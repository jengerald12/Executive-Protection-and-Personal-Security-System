;; Executive Protection System - Client Management and Service Delivery Contract
;; Manages client profiles, service requests, and confidentiality protocols

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-CLIENT-NOT-FOUND (err u301))
(define-constant ERR-CLIENT-EXISTS (err u302))
(define-constant ERR-INVALID-INPUT (err u303))
(define-constant ERR-SERVICE-REQUEST-NOT-FOUND (err u304))
(define-constant ERR-INVALID-CLEARANCE-LEVEL (err u305))
(define-constant ERR-CONFIDENTIALITY-BREACH (err u306))
(define-constant ERR-SERVICE-NOT-AVAILABLE (err u307))

;; Data Variables
(define-data-var next-client-id uint u1)
(define-data-var next-service-request-id uint u1)
(define-data-var next-service-record-id uint u1)
(define-data-var total-clients uint u0)
(define-data-var total-service-requests uint u0)

;; Data Maps
(define-map client-profiles
  { client-id: uint }
  {
    client-code: (string-ascii 50),
    security-clearance-level: uint,
    service-tier: (string-ascii 50),
    emergency-contacts: (list 5 (string-ascii 200)),
    special-requirements: (list 10 (string-ascii 300)),
    confidentiality-level: uint,
    status: (string-ascii 20),
    registered-by: principal,
    last-service-date: (optional uint),
    total-services: uint,
    created-at: uint,
    updated-at: uint
  }
)

(define-map service-requests
  { request-id: uint }
  {
    client-id: uint,
    service-type: (string-ascii 100),
    priority-level: uint,
    start-date: uint,
    end-date: uint,
    location: (string-ascii 200),
    description: (string-ascii 1000),
    personnel-requirements: uint,
    special-instructions: (list 10 (string-ascii 300)),
    budget-allocation: uint,
    status: (string-ascii 20),
    requested-by: principal,
    approved-by: (optional principal),
    assigned-personnel: (list 10 uint),
    created-at: uint,
    approved-at: (optional uint)
  }
)

(define-map service-delivery-records
  { record-id: uint }
  {
    request-id: uint,
    client-id: uint,
    service-start: uint,
    service-end: (optional uint),
    personnel-deployed: (list 10 uint),
    service-quality-rating: (optional uint),
    client-feedback: (optional (string-ascii 1000)),
    incidents-reported: uint,
    cost-actual: uint,
    status: (string-ascii 20),
    completed-by: (optional principal),
    completion-notes: (optional (string-ascii 500))
  }
)

(define-map confidentiality-agreements
  { client-id: uint, agreement-type: (string-ascii 50) }
  {
    agreement-level: uint,
    terms: (string-ascii 2000),
    signed-date: uint,
    expiry-date: uint,
    witness: principal,
    status: (string-ascii 20)
  }
)

(define-map access-permissions
  { client-id: uint, accessor: principal }
  {
    permission-level: uint,
    granted-by: principal,
    granted-date: uint,
    expiry-date: uint,
    access-scope: (list 10 (string-ascii 100)),
    status: (string-ascii 20)
  }
)

;; Authorization check
(define-private (is-authorized (caller principal))
  (or (is-eq caller CONTRACT-OWNER)
      (is-eq caller tx-sender)))

;; Check clearance level (1-5 scale)
(define-private (is-valid-clearance-level (level uint))
  (and (>= level u1) (<= level u5)))

;; Check confidentiality access
(define-private (has-confidentiality-access (client-id uint) (accessor principal))
  (match (map-get? access-permissions { client-id: client-id, accessor: accessor })
    permission (and
                 (is-eq (get status permission) "active")
                 (> (get expiry-date permission) block-height))
    false))

;; Register new client
(define-public (register-client
  (client-code (string-ascii 50))
  (security-clearance-level uint)
  (service-tier (string-ascii 50))
  (emergency-contacts (list 5 (string-ascii 200)))
  (special-requirements (list 10 (string-ascii 300)))
  (confidentiality-level uint))
  (let ((client-id (var-get next-client-id)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len client-code) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-clearance-level security-clearance-level) ERR-INVALID-CLEARANCE-LEVEL)
    (asserts! (is-valid-clearance-level confidentiality-level) ERR-INVALID-CLEARANCE-LEVEL)
    (asserts! (> (len service-tier) u0) ERR-INVALID-INPUT)

    ;; Create client profile
    (map-set client-profiles
      { client-id: client-id }
      {
        client-code: client-code,
        security-clearance-level: security-clearance-level,
        service-tier: service-tier,
        emergency-contacts: emergency-contacts,
        special-requirements: special-requirements,
        confidentiality-level: confidentiality-level,
        status: "active",
        registered-by: tx-sender,
        last-service-date: none,
        total-services: u0,
        created-at: block-height,
        updated-at: block-height
      })

    ;; Update counters
    (var-set next-client-id (+ client-id u1))
    (var-set total-clients (+ (var-get total-clients) u1))

    (ok client-id)))

;; Create service request
(define-public (create-service-request
  (client-id uint)
  (service-type (string-ascii 100))
  (priority-level uint)
  (start-date uint)
  (end-date uint)
  (location (string-ascii 200))
  (description (string-ascii 1000))
  (personnel-requirements uint)
  (special-instructions (list 10 (string-ascii 300)))
  (budget-allocation uint))
  (let ((request-id (var-get next-service-request-id)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? client-profiles { client-id: client-id })) ERR-CLIENT-NOT-FOUND)
    (asserts! (and (>= priority-level u1) (<= priority-level u5)) ERR-INVALID-INPUT)
    (asserts! (< start-date end-date) ERR-INVALID-INPUT)
    (asserts! (> (len service-type) u0) ERR-INVALID-INPUT)
    (asserts! (> personnel-requirements u0) ERR-INVALID-INPUT)

    ;; Create service request
    (map-set service-requests
      { request-id: request-id }
      {
        client-id: client-id,
        service-type: service-type,
        priority-level: priority-level,
        start-date: start-date,
        end-date: end-date,
        location: location,
        description: description,
        personnel-requirements: personnel-requirements,
        special-instructions: special-instructions,
        budget-allocation: budget-allocation,
        status: "pending",
        requested-by: tx-sender,
        approved-by: none,
        assigned-personnel: (list),
        created-at: block-height,
        approved-at: none
      })

    ;; Update counters
    (var-set next-service-request-id (+ request-id u1))
    (var-set total-service-requests (+ (var-get total-service-requests) u1))

    (ok request-id)))

;; Approve service request
(define-public (approve-service-request
  (request-id uint)
  (assigned-personnel (list 10 uint)))
  (let ((request (unwrap! (map-get? service-requests { request-id: request-id }) ERR-SERVICE-REQUEST-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status request) "pending") ERR-INVALID-INPUT)
    (asserts! (>= (len assigned-personnel) (get personnel-requirements request)) ERR-INVALID-INPUT)

    (map-set service-requests
      { request-id: request-id }
      (merge request {
        status: "approved",
        approved-by: (some tx-sender),
        assigned-personnel: assigned-personnel,
        approved-at: (some block-height)
      }))

    (ok true)))

;; Start service delivery
(define-public (start-service-delivery
  (request-id uint)
  (personnel-deployed (list 10 uint)))
  (let ((request (unwrap! (map-get? service-requests { request-id: request-id }) ERR-SERVICE-REQUEST-NOT-FOUND))
        (record-id (var-get next-service-record-id)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status request) "approved") ERR-INVALID-INPUT)

    ;; Create service delivery record
    (map-set service-delivery-records
      { record-id: record-id }
      {
        request-id: request-id,
        client-id: (get client-id request),
        service-start: block-height,
        service-end: none,
        personnel-deployed: personnel-deployed,
        service-quality-rating: none,
        client-feedback: none,
        incidents-reported: u0,
        cost-actual: u0,
        status: "in-progress",
        completed-by: none,
        completion-notes: none
      })

    ;; Update request status
    (map-set service-requests
      { request-id: request-id }
      (merge request { status: "in-progress" }))

    ;; Update counter
    (var-set next-service-record-id (+ record-id u1))

    (ok record-id)))

;; Complete service delivery
(define-public (complete-service-delivery
  (record-id uint)
  (service-quality-rating uint)
  (client-feedback (string-ascii 1000))
  (incidents-reported uint)
  (cost-actual uint)
  (completion-notes (string-ascii 500)))
  (let ((record (unwrap! (map-get? service-delivery-records { record-id: record-id }) ERR-SERVICE-REQUEST-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status record) "in-progress") ERR-INVALID-INPUT)
    (asserts! (and (>= service-quality-rating u1) (<= service-quality-rating u10)) ERR-INVALID-INPUT)

    ;; Update service record
    (map-set service-delivery-records
      { record-id: record-id }
      (merge record {
        service-end: (some block-height),
        service-quality-rating: (some service-quality-rating),
        client-feedback: (some client-feedback),
        incidents-reported: incidents-reported,
        cost-actual: cost-actual,
        status: "completed",
        completed-by: (some tx-sender),
        completion-notes: (some completion-notes)
      }))

    ;; Update client profile
    (let ((client-id (get client-id record))
          (client (unwrap! (map-get? client-profiles { client-id: client-id }) ERR-CLIENT-NOT-FOUND)))
      (map-set client-profiles
        { client-id: client-id }
        (merge client {
          last-service-date: (some block-height),
          total-services: (+ (get total-services client) u1),
          updated-at: block-height
        })))

    (ok true)))

;; Create confidentiality agreement
(define-public (create-confidentiality-agreement
  (client-id uint)
  (agreement-type (string-ascii 50))
  (agreement-level uint)
  (terms (string-ascii 2000))
  (expiry-date uint)
  (witness principal))
  (begin
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? client-profiles { client-id: client-id })) ERR-CLIENT-NOT-FOUND)
    (asserts! (is-valid-clearance-level agreement-level) ERR-INVALID-CLEARANCE-LEVEL)
    (asserts! (> expiry-date block-height) ERR-INVALID-INPUT)

    (map-set confidentiality-agreements
      { client-id: client-id, agreement-type: agreement-type }
      {
        agreement-level: agreement-level,
        terms: terms,
        signed-date: block-height,
        expiry-date: expiry-date,
        witness: witness,
        status: "active"
      })

    (ok true)))

;; Grant access permission
(define-public (grant-access-permission
  (client-id uint)
  (accessor principal)
  (permission-level uint)
  (expiry-date uint)
  (access-scope (list 10 (string-ascii 100))))
  (begin
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? client-profiles { client-id: client-id })) ERR-CLIENT-NOT-FOUND)
    (asserts! (is-valid-clearance-level permission-level) ERR-INVALID-CLEARANCE-LEVEL)
    (asserts! (> expiry-date block-height) ERR-INVALID-INPUT)

    (map-set access-permissions
      { client-id: client-id, accessor: accessor }
      {
        permission-level: permission-level,
        granted-by: tx-sender,
        granted-date: block-height,
        expiry-date: expiry-date,
        access-scope: access-scope,
        status: "active"
      })

    (ok true)))

;; Update client status
(define-public (update-client-status
  (client-id uint)
  (new-status (string-ascii 20)))
  (let ((client (unwrap! (map-get? client-profiles { client-id: client-id }) ERR-CLIENT-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len new-status) u0) ERR-INVALID-INPUT)

    (map-set client-profiles
      { client-id: client-id }
      (merge client {
        status: new-status,
        updated-at: block-height
      }))

    (ok true)))

;; Read-only functions

;; Get client profile (with confidentiality check)
(define-read-only (get-client-profile (client-id uint))
  (if (or (is-authorized tx-sender) (has-confidentiality-access client-id tx-sender))
    (map-get? client-profiles { client-id: client-id })
    none))

;; Get service request
(define-read-only (get-service-request (request-id uint))
  (map-get? service-requests { request-id: request-id }))

;; Get service delivery record
(define-read-only (get-service-delivery-record (record-id uint))
  (map-get? service-delivery-records { record-id: record-id }))

;; Get confidentiality agreement
(define-read-only (get-confidentiality-agreement (client-id uint) (agreement-type (string-ascii 50)))
  (map-get? confidentiality-agreements { client-id: client-id, agreement-type: agreement-type }))

;; Get access permission
(define-read-only (get-access-permission (client-id uint) (accessor principal))
  (map-get? access-permissions { client-id: client-id, accessor: accessor }))

;; Get total clients
(define-read-only (get-total-clients)
  (var-get total-clients))

;; Get total service requests
(define-read-only (get-total-service-requests)
  (var-get total-service-requests))

;; Check if client is active
(define-read-only (is-client-active (client-id uint))
  (match (map-get? client-profiles { client-id: client-id })
    client (is-eq (get status client) "active")
    false))

;; Get next client ID
(define-read-only (get-next-client-id)
  (var-get next-client-id))

;; Get next service request ID
(define-read-only (get-next-service-request-id)
  (var-get next-service-request-id))

;; Get next service record ID
(define-read-only (get-next-service-record-id)
  (var-get next-service-record-id))
