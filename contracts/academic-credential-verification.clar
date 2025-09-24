;; Academic Credential Verification Smart Contract
;; A comprehensive system for tamper-proof academic credential issuance and verification

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_INPUT (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INSTITUTION_NOT_APPROVED (err u104))
(define-constant ERR_CREDENTIAL_REVOKED (err u105))
(define-constant ERR_INVALID_STATUS (err u106))
(define-constant ERR_INSUFFICIENT_PERMISSIONS (err u107))
(define-constant ERR_EXPIRED (err u108))
(define-constant ERR_INVALID_SIGNATURE (err u109))
(define-constant ERR_BATCH_SIZE_EXCEEDED (err u110))

;; Data Variables
(define-data-var next-institution-id uint u1)
(define-data-var next-credential-id uint u1)
(define-data-var next-verification-id uint u1)
(define-data-var system-admin principal CONTRACT_OWNER)
(define-data-var verification-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var max-batch-size uint u100)
(define-data-var credential-validity-period uint u157680000) ;; 5 years in blocks

;; Institution status definitions
(define-constant STATUS_PENDING u0)
(define-constant STATUS_APPROVED u1)
(define-constant STATUS_SUSPENDED u2)
(define-constant STATUS_REVOKED u3)

;; Credential status definitions
(define-constant CRED_STATUS_VALID u0)
(define-constant CRED_STATUS_REVOKED u1)
(define-constant CRED_STATUS_SUSPENDED u2)
(define-constant CRED_STATUS_EXPIRED u3)

;; Credential types
(define-constant TYPE_BACHELOR u0)
(define-constant TYPE_MASTER u1)
(define-constant TYPE_DOCTORATE u2)
(define-constant TYPE_PROFESSIONAL u3)
(define-constant TYPE_CERTIFICATE u4)
(define-constant TYPE_DIPLOMA u5)

;; Verification types
(define-constant VERIFICATION_STANDARD u0)
(define-constant VERIFICATION_ENHANCED u1)
(define-constant VERIFICATION_BULK u2)
(define-constant VERIFICATION_CUSTOM u3)

;; Data Maps

;; Institution registry with comprehensive details
(define-map institutions
    { institution-id: uint }
    {
        name: (string-ascii 100),
        principal: principal,
        accreditation-id: (string-ascii 50),
        country: (string-ascii 3),
        status: uint,
        registered-at: uint,
        approved-at: (optional uint),
        accreditation-expires: uint,
        credential-count: uint,
        verification-count: uint,
        admin-contact: (string-ascii 100),
        website: (string-ascii 200),
        public-key: (buff 33),
        signature-threshold: uint,
        authorized-signers: (list 10 principal)
    }
)

;; Institution lookup by principal
(define-map institution-principals
    { principal: principal }
    { institution-id: uint }
)

;; Authorized personnel for institutions
(define-map institution-authorizations
    { institution-id: uint, authorized-principal: principal }
    {
        role: (string-ascii 50),
        permissions: (list 20 (string-ascii 30)),
        authorized-at: uint,
        authorized-by: principal,
        active: bool
    }
)

;; Academic credentials with comprehensive metadata
(define-map credentials
    { credential-id: uint }
    {
        institution-id: uint,
        student-principal: principal,
        student-name: (string-ascii 100),
        student-id: (string-ascii 50),
        degree-type: uint,
        degree-name: (string-ascii 100),
        major: (string-ascii 100),
        minor: (optional (string-ascii 100)),
        graduation-date: uint,
        issued-date: uint,
        expiry-date: (optional uint),
        gpa: (optional uint), ;; Multiplied by 100 (e.g., 350 = 3.50 GPA)
        honors: (optional (string-ascii 50)),
        credential-hash: (buff 32),
        status: uint,
        metadata: (string-ascii 500),
        verification-count: uint,
        digital-signature: (buff 64),
        issuing-authority: principal
    }
)

;; Student credential ownership tracking
(define-map student-credentials
    { student-principal: principal, credential-id: uint }
    { owned: bool, shared-with: (list 50 principal) }
)

;; Verification records with detailed tracking
(define-map verifications
    { verification-id: uint }
    {
        credential-id: uint,
        verifier-principal: principal,
        verifier-organization: (string-ascii 100),
        verification-type: uint,
        requested-at: uint,
        completed-at: (optional uint),
        result: (optional bool),
        verification-hash: (buff 32),
        report-ipfs-hash: (optional (string-ascii 100)),
        fee-paid: uint,
        additional-checks: (list 10 (string-ascii 50))
    }
)

