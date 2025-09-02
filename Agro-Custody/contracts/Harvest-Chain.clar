;; AgroTrace: Blockchain-Based Agricultural Supply Chain Transparency Platform
;; 
;; A decentralized solution for comprehensive agricultural traceability that provides
;; complete transparency from farm to fork. This smart contract enables trusted
;; participant management, immutable product journey documentation, quality verification
;; systems, secure ownership transitions, real-time location monitoring, and comprehensive
;; audit capabilities for the entire agricultural supply chain ecosystem.
;; 
;; Core Capabilities:
;; - Decentralized stakeholder identity and trust management
;; - Complete product journey documentation with immutable records
;; - Multi-stage quality verification and compliance tracking
;; - Real-time geographic monitoring and logistics coordination
;; - Transparent ownership transitions with cryptographic verification
;; - Dynamic market pricing with transparent valuation history
;; - Comprehensive audit trails for regulatory compliance

(define-constant contract-administrator tx-sender)

(define-constant ERR-UNAUTHORIZED-ACCESS (err u1))
(define-constant ERR-PRODUCT-NOT-FOUND (err u2))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u3))
(define-constant ERR-RECORD-ALREADY-EXISTS (err u4))
(define-constant ERR-INVALID-INPUT-DATA (err u5))
(define-constant ERR-STAKEHOLDER-INACTIVE (err u6))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u7))

(define-constant default-quality-baseline u60)
(define-constant maximum-trust-score u100)
(define-constant minimum-trust-score u0)
(define-constant platform-genesis-block stacks-block-height)
(define-constant maximum-product-identifier u1000000)

(define-data-var minimum-quality-standard uint default-quality-baseline)
(define-data-var total-blockchain-events uint u0)
(define-data-var platform-deployment-timestamp uint platform-genesis-block)

(define-map supply-chain-participants
    principal
    {
        participant-role: (string-ascii 30),
        account-status: bool,
        trust-rating: uint,
        enrollment-block: uint,
        most-recent-activity: uint
    }
)

(define-map tracked-agricultural-items
    uint
    {
        item-description: (string-ascii 50),
        initial-producer: principal,
        current-custodian: principal,
        journey-stage: (string-ascii 30),
        quality-score: uint,
        genesis-block: uint,
        current-coordinates: (string-ascii 100),
        estimated-value: uint,
        quality-certified: bool,
        product-classification: (string-ascii 30),
        most-recent-update: uint
    }
)

(define-map blockchain-event-log
    {item-identifier: uint, sequence-number: uint}
    {
        event-initiator: principal,
        event-recipient: principal,
        action-category: (string-ascii 30),
        event-timestamp: uint,
        action-details: (string-ascii 200),
        verification-status: bool,
        monetary-value: uint
    }
)

(define-map quality-inspection-records
    {item-identifier: uint, inspection-sequence: uint}
    {
        quality-inspector: principal,
        inspection-timestamp: uint,
        assessed-quality: uint,
        inspector-notes: (string-ascii 200),
        regulatory-compliance: bool,
        certification-category: (string-ascii 30)
    }
)

(define-map geographic-movement-log
    {item-identifier: uint, movement-sequence: uint}
    {
        location-updater: principal,
        updated-coordinates: (string-ascii 100),
        timestamp-of-movement: uint,
        movement-narrative: (string-ascii 150),
        logistics-method: (string-ascii 50)
    }
)

(define-read-only (retrieve-item-information (item-identifier uint))
    (map-get? tracked-agricultural-items item-identifier)
)

(define-read-only (retrieve-participant-details (participant-address principal))
    (map-get? supply-chain-participants participant-address)
)

(define-read-only (retrieve-blockchain-event 
    (item-identifier uint) 
    (sequence-number uint))
    (map-get? blockchain-event-log 
        {item-identifier: item-identifier, 
         sequence-number: sequence-number})
)

(define-read-only (retrieve-quality-inspection
    (item-identifier uint)
    (inspection-sequence uint))
    (map-get? quality-inspection-records
        {item-identifier: item-identifier,
         inspection-sequence: inspection-sequence})
)

(define-read-only (retrieve-movement-record
    (item-identifier uint)
    (movement-sequence uint))
    (map-get? geographic-movement-log
        {item-identifier: item-identifier,
         movement-sequence: movement-sequence})
)

(define-read-only (get-quality-standards)
    (var-get minimum-quality-standard)
)

(define-read-only (get-platform-statistics)
    (var-get total-blockchain-events)
)

(define-read-only (get-platform-configuration)
    {
        genesis-block: (var-get platform-deployment-timestamp),
        platform-administrator: contract-administrator,
        active-quality-standard: (var-get minimum-quality-standard)
    }
)

