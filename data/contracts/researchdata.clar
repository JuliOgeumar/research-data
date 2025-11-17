;; Medical Research Data Registry Contract
;; Version: 1.0.0 - Multi-disciplinary research data management

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-RESEARCH-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-INVALID-STATE (err u103))
(define-constant ERR-DUPLICATE-ENTRY (err u104))

;; Data Variables
(define-data-var next-research-id uint u1)
(define-data-var contract-initialized bool false)

;; Research States
(define-constant STATE-PROPOSAL u0)
(define-constant STATE-APPROVED u1)
(define-constant STATE-IN-PROGRESS u2)
(define-constant STATE-SUSPENDED u3)
(define-constant STATE-CONCLUDED u4)

;; Researcher Levels
(define-constant LEVEL-PRINCIPAL-RESEARCHER u1)
(define-constant LEVEL-CO-RESEARCHER u2)
(define-constant LEVEL-DATA-CURATOR u3)
(define-constant LEVEL-AUDITOR u4)

;; Data Maps
(define-map researcher-credentials principal {
    level: uint,
    institution: (string-ascii 128),
    credentials-hash: (buff 32),
    joined-at: uint,
    is-active: bool
})

(define-map research-projects uint {
    id: uint,
    title: (string-ascii 256),
    abstract: (string-ascii 512),
    lead-researcher: principal,
    institution: (string-ascii 128),
    state: uint,
    created-at: uint,
    updated-at: uint,
    target-data-points: uint,
    collected-data-points: uint,
    discipline: (string-ascii 64),
    budget-allocation: uint,
    approval-count: uint
})

(define-map research-audit-log uint (list 15 {
    state: uint,
    timestamp: uint,
    modifier: principal,
    reason: (string-ascii 128)
}))

(define-map institutional-registrations (string-ascii 128) {
    registered-at: uint,
    verified: bool,
    verification-authority: principal
})

;; Private Functions

(define-private (has-researcher-level (researcher principal) (required-level uint))
    (match (map-get? researcher-credentials researcher)
        creds (and (>= (get level creds) required-level) (get is-active creds))
        false
    )
)

(define-private (is-research-lead (project-id uint) (researcher principal))
    (match (map-get? research-projects project-id)
        project (is-eq (get lead-researcher project) researcher)
        false
    )
)

(define-private (is-valid-state-progression (current-state uint) (new-state uint))
    (or
        (and (is-eq current-state STATE-PROPOSAL) (is-eq new-state STATE-APPROVED))
        (and (is-eq current-state STATE-APPROVED) (is-eq new-state STATE-IN-PROGRESS))
        (and (is-eq current-state STATE-IN-PROGRESS) (is-eq new-state STATE-CONCLUDED))
        (and (is-eq current-state STATE-IN-PROGRESS) (is-eq new-state STATE-SUSPENDED))
        (and (is-eq current-state STATE-SUSPENDED) (is-eq new-state STATE-IN-PROGRESS))
    )
)

(define-private (record-state-change (project-id uint) (new-state uint) (reason (string-ascii 128)))
    (let ((current-log (default-to (list) (map-get? research-audit-log project-id))))
        (let ((new-entry {
            state: new-state,
            timestamp: stacks-block-height,
            modifier: tx-sender,
            reason: reason
        }))
            (match (as-max-len? (append current-log new-entry) u15)
                updated-log (map-set research-audit-log project-id updated-log)
                false
            )
        )
    )
)

;; Public Functions

(define-public (initialize-registry)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (not (var-get contract-initialized)) ERR-DUPLICATE-ENTRY)
        (var-set contract-initialized true)
            (map-set researcher-credentials CONTRACT-OWNER {
            level: LEVEL-AUDITOR,
            institution: "registry-admin",
            credentials-hash: (sha256 0x61646d696e2d7265676973747279626f6f747374726170),
            joined-at: stacks-block-height,
            is-active: true
        })
        (print { event: "registry-initialized", at-height: stacks-block-height })
        (ok true)
    )
)

(define-public (register-researcher 
    (researcher principal)
    (level uint)
    (institution (string-ascii 128))
    (credentials-hash (buff 32))
)
    (begin
        (asserts! (has-researcher-level tx-sender LEVEL-AUDITOR) ERR-UNAUTHORIZED)
        (asserts! (and (>= level u1) (<= level u4)) ERR-INVALID-INPUT)
        (asserts! (> (len institution) u0) ERR-INVALID-INPUT)
        (asserts! (is-eq (len credentials-hash) u32) ERR-INVALID-INPUT)
        (asserts! (is-none (map-get? researcher-credentials researcher)) ERR-DUPLICATE-ENTRY)
        
        (map-set researcher-credentials researcher {
            level: level,
            institution: institution,
            credentials-hash: credentials-hash,
            joined-at: stacks-block-height,
            is-active: true
        })
        
        (map-set institutional-registrations institution {
            registered-at: stacks-block-height,
            verified: true,
            verification-authority: tx-sender
        })
        
        (print {
            event: "researcher-registered",
            researcher: researcher,
            level: level,
            institution: institution
        })
        (ok true)
    )
)