;; Batch verification tracking
(define-map batch-verifications
    { batch-id: uint }
    {
        verifier-principal: principal,
        credential-ids: (list 100 uint),
        initiated-at: uint,
        completed-at: (optional uint),
        total-credentials: uint,
        successful-verifications: uint,
        failed-verifications: uint,
        total-fee-paid: uint
    }
)

;; System analytics and statistics
(define-map system-analytics
    { key: (string-ascii 50) }
    { value: uint }
)

;; Revocation records with audit trail
(define-map revocations
    { credential-id: uint }
    {
        revoked-at: uint,
        revoked-by: principal,
        reason: (string-ascii 200),
        supporting-evidence: (optional (string-ascii 200)),
        notification-sent: bool
    }
)

;; Privacy and sharing settings
(define-map privacy-settings
    { student-principal: principal }
    {
        allow-public-verification: bool,
        require-consent: bool,
        auto-notify: bool,
        data-retention-period: uint,
        sharing-preferences: (list 10 (string-ascii 50))
    }
)

;; Access control and permissions
(define-map access-control
    { principal: principal }
    {
        role: (string-ascii 30),
        permissions: (list 20 (string-ascii 30)),
        granted-by: principal,
        granted-at: uint,
        expires-at: (optional uint),
        active: bool
    }
)

;; Institution Registration Functions

;; Register new educational institution
(define-public (register-institution
    (name (string-ascii 100))
    (accreditation-id (string-ascii 50))
    (country (string-ascii 3))
    (accreditation-expires uint)
    (admin-contact (string-ascii 100))
    (website (string-ascii 200))
    (public-key (buff 33))
    (signature-threshold uint)
    (authorized-signers (list 10 principal))
)
    (let (
        (institution-id (var-get next-institution-id))
        (caller tx-sender)
    )
        ;; Input validation
        (asserts! (> (len name) u0) ERR_INVALID_INPUT)
        (asserts! (> (len accreditation-id) u0) ERR_INVALID_INPUT)
        (asserts! (> accreditation-expires block-height) ERR_INVALID_INPUT)
        (asserts! (> signature-threshold u0) ERR_INVALID_INPUT)
        (asserts! (<= signature-threshold (len authorized-signers)) ERR_INVALID_INPUT)
        
        ;; Check if institution already registered
        (asserts! (is-none (map-get? institution-principals { principal: caller })) ERR_ALREADY_EXISTS)
        
        ;; Create institution record
        (map-set institutions
            { institution-id: institution-id }
            {
                name: name,
                principal: caller,
                accreditation-id: accreditation-id,
                country: country,
                status: STATUS_PENDING,
                registered-at: block-height,
                approved-at: none,
                accreditation-expires: accreditation-expires,
                credential-count: u0,
                verification-count: u0,
                admin-contact: admin-contact,
                website: website,
                public-key: public-key,
                signature-threshold: signature-threshold,
                authorized-signers: authorized-signers
            }
        )
        
        ;; Map principal to institution
        (map-set institution-principals
            { principal: caller }
            { institution-id: institution-id }
        )
        
        ;; Add authorized signers
        (map register-authorized-signer authorized-signers)
        
        ;; Update analytics
        (increment-analytics "total-institutions")
        
        ;; Increment institution ID counter
        (var-set next-institution-id (+ institution-id u1))
        
        (ok institution-id)
    )
)

;; Register authorized signer for institution
(define-private (register-authorized-signer (signer principal))
    (let (
        (institution-lookup (unwrap-panic (map-get? institution-principals { principal: tx-sender })))
        (institution-id (get institution-id institution-lookup))
    )
        (map-set institution-authorizations
            { institution-id: institution-id, authorized-principal: signer }
            {
                role: "authorized-signer",
                permissions: (list "issue-credential" "revoke-credential" "update-status"),
                authorized-at: block-height,
                authorized-by: tx-sender,
                active: true
            }
        )
        signer
    )
)