(define-private (verify-participant-active-status (participant-address principal))
    (match (map-get? supply-chain-participants participant-address)
        participant-record (get account-status participant-record)
        false
    )
)

(define-private (increment-event-counter)
    (begin
        (var-set total-blockchain-events 
            (+ (var-get total-blockchain-events) u1))
        (var-get total-blockchain-events)
    )
)

(define-private (validate-participant-authorization 
    (participant-address principal)
    (minimum-trust-requirement uint))
    (match (map-get? supply-chain-participants participant-address)
        participant-record 
        (and 
            (get account-status participant-record)
            (>= (get trust-rating participant-record) minimum-trust-requirement)
        )
        false
    )
)

(define-private (validate-short-text-field (input-string (string-ascii 30)))
    (and (>= (len input-string) u1) (<= (len input-string) u30))
)

(define-private (validate-medium-text-field (input-string (string-ascii 50)))
    (and (>= (len input-string) u1) (<= (len input-string) u50))
)

(define-private (validate-long-text-field (input-string (string-ascii 200)))
    (and (>= (len input-string) u1) (<= (len input-string) u200))
)

(define-private (validate-coordinate-format (coordinate-string (string-ascii 100)))
    (and (>= (len coordinate-string) u1) (<= (len coordinate-string) u100))
)

(define-private (validate-numeric-range (numeric-input uint))
    (< numeric-input u340282366920938463463374607431768211455)
)

(define-private (validate-quality-rating (rating-value uint))
    (and (>= rating-value minimum-trust-score) (<= rating-value maximum-trust-score))
)

(define-private (validate-item-identifier (item-id uint))
    (and (> item-id u0) (<= item-id maximum-product-identifier))
)

(define-private (verify-item-custody (item-id uint) (potential-custodian principal))
    (match (map-get? tracked-agricultural-items item-id)
        item-record (is-eq (get current-custodian item-record) potential-custodian)
        false
    )
)

(define-public (enroll-supply-chain-participant 
    (participant-address principal) 
    (assigned-role (string-ascii 30))
    (starting-trust-level uint))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-none (map-get? supply-chain-participants participant-address)) 
            ERR-RECORD-ALREADY-EXISTS)
        (asserts! (validate-short-text-field assigned-role) ERR-INVALID-INPUT-DATA)
        (asserts! (validate-quality-rating starting-trust-level) ERR-INVALID-INPUT-DATA)
        
        (map-set supply-chain-participants 
            participant-address
            {
                participant-role: assigned-role,
                account-status: true,
                trust-rating: starting-trust-level,
                enrollment-block: stacks-block-height,
                most-recent-activity: stacks-block-height
            }
        )
        (ok true)
    )
)

(define-public (modify-participant-status 
    (participant-address principal) 
    (updated-status bool))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-some (map-get? supply-chain-participants participant-address)) 
            ERR-PRODUCT-NOT-FOUND)
        
        (map-set supply-chain-participants 
            participant-address
            (merge (unwrap-panic (map-get? supply-chain-participants participant-address))
                  {account-status: updated-status, most-recent-activity: stacks-block-height})
        )
        (ok true)
    )
)

(define-public (configure-quality-standards (updated-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-quality-rating updated-threshold) ERR-INVALID-INPUT-DATA)
        (var-set minimum-quality-standard updated-threshold)
        (ok true)
    )
)

(define-public (adjust-participant-trust-rating 
    (participant-address principal) 
    (updated-trust-score uint))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-some (map-get? supply-chain-participants participant-address)) 
            ERR-PRODUCT-NOT-FOUND)
        (asserts! (validate-quality-rating updated-trust-score) ERR-INVALID-INPUT-DATA)
        
        (map-set supply-chain-participants 
            participant-address
            (merge (unwrap-panic (map-get? supply-chain-participants participant-address))
                  {trust-rating: updated-trust-score, most-recent-activity: stacks-block-height})
        )
        (ok true)
    )
)

