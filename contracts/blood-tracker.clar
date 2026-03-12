;; BloodNet - Blockchain Blood Logistics System
;; A comprehensive smart contract for tracking blood donations through the supply chain

;; Error codes
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-UNAUTHORIZED (err u403))
(define-constant ERR-INVALID-STATUS (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-EXPIRED (err u410))
(define-constant ERR-INVALID-BLOOD-TYPE (err u422))
(define-constant ERR-ALLOCATION-FAILED (err u500))
(define-constant ERR-INVALID-QUANTITY (err u422))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u401))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-SUPPLY u1000000)
(define-constant SECONDS-PER-DAY u86400)
(define-constant BLOOD-SHELF-LIFE-DAYS u42) ;; 42 days shelf life for whole blood

;; Blood types
(define-constant BLOOD-TYPE-A-POS u1)
(define-constant BLOOD-TYPE-A-NEG u2)
(define-constant BLOOD-TYPE-B-POS u3)
(define-constant BLOOD-TYPE-B-NEG u4)
(define-constant BLOOD-TYPE-AB-POS u5)
(define-constant BLOOD-TYPE-AB-NEG u6)
(define-constant BLOOD-TYPE-O-POS u7)
(define-constant BLOOD-TYPE-O-NEG u8)

;; Blood unit status
(define-constant STATUS-COLLECTED u1)
(define-constant STATUS-TESTED u2)
(define-constant STATUS-PROCESSED u3)
(define-constant STATUS-AVAILABLE u4)
(define-constant STATUS-ALLOCATED u5)
(define-constant STATUS-USED u6)
(define-constant STATUS-EXPIRED u7)
(define-constant STATUS-RECALLED u8)

;; User roles
(define-constant ROLE-ADMIN u1)
(define-constant ROLE-BLOOD-BANK u2)
(define-constant ROLE-HOSPITAL u3)
(define-constant ROLE-TECHNICIAN u4)

;; Data structures
(define-map blood-units
  { unit-id: uint }
  {
    donor-hash: (buff 32),
    blood-type: uint,
    collection-date: uint,
    expiration-date: uint,
    status: uint,
    location: (string-ascii 100),
    volume-ml: uint,
    collector: principal,
    current-holder: principal,
    test-results: (optional {
      hiv: bool,
      hepatitis-b: bool,
      hepatitis-c: bool,
      syphilis: bool,
      tested-by: principal,
      test-date: uint
    }),
    quality-score: uint,
    metadata: (string-ascii 200)
  }
)

(define-map user-roles
  { user: principal }
  { role: uint, authorized: bool }
)

(define-map blood-bank-inventory
  { blood-bank: principal, blood-type: uint }
  { available-units: uint, total-units: uint }
)

(define-map allocation-records
  { allocation-id: uint }
  {
    unit-id: uint,
    hospital: principal,
    allocated-by: principal,
    allocation-date: uint,
    urgency-level: uint,
    patient-id-hash: (buff 32)
  }
)

(define-map usage-records
  { unit-id: uint }
  {
    hospital: principal,
    used-by: principal,
    usage-date: uint,
    patient-outcome: uint,
    notes: (string-ascii 200)
  }
)

;; Data vars
(define-data-var next-unit-id uint u1)
(define-data-var next-allocation-id uint u1)
(define-data-var total-donations uint u0)
(define-data-var total-transfusions uint u0)
(define-data-var contract-paused bool false)

;; Authorization functions
(define-private (is-authorized (user principal) (required-role uint))
  (let ((user-info (map-get? user-roles { user: user })))
    (match user-info
      role-data (and (get authorized role-data) 
                     (or (is-eq (get role role-data) ROLE-ADMIN)
                         (is-eq (get role role-data) required-role)))
      false
    )
  )
)

(define-private (is-contract-owner (user principal))
  (is-eq user CONTRACT-OWNER)
)

(define-private (is-valid-blood-type (blood-type uint))
  (and (>= blood-type u1) (<= blood-type u8))
)

(define-private (is-valid-status (status uint))
  (and (>= status u1) (<= status u8))
)

(define-private (calculate-expiration-date (collection-date uint))
  (+ collection-date BLOOD-SHELF-LIFE-DAYS)
)

(define-private (is-unit-expired (unit-id uint))
  (let ((unit-info (map-get? blood-units { unit-id: unit-id })))
    (match unit-info
      unit (> stacks-block-height (get expiration-date unit))
      false
    )
  )
)

;; Admin functions
(define-public (initialize-contract)
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (map-set user-roles { user: CONTRACT-OWNER } { role: ROLE-ADMIN, authorized: true })
    (ok true)
  )
)

(define-public (set-user-role (user principal) (role uint))
  (begin
    (asserts! (is-authorized tx-sender ROLE-ADMIN) ERR-UNAUTHORIZED)
    (asserts! (and (>= role u1) (<= role u4)) ERR-INVALID-STATUS)
    (map-set user-roles { user: user } { role: role, authorized: true })
    (ok true)
  )
)