;; Approve institution (admin only)
(define-public (approve-institution (institution-id uint))
    (let (
        (institution (unwrap! (map-get? institutions { institution-id: institution-id }) ERR_NOT_FOUND))
        (caller tx-sender)
    )
        ;; Check admin permissions
        (asserts! (is-eq caller (var-get system-admin)) ERR_UNAUTHORIZED)
        
        ;; Verify institution is in pending status
        (asserts! (is-eq (get status institution) STATUS_PENDING) ERR_INVALID_STATUS)
        
        ;; Update institution status
        (map-set institutions
            { institution-id: institution-id }
            (merge institution {
                status: STATUS_APPROVED,
                approved-at: (some block-height)
            })
        )
        
        ;; Update analytics
        (increment-analytics "approved-institutions")
        
        (ok true)
    )
)

;; Credential Issuance Functions

;; Issue new academic credential
(define-public (issue-credential
    (student-principal principal)
    (student-name (string-ascii 100))
    (student-id (string-ascii 50))
    (degree-type uint)
    (degree-name (string-ascii 100))
    (major (string-ascii 100))
    (minor (optional (string-ascii 100)))
    (graduation-date uint)
    (gpa (optional uint))
    (honors (optional (string-ascii 50)))
    (metadata (string-ascii 500))
    (digital-signature (buff 64))
)
    (let (
        (credential-id (var-get next-credential-id))
        (caller tx-sender)
        (institution-lookup (unwrap! (map-get? institution-principals { principal: caller }) ERR_UNAUTHORIZED))
        (institution-id (get institution-id institution-lookup))
        (institution (unwrap! (map-get? institutions { institution-id: institution-id }) ERR_NOT_FOUND))
        (credential-hash (hash160 u1)) ;; Simplified hash for demo
    )
        ;; Verify institution is approved
        (asserts! (is-eq (get status institution) STATUS_APPROVED) ERR_INSTITUTION_NOT_APPROVED)
        
        ;; Verify accreditation is still valid
        (asserts! (> (get accreditation-expires institution) block-height) ERR_EXPIRED)
        
        ;; Input validation
        (asserts! (> (len student-name) u0) ERR_INVALID_INPUT)
        (asserts! (> (len student-id) u0) ERR_INVALID_INPUT)
        (asserts! (> (len degree-name) u0) ERR_INVALID_INPUT)
        (asserts! (> (len major) u0) ERR_INVALID_INPUT)
        (asserts! (<= degree-type TYPE_DIPLOMA) ERR_INVALID_INPUT)
        (asserts! (<= graduation-date block-height) ERR_INVALID_INPUT)
        
        ;; Check if caller is authorized to issue credentials
        (asserts! (is-authorized-for-action caller institution-id "issue-credential") ERR_INSUFFICIENT_PERMISSIONS)
        
        ;; Create credential record
        (map-set credentials
            { credential-id: credential-id }
            {
                institution-id: institution-id,
                student-principal: student-principal,
                student-name: student-name,
                student-id: student-id,
                degree-type: degree-type,
                degree-name: degree-name,
                major: major,
                minor: minor,
                graduation-date: graduation-date,
                issued-date: block-height,
                expiry-date: none,
                gpa: gpa,
                honors: honors,
                credential-hash: credential-hash,
                status: CRED_STATUS_VALID,
                metadata: metadata,
                verification-count: u0,
                digital-signature: digital-signature,
                issuing-authority: caller
            }
        )
        
        ;; Map credential to student
        (map-set student-credentials
            { student-principal: student-principal, credential-id: credential-id }
            { owned: true, shared-with: (list) }
        )
        
        ;; Update institution credential count
        (map-set institutions
            { institution-id: institution-id }
            (merge institution {
                credential-count: (+ (get credential-count institution) u1)
            })
        )
        
        ;; Update analytics
        (increment-analytics "total-credentials")
        (increment-analytics (concat "credentials-type-" (int-to-ascii degree-type)))
        
        ;; Increment credential ID counter
        (var-set next-credential-id (+ credential-id u1))
        
        (ok credential-id)
    )
)