(define-public (register-new-agricultural-item 
    (item-identifier uint)
    (item-description (string-ascii 50))
    (starting-coordinates (string-ascii 100))
    (initial-valuation uint)
    (item-category (string-ascii 30)))
    (let ((producer-address tx-sender))
        (begin
            (asserts! (verify-participant-active-status producer-address) ERR-STAKEHOLDER-INACTIVE)
            (asserts! (validate-item-identifier item-identifier) ERR-INVALID-INPUT-DATA)
            (asserts! (is-none (map-get? tracked-agricultural-items item-identifier)) 
                ERR-RECORD-ALREADY-EXISTS)
            (asserts! (validate-medium-text-field item-description) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-coordinate-format starting-coordinates) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-numeric-range initial-valuation) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-short-text-field item-category) ERR-INVALID-INPUT-DATA)
            
            (map-set tracked-agricultural-items
                item-identifier
                {
                    item-description: item-description,
                    initial-producer: producer-address,
                    current-custodian: producer-address,
                    journey-stage: "farm-origin",
                    quality-score: maximum-trust-score,
                    genesis-block: stacks-block-height,
                    current-coordinates: starting-coordinates,
                    estimated-value: initial-valuation,
                    quality-certified: false,
                    product-classification: item-category,
                    most-recent-update: stacks-block-height
                }
            )
            
            (map-set blockchain-event-log
                {item-identifier: item-identifier, 
                 sequence-number: (increment-event-counter)}
                {
                    event-initiator: producer-address,
                    event-recipient: producer-address,
                    action-category: "item-registration",
                    event-timestamp: stacks-block-height,
                    action-details: "Agricultural item successfully registered in blockchain traceability system",
                    verification-status: true,
                    monetary-value: initial-valuation
                }
            )
            (ok true)
        )
    )
)

(define-public (modify-journey-stage 
    (item-identifier uint)
    (updated-stage (string-ascii 30))
    (stage-change-notes (string-ascii 200)))
    (let (
        (authorized-participant tx-sender)
        (current-item-record (unwrap! (map-get? tracked-agricultural-items item-identifier) 
            ERR-PRODUCT-NOT-FOUND))
        )
        (begin
            (asserts! (validate-item-identifier item-identifier) ERR-INVALID-INPUT-DATA)
            (asserts! (verify-participant-active-status authorized-participant) ERR-STAKEHOLDER-INACTIVE)
            (asserts! (verify-item-custody item-identifier authorized-participant) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (validate-short-text-field updated-stage) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-long-text-field stage-change-notes) ERR-INVALID-INPUT-DATA)
            
            (map-set tracked-agricultural-items
                item-identifier
                (merge current-item-record {
                    journey-stage: updated-stage,
                    most-recent-update: stacks-block-height
                })
            )
            
            (map-set blockchain-event-log
                {item-identifier: item-identifier, 
                 sequence-number: (increment-event-counter)}
                {
                    event-initiator: authorized-participant,
                    event-recipient: authorized-participant,
                    action-category: "journey-progression",
                    event-timestamp: stacks-block-height,
                    action-details: stage-change-notes,
                    verification-status: true,
                    monetary-value: (get estimated-value current-item-record)
                }
            )
            (ok true)
        )
    )
)

(define-public (execute-custody-transfer
    (item-identifier uint)
    (receiving-custodian principal)
    (transfer-narrative (string-ascii 200))
    (transaction-amount uint))
    (let (
        (releasing-custodian tx-sender)
        (item-record (unwrap! (map-get? tracked-agricultural-items item-identifier) 
            ERR-PRODUCT-NOT-FOUND))
        )
        (begin
            (asserts! (validate-item-identifier item-identifier) ERR-INVALID-INPUT-DATA)
            (asserts! (verify-participant-active-status releasing-custodian) ERR-STAKEHOLDER-INACTIVE)
            (asserts! (verify-participant-active-status receiving-custodian) ERR-STAKEHOLDER-INACTIVE)
            (asserts! (verify-item-custody item-identifier releasing-custodian) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (validate-long-text-field transfer-narrative) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-numeric-range transaction-amount) ERR-INVALID-INPUT-DATA)
            
            (map-set tracked-agricultural-items
                item-identifier
                (merge item-record {
                    current-custodian: receiving-custodian,
                    journey-stage: "custody-transferred",
                    estimated-value: transaction-amount,
                    most-recent-update: stacks-block-height
                })
            )
            
            (map-set blockchain-event-log
                {item-identifier: item-identifier, 
                 sequence-number: (increment-event-counter)}
                {
                    event-initiator: releasing-custodian,
                    event-recipient: receiving-custodian,
                    action-category: "custody-handover",
                    event-timestamp: stacks-block-height,
                    action-details: transfer-narrative,
                    verification-status: true,
                    monetary-value: transaction-amount
                }
            )
            (ok true)
        )
    )
)