(define-public (submit-research-proposal
    (title (string-ascii 256))
    (abstract (string-ascii 512))
    (institution (string-ascii 128))
    (discipline (string-ascii 64))
    (target-data-points uint)
    (budget-allocation uint)
)
    (let ((project-id (var-get next-research-id)))
        (begin
            (asserts! (has-researcher-level tx-sender LEVEL-PRINCIPAL-RESEARCHER) ERR-UNAUTHORIZED)
            (asserts! (> (len title) u0) ERR-INVALID-INPUT)
            (asserts! (> (len abstract) u0) ERR-INVALID-INPUT)
            (asserts! (> (len institution) u0) ERR-INVALID-INPUT)
            (asserts! (> (len discipline) u0) ERR-INVALID-INPUT)
            (asserts! (> target-data-points u0) ERR-INVALID-INPUT)
            (asserts! (> budget-allocation u0) ERR-INVALID-INPUT)
            
            (map-set research-projects project-id {
                id: project-id,
                title: title,
                abstract: abstract,
                lead-researcher: tx-sender,
                institution: institution,
                state: STATE-PROPOSAL,
                created-at: stacks-block-height,
                updated-at: stacks-block-height,
                target-data-points: target-data-points,
                collected-data-points: u0,
                discipline: discipline,
                budget-allocation: budget-allocation,
                approval-count: u0
            })
            
            (record-state-change project-id STATE-PROPOSAL "proposal-submitted")
            (var-set next-research-id (+ project-id u1))
            
            (print {
                event: "research-proposal-submitted",
                project-id: project-id,
                lead-researcher: tx-sender,
                discipline: discipline
            })
            (ok project-id)
        )
    )
)

(define-public (approve-research-proposal (project-id uint))
    (begin
        (asserts! (project-exists project-id) ERR-RESEARCH-NOT-FOUND)
        (match (map-get? research-projects project-id)
            project
                (begin
                    (asserts! (has-researcher-level tx-sender LEVEL-AUDITOR) ERR-UNAUTHORIZED)
                    (asserts! (is-eq (get state project) STATE-PROPOSAL) ERR-INVALID-STATE)

                    (map-set research-projects project-id (merge project {
                        state: STATE-APPROVED,
                        approval-count: (+ (get approval-count project) u1),
                        updated-at: stacks-block-height
                    }))

                    (record-state-change project-id STATE-APPROVED "proposal-approved-by-auditor")

                    (print {
                        event: "research-proposal-approved",
                        project-id: project-id,
                        approved-by: tx-sender
                    })
                    (ok true)
                )
            ERR-RESEARCH-NOT-FOUND
        )
    )
)

(define-public (transition-research-state (project-id uint) (new-state uint) (reason (string-ascii 128)))
    (begin
        (asserts! (project-exists project-id) ERR-RESEARCH-NOT-FOUND)
        (asserts! (> (len reason) u0) ERR-INVALID-INPUT)
        (match (map-get? research-projects project-id)
            project
                (begin
                    (asserts! (or
                            (is-research-lead project-id tx-sender)
                            (has-researcher-level tx-sender LEVEL-AUDITOR)
                        ) ERR-UNAUTHORIZED)
                    (asserts! (is-valid-state-progression (get state project) new-state) ERR-INVALID-STATE)

                    (map-set research-projects project-id (merge project {
                        state: new-state,
                        updated-at: stacks-block-height
                    }))

                    (record-state-change project-id new-state reason)

                    (print {
                        event: "research-state-transitioned",
                        project-id: project-id,
                        new-state: new-state,
                        by: tx-sender
                    })
                    (ok true)
                )
            ERR-RESEARCH-NOT-FOUND
        )
    )
)

(define-public (update-data-collection (project-id uint) (collected-count uint))
    (match (map-get? research-projects project-id)
        project (begin
            (asserts! (is-research-lead project-id tx-sender) ERR-UNAUTHORIZED)
            (asserts! (<= collected-count (get target-data-points project)) ERR-INVALID-INPUT)
            
            (map-set research-projects project-id (merge project {
                collected-data-points: collected-count,
                updated-at: stacks-block-height
            }))
            
            (print {
                event: "data-collection-updated",
                project-id: project-id,
                collected-count: collected-count
            })
            (ok true)
        )
        ERR-RESEARCH-NOT-FOUND
    )
)

(define-public (revoke-researcher-access (researcher principal))
    (begin
        (asserts! (has-researcher-level tx-sender LEVEL-AUDITOR) ERR-UNAUTHORIZED)
        (asserts! (is-some (map-get? researcher-credentials researcher)) ERR-RESEARCH-NOT-FOUND)
        
        (match (map-get? researcher-credentials researcher)
            creds (map-set researcher-credentials researcher (merge creds { is-active: false }))
            false
        )
        
        (print {
            event: "researcher-access-revoked",
            researcher: researcher,
            revoked-by: tx-sender
        })
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-research-project (project-id uint))
    (map-get? research-projects project-id)
)

(define-read-only (get-researcher-credentials (researcher principal))
    (map-get? researcher-credentials researcher)
)

(define-read-only (get-research-audit (project-id uint))
    (map-get? research-audit-log project-id)
)

(define-read-only (get-total-projects)
    (- (var-get next-research-id) u1)
)

(define-read-only (project-exists (project-id uint))
    (is-some (map-get? research-projects project-id))
)

(define-read-only (is-researcher-active (researcher principal))
    (match (map-get? researcher-credentials researcher)
        creds (get is-active creds)
        false
    )
)

(define-read-only (get-institution-verification (institution (string-ascii 128)))
    (map-get? institutional-registrations institution)
)