;; Issue multiple credentials in batch
(define-public (batch-issue-credentials
    (credential-data (list 50 {
        student-principal: principal,
        student-name: (string-ascii 100),
        student-id: (string-ascii 50),
        degree-type: uint,
        degree-name: (string-ascii 100),
        major: (string-ascii 100),
        minor: (optional (string-ascii 100)),
        graduation-date: uint,
        gpa: (optional uint),
        honors: (optional (string-ascii 50)),
        metadata: (string-ascii 500),
        digital-signature: (buff 64)
    }))
)
    (let (
        (batch-size (len credential-data))
        (caller tx-sender)
    )
        ;; Validate batch size
        (asserts! (<= batch-size (var-get max-batch-size)) ERR_BATCH_SIZE_EXCEEDED)
        (asserts! (> batch-size u0) ERR_INVALID_INPUT)
        
        ;; Process each credential
        (fold process-batch-credential credential-data (ok (list)))
    )
)

;; Helper function for batch processing
(define-private (process-batch-credential
    (credential-data {
        student-principal: principal,
        student-name: (string-ascii 100),
        student-id: (string-ascii 50),
        degree-type: uint,
        degree-name: (string-ascii 100),
        major: (string-ascii 100),
        minor: (optional (string-ascii 100)),
        graduation-date: uint,
        gpa: (optional uint),
        honors: (optional (string-ascii 50)),
        metadata: (string-ascii 500),
        digital-signature: (buff 64)
    })
    (previous-result (response (list 50 uint) uint))
)
    (match previous-result
        success (match (issue-credential
                        (get student-principal credential-data)
                        (get student-name credential-data)
                        (get student-id credential-data)
                        (get degree-type credential-data)
                        (get degree-name credential-data)
                        (get major credential-data)
                        (get minor credential-data)
                        (get graduation-date credential-data)
                        (get gpa credential-data)
                        (get honors credential-data)
                        (get metadata credential-data)
                        (get digital-signature credential-data))
            credential-id (ok (unwrap-panic (as-max-len? (append success credential-id) u50)))
            error (err error))
        error (err error)
    )
)

;; Verification Functions

;; Verify credential authenticity
(define-public (verify-credential
    (credential-id uint)
    (verifier-organization (string-ascii 100))
    (verification-type uint)
    (additional-checks (list 10 (string-ascii 50)))
)
    (let (
        (verification-id (var-get next-verification-id))
        (caller tx-sender)
        (credential (unwrap! (map-get? credentials { credential-id: credential-id }) ERR_NOT_FOUND))
        (institution (unwrap! (map-get? institutions { institution-id: (get institution-id credential) }) ERR_NOT_FOUND))
        (verification-hash (hash160 u2)) ;; Simplified hash for demo
    )
        ;; Validate verification type
        (asserts! (<= verification-type VERIFICATION_CUSTOM) ERR_INVALID_INPUT)
        
        ;; Check if credential is valid
        (asserts! (is-eq (get status credential) CRED_STATUS_VALID) ERR_CREDENTIAL_REVOKED)
        
        ;; Check if institution is still approved
        (asserts! (is-eq (get status institution) STATUS_APPROVED) ERR_INSTITUTION_NOT_APPROVED)
        
        ;; Check privacy settings
        (asserts! (can-verify-credential caller (get student-principal credential)) ERR_INSUFFICIENT_PERMISSIONS)
        
        ;; Charge verification fee
        (try! (stx-transfer? (var-get verification-fee) caller (as-contract tx-sender)))
        
        ;; Create verification record
        (map-set verifications
            { verification-id: verification-id }
            {
                credential-id: credential-id,
                verifier-principal: caller,
                verifier-organization: verifier-organization,
                verification-type: verification-type,
                requested-at: block-height,
                completed-at: (some block-height),
                result: (some true),
                verification-hash: verification-hash,
                report-ipfs-hash: none,
                fee-paid: (var-get verification-fee),
                additional-checks: additional-checks
            }
        )
        
        ;; Update credential verification count
        (map-set credentials
            { credential-id: credential-id }
            (merge credential {
                verification-count: (+ (get verification-count credential) u1)
            })
        )
        
        ;; Update institution verification count
        (map-set institutions
            { institution-id: (get institution-id credential) }
            (merge institution {
                verification-count: (+ (get verification-count institution) u1)
            })
        )
        
        ;; Update analytics
        (increment-analytics "total-verifications")
        (increment-analytics (concat "verifications-type-" (int-to-ascii verification-type)))
        
        ;; Increment verification ID counter
        (var-set next-verification-id (+ verification-id u1))
        
        (ok {
            verification-id: verification-id,
            result: true,
            credential-valid: true,
            institution-accredited: true,
            verification-hash: verification-hash,
            verified-at: block-height
        })
    )
)