(define-public (conduct-quality-verification
    (item-identifier uint)
    (assessed-quality uint)
    (verification-notes (string-ascii 200))
    (certification-standard (string-ascii 30)))
    (let (
        (quality-verifier tx-sender)
        (item-record (unwrap! (map-get? tracked-agricultural-items item-identifier) 
            ERR-PRODUCT-NOT-FOUND))
        (inspection-sequence-id (increment-event-counter))
        )
        (begin
            (asserts! (validate-item-identifier item-identifier) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-participant-authorization quality-verifier u80) ERR-INSUFFICIENT-REPUTATION)
            (asserts! (validate-quality-rating assessed-quality) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-long-text-field verification-notes) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-short-text-field certification-standard) ERR-INVALID-INPUT-DATA)
            
            (map-set tracked-agricultural-items
                item-identifier
                (merge item-record {
                    quality-score: assessed-quality,
                    quality-certified: (>= assessed-quality (var-get minimum-quality-standard)),
                    journey-stage: "quality-verified",
                    most-recent-update: stacks-block-height
                })
            )
            
            (map-set quality-inspection-records
                {item-identifier: item-identifier, 
                 inspection-sequence: inspection-sequence-id}
                {
                    quality-inspector: quality-verifier,
                    inspection-timestamp: stacks-block-height,
                    assessed-quality: assessed-quality,
                    inspector-notes: verification-notes,
                    regulatory-compliance: (>= assessed-quality (var-get minimum-quality-standard)),
                    certification-category: certification-standard
                }
            )
            
            (map-set blockchain-event-log
                {item-identifier: item-identifier, 
                 sequence-number: (increment-event-counter)}
                {
                    event-initiator: quality-verifier,
                    event-recipient: (get current-custodian item-record),
                    action-category: "quality-assessment",
                    event-timestamp: stacks-block-height,
                    action-details: verification-notes,
                    verification-status: true,
                    monetary-value: u0
                }
            )
            (ok true)
        )
    )
)

(define-public (record-geographic-movement
    (item-identifier uint)
    (updated-coordinates (string-ascii 100))
    (movement-narrative (string-ascii 150))
    (transportation-mode (string-ascii 50)))
    (let (
        (authorized-participant tx-sender)
        (item-record (unwrap! (map-get? tracked-agricultural-items item-identifier) 
            ERR-PRODUCT-NOT-FOUND))
        (movement-sequence-id (increment-event-counter))
        )
        (begin
            (asserts! (validate-item-identifier item-identifier) ERR-INVALID-INPUT-DATA)
            (asserts! (verify-participant-active-status authorized-participant) ERR-STAKEHOLDER-INACTIVE)
            (asserts! (verify-item-custody item-identifier authorized-participant) ERR-UNAUTHORIZED-ACCESS)
            (asserts! (validate-coordinate-format updated-coordinates) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-long-text-field movement-narrative) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-medium-text-field transportation-mode) ERR-INVALID-INPUT-DATA)
            
            (map-set tracked-agricultural-items
                item-identifier
                (merge item-record {
                    current-coordinates: updated-coordinates,
                    journey-stage: "location-updated",
                    most-recent-update: stacks-block-height
                })
            )
            
            (map-set geographic-movement-log
                {item-identifier: item-identifier, 
                 movement-sequence: movement-sequence-id}
                {
                    location-updater: authorized-participant,
                    updated-coordinates: updated-coordinates,
                    timestamp-of-movement: stacks-block-height,
                    movement-narrative: movement-narrative,
                    logistics-method: transportation-mode
                }
            )
            
            (map-set blockchain-event-log
                {item-identifier: item-identifier, 
                 sequence-number: (increment-event-counter)}
                {
                    event-initiator: authorized-participant,
                    event-recipient: authorized-participant,
                    action-category: "geographic-update",
                    event-timestamp: stacks-block-height,
                    action-details: movement-narrative,
                    verification-status: true,
                    monetary-value: u0
                }
            )
            (ok true)
        )
    )
)

(define-public (revise-market-valuation
    (item-identifier uint)
    (updated-market-price uint)
    (pricing-rationale (string-ascii 200)))
    (let (
        (authorized-participant tx-sender)
        (item-record (unwrap! (map-get? tracked-agricultural-items item-identifier) 
            ERR-PRODUCT-NOT-FOUND))
        )
        (begin
            (asserts! (validate-item-identifier item-identifier) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-participant-authorization authorized-participant u70) ERR-INSUFFICIENT-REPUTATION)
            (asserts! (validate-numeric-range updated-market-price) ERR-INVALID-INPUT-DATA)
            (asserts! (validate-long-text-field pricing-rationale) ERR-INVALID-INPUT-DATA)
            
            (map-set tracked-agricultural-items
                item-identifier
                (merge item-record {
                    estimated-value: updated-market-price,
                    most-recent-update: stacks-block-height
                })
            )
            
            (map-set blockchain-event-log
                {item-identifier: item-identifier, 
                 sequence-number: (increment-event-counter)}
                {
                    event-initiator: authorized-participant,
                    event-recipient: (get current-custodian item-record),
                    action-category: "valuation-adjustment",
                    event-timestamp: stacks-block-height,
                    action-details: pricing-rationale,
                    verification-status: true,
                    monetary-value: updated-market-price
                }
            )
            (ok true)
        )
    )
)