(define-public (revoke-user-authorization (user principal))
  (begin
    (asserts! (is-authorized tx-sender ROLE-ADMIN) ERR-UNAUTHORIZED)
    (match (map-get? user-roles { user: user })
      user-info (begin
                  (map-set user-roles { user: user } { role: (get role user-info), authorized: false })
                  (ok true)
                )
      ERR-NOT-FOUND
    )
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-authorized tx-sender ROLE-ADMIN) ERR-UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-authorized tx-sender ROLE-ADMIN) ERR-UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Core blood tracking functions
(define-public (register-donation (donor-hash (buff 32)) 
                                  (blood-type uint)
                                  (volume-ml uint)
                                  (location (string-ascii 100))
                                  (metadata (string-ascii 200)))
  (let ((unit-id (var-get next-unit-id))
        (collection-date stacks-block-height)
        (expiration-date (calculate-expiration-date collection-date)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
      (asserts! (is-authorized tx-sender ROLE-BLOOD-BANK) ERR-UNAUTHORIZED)
      (asserts! (is-valid-blood-type blood-type) ERR-INVALID-BLOOD-TYPE)
      (asserts! (> volume-ml u0) ERR-INVALID-QUANTITY)
      (asserts! (< (var-get total-donations) MAX-SUPPLY) ERR-ALLOCATION-FAILED)
      
      (map-set blood-units
        { unit-id: unit-id }
        {
          donor-hash: donor-hash,
          blood-type: blood-type,
          collection-date: collection-date,
          expiration-date: expiration-date,
          status: STATUS-COLLECTED,
          location: location,
          volume-ml: volume-ml,
          collector: tx-sender,
          current-holder: tx-sender,
          test-results: none,
          quality-score: u0,
          metadata: metadata
        }
      )
      
      (var-set next-unit-id (+ unit-id u1))
      (var-set total-donations (+ (var-get total-donations) u1))
      
      ;; Update blood bank inventory
      (let ((current-inventory (default-to { available-units: u0, total-units: u0 }
                                          (map-get? blood-bank-inventory { blood-bank: tx-sender, blood-type: blood-type }))))
        (map-set blood-bank-inventory
          { blood-bank: tx-sender, blood-type: blood-type }
          { available-units: (get available-units current-inventory),
            total-units: (+ (get total-units current-inventory) u1) }
        )
      )
      
      (ok unit-id)
    )
  )
)

(define-public (update-status (unit-id uint) (new-status uint) (new-location (string-ascii 100)))
  (let ((unit-info (unwrap! (map-get? blood-units { unit-id: unit-id }) ERR-NOT-FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
      (asserts! (or (is-authorized tx-sender ROLE-BLOOD-BANK)
                    (is-authorized tx-sender ROLE-HOSPITAL)
                    (is-authorized tx-sender ROLE-TECHNICIAN)) ERR-UNAUTHORIZED)
      (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
      (asserts! (not (is-unit-expired unit-id)) ERR-EXPIRED)
      
      (map-set blood-units
        { unit-id: unit-id }
        (merge unit-info {
          status: new-status,
          location: new-location,
          current-holder: tx-sender
        })
      )
      
      ;; Update inventory when status changes to available
      (if (is-eq new-status STATUS-AVAILABLE)
        (let ((blood-type (get blood-type unit-info))
              (holder (get current-holder unit-info))
              (current-inventory (default-to { available-units: u0, total-units: u0 }
                                            (map-get? blood-bank-inventory { blood-bank: holder, blood-type: blood-type }))))
          (map-set blood-bank-inventory
            { blood-bank: holder, blood-type: blood-type }
            { available-units: (+ (get available-units current-inventory) u1),
              total-units: (get total-units current-inventory) }
          )
        )
        true
      )
      
      (ok true)
    )
  )
)

(define-public (record-test-results (unit-id uint)
                                   (hiv bool)
                                   (hepatitis-b bool)
                                   (hepatitis-c bool)
                                   (syphilis bool)
                                   (quality-score uint))
  (let ((unit-info (unwrap! (map-get? blood-units { unit-id: unit-id }) ERR-NOT-FOUND))
        (test-date stacks-block-height))
    (begin
      (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
      (asserts! (is-authorized tx-sender ROLE-TECHNICIAN) ERR-UNAUTHORIZED)
      (asserts! (not (is-unit-expired unit-id)) ERR-EXPIRED)
      (asserts! (<= quality-score u100) ERR-INVALID-QUANTITY)
      
      (map-set blood-units
        { unit-id: unit-id }
        (merge unit-info {
          test-results: (some {
            hiv: hiv,
            hepatitis-b: hepatitis-b,
            hepatitis-c: hepatitis-c,
            syphilis: syphilis,
            tested-by: tx-sender,
            test-date: test-date
          }),
          quality-score: quality-score,
          status: STATUS-TESTED
        })
      )
      
      (ok true)
    )
  )
)

(define-public (allocate-unit (unit-id uint)
                             (hospital principal)
                             (urgency-level uint)
                             (patient-id-hash (buff 32)))
  (let ((unit-info (unwrap! (map-get? blood-units { unit-id: unit-id }) ERR-NOT-FOUND))
        (allocation-id (var-get next-allocation-id))
        (allocation-date stacks-block-height))
    (begin
      (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
      (asserts! (is-authorized tx-sender ROLE-BLOOD-BANK) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status unit-info) STATUS-AVAILABLE) ERR-INVALID-STATUS)
      (asserts! (not (is-unit-expired unit-id)) ERR-EXPIRED)
      (asserts! (and (>= urgency-level u1) (<= urgency-level u5)) ERR-INVALID-STATUS)
      
      ;; Update unit status to allocated
      (map-set blood-units
        { unit-id: unit-id }
        (merge unit-info {
          status: STATUS-ALLOCATED,
          current-holder: hospital
        })
      )
      
      ;; Create allocation record
      (map-set allocation-records
        { allocation-id: allocation-id }
        {
          unit-id: unit-id,
          hospital: hospital,
          allocated-by: tx-sender,
          allocation-date: allocation-date,
          urgency-level: urgency-level,
          patient-id-hash: patient-id-hash
        }
      )
      
      ;; Update inventory
      (let ((blood-type (get blood-type unit-info))
            (blood-bank (get current-holder unit-info))
            (current-inventory (unwrap-panic (map-get? blood-bank-inventory { blood-bank: blood-bank, blood-type: blood-type }))))
        (map-set blood-bank-inventory
          { blood-bank: blood-bank, blood-type: blood-type }
          { available-units: (- (get available-units current-inventory) u1),
            total-units: (get total-units current-inventory) }
        )
      )
      
      (var-set next-allocation-id (+ allocation-id u1))
      (ok allocation-id)
    )
  )
)

(define-public (confirm-usage (unit-id uint)
                             (patient-outcome uint)
                             (notes (string-ascii 200)))
  (let ((unit-info (unwrap! (map-get? blood-units { unit-id: unit-id }) ERR-NOT-FOUND))
        (usage-date stacks-block-height))
    (begin
      (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
      (asserts! (is-authorized tx-sender ROLE-HOSPITAL) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status unit-info) STATUS-ALLOCATED) ERR-INVALID-STATUS)
      (asserts! (is-eq (get current-holder unit-info) tx-sender) ERR-UNAUTHORIZED)
      (asserts! (and (>= patient-outcome u1) (<= patient-outcome u3)) ERR-INVALID-STATUS)
      
      ;; Update unit status to used
      (map-set blood-units
        { unit-id: unit-id }
        (merge unit-info { status: STATUS-USED })
      )
      
      ;; Create usage record
      (map-set usage-records
        { unit-id: unit-id }
        {
          hospital: tx-sender,
          used-by: tx-sender,
          usage-date: usage-date,
          patient-outcome: patient-outcome,
          notes: notes
        }
      )
      
      (var-set total-transfusions (+ (var-get total-transfusions) u1))
      (ok true)
    )
  )
)

(define-public (initiate-recall (unit-id uint) (reason (string-ascii 200)))
  (let ((unit-info (unwrap! (map-get? blood-units { unit-id: unit-id }) ERR-NOT-FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
      (asserts! (is-authorized tx-sender ROLE-ADMIN) ERR-UNAUTHORIZED)
      (asserts! (not (is-eq (get status unit-info) STATUS-USED)) ERR-INVALID-STATUS)
      
      (map-set blood-units
        { unit-id: unit-id }
        (merge unit-info {
          status: STATUS-RECALLED,
          metadata: reason
        })
      )
      
      (ok true)
    )
  )
)

;; Read-only functions
(define-read-only (get-blood-unit (unit-id uint))
  (map-get? blood-units { unit-id: unit-id })
)

(define-read-only (get-user-role (user principal))
  (map-get? user-roles { user: user })
)

(define-read-only (get-inventory (blood-bank principal) (blood-type uint))
  (map-get? blood-bank-inventory { blood-bank: blood-bank, blood-type: blood-type })
)

(define-read-only (get-allocation-record (allocation-id uint))
  (map-get? allocation-records { allocation-id: allocation-id })
)

(define-read-only (get-usage-record (unit-id uint))
  (map-get? usage-records { unit-id: unit-id })
)

(define-read-only (get-contract-stats)
  {
    total-donations: (var-get total-donations),
    total-transfusions: (var-get total-transfusions),
    next-unit-id: (var-get next-unit-id),
    contract-paused: (var-get contract-paused)
  }
)

(define-read-only (verify-chain-of-custody (unit-id uint))
  (let ((unit-info (map-get? blood-units { unit-id: unit-id })))
    (match unit-info
      unit (ok {
        unit-id: unit-id,
        collector: (get collector unit),
        current-holder: (get current-holder unit),
        status: (get status unit),
        collection-date: (get collection-date unit),
        location: (get location unit),
        test-results: (get test-results unit)
      })
      ERR-NOT-FOUND
    )
  )
)

;; Initialize contract on deployment
(initialize-contract)

;; title: blood-tracker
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