;; Bulk verification for multiple credentials
(define-public (bulk-verify-credentials
    (credential-ids (list 100 uint))
    (verifier-organization (string-ascii 100))
)
    (let (
        (batch-id (var-get next-verification-id))
        (caller tx-sender)
        (credential-count (len credential-ids))
        (total-fee (* (var-get verification-fee) credential-count))
    )
        ;; Validate input
        (asserts! (> credential-count u0) ERR_INVALID_INPUT)
        (asserts! (<= credential-count (var-get max-batch-size)) ERR_BATCH_SIZE_EXCEEDED)
        
        ;; Charge total verification fee
        (try! (stx-transfer? total-fee caller (as-contract tx-sender)))
        
        ;; Process bulk verification
        (let (
            (results (fold process-bulk-verification credential-ids {
                verifier: caller,
                organization: verifier-organization,
                successful: u0,
                failed: u0,
                results: (list)
            }))
        )
            ;; Create batch verification record
            (map-set batch-verifications
                { batch-id: batch-id }
                {
                    verifier-principal: caller,
                    credential-ids: credential-ids,
                    initiated-at: block-height,
                    completed-at: (some block-height),
                    total-credentials: credential-count,
                    successful-verifications: (get successful results),
                    failed-verifications: (get failed results),
                    total-fee-paid: total-fee
                }
            )
            
            ;; Update analytics
            (increment-analytics "bulk-verifications")
            (increment-analytics "bulk-verification-credentials")
            
            ;; Increment verification ID counter
            (var-set next-verification-id (+ batch-id u1))
            
            (ok {
                batch-id: batch-id,
                total-processed: credential-count,
                successful: (get successful results),
                failed: (get failed results),
                results: (get results results)
            })
        )
    )
)

;; Helper function for bulk verification processing
(define-private (process-bulk-verification
    (credential-id uint)
    (context {
        verifier: principal,
        organization: (string-ascii 100),
        successful: uint,
        failed: uint,
        results: (list 100 { credential-id: uint, valid: bool, reason: (optional (string-ascii 100)) })
    })
)
    (let (
        (credential (map-get? credentials { credential-id: credential-id }))
    )
        (match credential
            cred (if (and
                        (is-eq (get status cred) CRED_STATUS_VALID)
                        (can-verify-credential (get verifier context) (get student-principal cred))
                    )
                    (merge context {
                        successful: (+ (get successful context) u1),
                        results: (unwrap-panic (as-max-len?
                            (append (get results context) {
                                credential-id: credential-id,
                                valid: true,
                                reason: none
                            }) u100))
                    })
                    (merge context {
                        failed: (+ (get failed context) u1),
                        results: (unwrap-panic (as-max-len?
                            (append (get results context) {
                                credential-id: credential-id,
                                valid: false,
                                reason: (some "Invalid status or insufficient permissions")
                            }) u100))
                    })
                )
            (merge context {
                failed: (+ (get failed context) u1),
                results: (unwrap-panic (as-max-len?
                    (append (get results context) {
                        credential-id: credential-id,
                        valid: false,
                        reason: (some "Credential not found")
                    }) u100))
            })
        )
    )
)

;; Credential Management Functions

;; Revoke credential
(define-public (revoke-credential
    (credential-id uint)
    (reason (string-ascii 200))
    (supporting-evidence (optional (string-ascii 200)))
)
    (let (
        (credential (unwrap! (map-get? credentials { credential-id: credential-id }) ERR_NOT_FOUND))
        (caller tx-sender)
        (institution-lookup (map-get? institution-principals { principal: caller }))
    )
        ;; Verify caller has authority to revoke
        (asserts! (or
            (is-eq caller (get issuing-authority credential))
            (and
                (is-some institution-lookup)
                (is-eq (get institution-id (unwrap-panic institution-lookup))
                       (get institution-id credential))
                (is-authorized-for-action caller (get institution-id credential) "revoke-credential")
            )
            (is-eq caller (var-get system-admin))
        ) ERR_UNAUTHORIZED)
        
        ;; Verify credential is not already revoked
        (asserts! (is-eq (get status credential) CRED_STATUS_VALID) ERR_INVALID_STATUS)
        
        ;; Update credential status
        (map-set credentials
            { credential-id: credential-id }
            (merge credential { status: CRED_STATUS_REVOKED })
        )
        
        ;; Create revocation record
        (map-set revocations
            { credential-id: credential-id }
            {
                revoked-at: block-height,
                revoked-by: caller,
                reason: reason,
                supporting-evidence: supporting-evidence,
                notification-sent: false
            }
        )
        
        ;; Update analytics
        (increment-analytics "revoked-credentials")
        
        (ok true)
    )
)

;; Update credential status
(define-public (update-credential-status
    (credential-id uint)
    (new-status uint)
    (reason (optional (string-ascii 200)))
)
    (let (
        (credential (unwrap! (map-get? credentials { credential-id: credential-id }) ERR_NOT_FOUND))
        (caller tx-sender)
        (institution-lookup (map-get? institution-principals { principal: caller }))
    )
        ;; Validate status
        (asserts! (<= new-status CRED_STATUS_EXPIRED) ERR_INVALID_INPUT)
        
        ;; Verify caller has authority
        (asserts! (or
            (is-eq caller (get issuing-authority credential))
            (and
                (is-some institution-lookup)
                (is-eq (get institution-id (unwrap-panic institution-lookup))
                       (get institution-id credential))
                (is-authorized-for-action caller (get institution-id credential) "update-status")
            )
            (is-eq caller (var-get system-admin))
        ) ERR_UNAUTHORIZED)
        
        ;; Update credential status
        (map-set credentials
            { credential-id: credential-id }
            (merge credential { status: new-status })
        )
        
        ;; Update analytics based on new status
        (increment-analytics (concat "status-update-" (int-to-ascii new-status)))
        
        (ok true)
    )
)

;; Student and Privacy Functions

;; Update privacy settings
(define-public (update-privacy-settings
    (allow-public-verification bool)
    (require-consent bool)
    (auto-notify bool)
    (data-retention-period uint)
    (sharing-preferences (list 10 (string-ascii 50)))
)
    (let (
        (caller tx-sender)
    )
        (map-set privacy-settings
            { student-principal: caller }
            {
                allow-public-verification: allow-public-verification,
                require-consent: require-consent,
                auto-notify: auto-notify,
                data-retention-period: data-retention-period,
                sharing-preferences: sharing-preferences
            }
        )
        
        (ok true)
    )
)

;; Share credential with authorized verifier
(define-public (share-credential
    (credential-id uint)
    (verifier-principal principal)
    (duration uint)
)
    (let (
        (caller tx-sender)
        (ownership (unwrap! (map-get? student-credentials
            { student-principal: caller, credential-id: credential-id }) ERR_NOT_FOUND))
        (current-shared-list (get shared-with ownership))
    )
        ;; Verify ownership
        (asserts! (get owned ownership) ERR_UNAUTHORIZED)
        
        ;; Add verifier to shared list
        (map-set student-credentials
            { student-principal: caller, credential-id: credential-id }
            (merge ownership {
                shared-with: (unwrap! (as-max-len? (append current-shared-list verifier-principal) u50) ERR_INVALID_INPUT)
            })
        )
        
        (ok true)
    )
)

;; Analytics and Reporting Functions

;; Get institution statistics
(define-read-only (get-institution-stats (institution-id uint))
    (let (
        (institution (unwrap! (map-get? institutions { institution-id: institution-id }) ERR_NOT_FOUND))
    )
        (ok {
            credential-count: (get credential-count institution),
            verification-count: (get verification-count institution),
            status: (get status institution),
            registered-at: (get registered-at institution),
            accreditation-expires: (get accreditation-expires institution)
        })
    )
)

;; Get credential details
(define-read-only (get-credential-details (credential-id uint))
    (let (
        (credential (unwrap! (map-get? credentials { credential-id: credential-id }) ERR_NOT_FOUND))
        (institution (unwrap! (map-get? institutions { institution-id: (get institution-id credential) }) ERR_NOT_FOUND))
    )
        (ok {
            institution-name: (get name institution),
            student-name: (get student-name credential),
            degree-type: (get degree-type credential),
            degree-name: (get degree-name credential),
            major: (get major credential),
            minor: (get minor credential),
            graduation-date: (get graduation-date credential),
            status: (get status credential),
            verification-count: (get verification-count credential),
            issued-date: (get issued-date credential)
        })
    )
)

;; Get verification history
(define-read-only (get-verification-history (credential-id uint))
    (map-get? verifications { verification-id: credential-id })
)

;; Get system analytics
(define-read-only (get-system-analytics (key (string-ascii 50)))
    (default-to u0 (get value (map-get? system-analytics { key: key })))
)

;; Helper Functions

;; Check if user is authorized for specific action
(define-private (is-authorized-for-action (user principal) (institution-id uint) (action (string-ascii 30)))
    (let (
        (auth-record (map-get? institution-authorizations
            { institution-id: institution-id, authorized-principal: user }))
    )
        (match auth-record
            record (and
                (get active record)
                (is-some (index-of (get permissions record) action))
            )
            false
        )
    )
)

;; Check if credential can be verified by user
(define-private (can-verify-credential (verifier principal) (student principal))
    (let (
        (privacy (default-to
            {
                allow-public-verification: true,
                require-consent: false,
                auto-notify: true,
                data-retention-period: u157680000,
                sharing-preferences: (list)
            }
            (map-get? privacy-settings { student-principal: student })
        ))
    )
        (or
            (get allow-public-verification privacy)
            (not (get require-consent privacy))
        )
    )
)

;; Increment analytics counter
(define-private (increment-analytics (key (string-ascii 50)))
    (let (
        (current-value (get-system-analytics key))
    )
        (map-set system-analytics
            { key: key }
            { value: (+ current-value u1) }
        )
    )
)

;; Convert uint to string (simple implementation)
(define-private (int-to-ascii (value uint))
    (if (is-eq value u0) "0"
    (if (is-eq value u1) "1"
    (if (is-eq value u2) "2"
    (if (is-eq value u3) "3"
    (if (is-eq value u4) "4"
    (if (is-eq value u5) "5"
    (if (is-eq value u6) "6"
    (if (is-eq value u7) "7"
    (if (is-eq value u8) "8"
    (if (is-eq value u9) "9"
    "unknown"))))))))))
)

;; Administrative Functions

;; Update system parameters (admin only)
(define-public (update-system-parameters
    (verification-fee-new uint)
    (max-batch-size-new uint)
    (credential-validity-period-new uint)
)
    (let (
        (caller tx-sender)
    )
        ;; Check admin permissions
        (asserts! (is-eq caller (var-get system-admin)) ERR_UNAUTHORIZED)
        
        ;; Update parameters
        (var-set verification-fee verification-fee-new)
        (var-set max-batch-size max-batch-size-new)
        (var-set credential-validity-period credential-validity-period-new)
        
        (ok true)
    )
)

;; Transfer admin privileges
(define-public (transfer-admin (new-admin principal))
    (let (
        (caller tx-sender)
    )
        ;; Check current admin
        (asserts! (is-eq caller (var-get system-admin)) ERR_UNAUTHORIZED)
        
        ;; Transfer admin privileges
        (var-set system-admin new-admin)
        
        (ok true)
    )
)

;; Emergency functions

;; Emergency suspend institution
(define-public (emergency-suspend-institution (institution-id uint) (reason (string-ascii 200)))
    (let (
        (institution (unwrap! (map-get? institutions { institution-id: institution-id }) ERR_NOT_FOUND))
        (caller tx-sender)
    )
        ;; Check admin permissions
        (asserts! (is-eq caller (var-get system-admin)) ERR_UNAUTHORIZED)
        
        ;; Update institution status
        (map-set institutions
            { institution-id: institution-id }
            (merge institution { status: STATUS_SUSPENDED })
        )
        
        ;; Update analytics
        (increment-analytics "emergency-suspensions")
        
        (ok true)
    )
)

;; Initialize contract
(define-private (initialize-contract)
    (begin
        ;; Set initial analytics
        (map-set system-analytics { key: "total-institutions" } { value: u0 })
        (map-set system-analytics { key: "approved-institutions" } { value: u0 })
        (map-set system-analytics { key: "total-credentials" } { value: u0 })
        (map-set system-analytics { key: "total-verifications" } { value: u0 })
        (map-set system-analytics { key: "revoked-credentials" } { value: u0 })
        (map-set system-analytics { key: "bulk-verifications" } { value: u0 })
        (map-set system-analytics { key: "emergency-suspensions" } { value: u0 })
        true
    )
)

;; Initialize the contract on deployment
(initialize-contract)