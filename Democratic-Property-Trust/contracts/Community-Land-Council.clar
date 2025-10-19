;; Community Land Trust Governance Contract
;; A decentralized system for managing collective land ownership through tokenized shares
;; Enables democratic governance, transparent land allocation, and community-driven decision making
;; Members purchase ownership shares, vote on proposals, and request land usage rights

;; Error codes for access control violations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-MINIMUM-SHARES-REQUIRED (err u109))

;; Error codes for invalid operations
(define-constant ERR-INSUFFICIENT-SHARES (err u101))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-INVALID-INPUT (err u112))
(define-constant ERR-TRANSFER-FAILED (err u108))

;; Error codes for resource not found
(define-constant ERR-LAND-NOT-FOUND (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u104))

;; Error codes for state conflicts
(define-constant ERR-LAND-ALREADY-EXISTS (err u103))
(define-constant ERR-LAND-OCCUPIED (err u110))
(define-constant ERR-PROPOSAL-EXPIRED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))

;; System configuration constants
(define-constant contract-owner tx-sender)
(define-constant minimum-governance-shares u100)
(define-constant voting-period-blocks u144)
(define-constant maximum-total-shares u1000000)

;; State tracking variables for the entire system
(define-data-var currently-issued-shares uint u0)
(define-data-var next-available-land-identifier uint u1)
(define-data-var next-available-proposal-identifier uint u1)
(define-data-var is-governance-active bool true)

;; Storage for land parcel records with location and occupancy details
(define-map land-registry
    uint
    {
        geographic-location: (string-ascii 100),
        parcel-area-square-meters: uint,
        designated-use-category: (string-ascii 50),
        currently-in-use: bool,
        current-user: (optional principal),
        usage-period-end-block: (optional uint)
    }
)

;; Storage for member ownership and governance power
(define-map member-ownership-records principal uint)
(define-map member-governance-weight principal uint)

;; Storage for community governance proposals
(define-map community-proposals
    uint
    {
        proposal-title: (string-ascii 100),
        proposal-details: (string-ascii 500),
        submitted-by: principal,
        supporting-votes: uint,
        opposing-votes: uint,
        submission-block-height: uint,
        voting-deadline-block: uint,
        has-been-executed: bool
    }
)

;; Storage tracking which members voted on which proposals
(define-map recorded-votes {proposal-identifier: uint, member-address: principal} bool)

;; Storage for land usage applications and their status
(define-map usage-applications
    {parcel-identifier: uint, applicant-address: principal}
    {
        application-block-height: uint,
        requested-duration-blocks: uint,
        intended-purpose-description: (string-ascii 200),
        application-approved: bool
    }
)

;; Validates that a string has content and doesn't exceed maximum length
(define-private (validate-string-content (input-string (string-ascii 500)))
    (and (> (len input-string) u0) (<= (len input-string) u500))
)

;; Validates geographic location string format and length
(define-private (validate-location-string (location-input (string-ascii 100)))
    (and (> (len location-input) u0) (<= (len location-input) u100))
)

;; Validates land use category string format and length
(define-private (validate-use-category (category-input (string-ascii 50)))
    (and (> (len category-input) u0) (<= (len category-input) u50))
)

;; Validates intended purpose description string format and length
(define-private (validate-purpose-description (purpose-input (string-ascii 200)))
    (and (> (len purpose-input) u0) (<= (len purpose-input) u200))
)

;; Validates proposal title string format and length
(define-private (validate-proposal-title (title-input (string-ascii 100)))
    (and (> (len title-input) u0) (<= (len title-input) u100))
)

;; Validates proposal description string format and length
(define-private (validate-proposal-description (description-input (string-ascii 500)))
    (and (> (len description-input) u0) (<= (len description-input) u500))
)

;; Validates that a principal address is legitimate and not a burn address
(define-private (validate-principal-address (user-address principal))
    (not (is-eq user-address 'SP000000000000000000002Q6VF78))
)

;; Allows members to acquire ownership shares in the community land trust
;; Each share represents fractional ownership and grants governance rights
;; Parameters: number-of-shares - quantity of shares to purchase
;; Returns: number of shares successfully purchased
(define-public (acquire-ownership-shares (number-of-shares uint))
    (let (
        (existing-member-shares (default-to u0 (map-get? member-ownership-records tx-sender)))
        (projected-total-shares (+ (var-get currently-issued-shares) number-of-shares))
    )
        ;; Ensure purchase amount is valid and system has capacity
        (asserts! (> number-of-shares u0) ERR-INVALID-AMOUNT)
        (asserts! (<= projected-total-shares maximum-total-shares) ERR-INSUFFICIENT-SHARES)
        
        ;; Update member's ownership position
        (map-set member-ownership-records tx-sender (+ existing-member-shares number-of-shares))
        
        ;; Track total shares in circulation
        (var-set currently-issued-shares projected-total-shares)
        
        ;; Grant equivalent voting power to member
        (map-set member-governance-weight tx-sender (+ existing-member-shares number-of-shares))
        
        (ok number-of-shares)
    )
)

;; Enables share transfers between community members
;; Useful for members exiting the trust or transferring ownership stakes
;; Parameters: receiving-member - recipient address, transfer-amount - shares to transfer
;; Returns: confirmation of successful transfer
(define-public (transfer-ownership-shares (receiving-member principal) (transfer-amount uint))
    (let (
        (sender-current-shares (default-to u0 (map-get? member-ownership-records tx-sender)))
        (recipient-current-shares (default-to u0 (map-get? member-ownership-records receiving-member)))
    )
        ;; Validate transfer parameters
        (asserts! (validate-principal-address receiving-member) ERR-INVALID-INPUT)
        (asserts! (> transfer-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq tx-sender receiving-member)) ERR-INVALID-INPUT)
        
        ;; Verify sender has sufficient shares
        (asserts! (>= sender-current-shares transfer-amount) ERR-INSUFFICIENT-SHARES)
        
        ;; Deduct shares from sender
        (map-set member-ownership-records tx-sender (- sender-current-shares transfer-amount))
        (map-set member-governance-weight tx-sender (- sender-current-shares transfer-amount))
        
        ;; Credit shares to recipient
        (map-set member-ownership-records receiving-member (+ recipient-current-shares transfer-amount))
        (map-set member-governance-weight receiving-member (+ recipient-current-shares transfer-amount))
        
        (ok true)
    )
)

;; Registers new land parcels into the community trust
;; Only executable by contract administrator to maintain data integrity
;; Parameters: location-description, area-size, usage-category
;; Returns: unique identifier for the newly registered parcel
(define-public (register-new-land-parcel (location-description (string-ascii 100)) (area-size uint) (usage-category (string-ascii 50)))
    (let (
        (assigned-parcel-id (var-get next-available-land-identifier))
    )
        ;; Restrict registration to authorized administrator
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate all parcel information
        (asserts! (validate-location-string location-description) ERR-INVALID-INPUT)
        (asserts! (validate-use-category usage-category) ERR-INVALID-INPUT)
        (asserts! (> area-size u0) ERR-INVALID-AMOUNT)
        
        ;; Create parcel record in registry
        (map-set land-registry assigned-parcel-id {
            geographic-location: location-description,
            parcel-area-square-meters: area-size,
            designated-use-category: usage-category,
            currently-in-use: false,
            current-user: none,
            usage-period-end-block: none
        })
        
        ;; Increment identifier for subsequent registrations
        (var-set next-available-land-identifier (+ assigned-parcel-id u1))
        
        (ok assigned-parcel-id)
    )
)

;; Submits application for using specific land parcel
;; Requires minimum share ownership to ensure member commitment
;; Parameters: parcel-id, duration-in-blocks, usage-purpose
;; Returns: confirmation of application submission
(define-public (submit-land-usage-application (parcel-id uint) (duration-in-blocks uint) (usage-purpose (string-ascii 200)))
    (let (
        (applicant-share-balance (default-to u0 (map-get? member-ownership-records tx-sender)))
        (parcel-details (unwrap! (map-get? land-registry parcel-id) ERR-LAND-NOT-FOUND))
    )
        ;; Validate application parameters
        (asserts! (> parcel-id u0) ERR-INVALID-INPUT)
        (asserts! (validate-purpose-description usage-purpose) ERR-INVALID-INPUT)
        (asserts! (> duration-in-blocks u0) ERR-INVALID-DURATION)
        
        ;; Verify applicant meets membership requirements
        (asserts! (>= applicant-share-balance minimum-governance-shares) ERR-MINIMUM-SHARES-REQUIRED)
        
        ;; Confirm parcel availability
        (asserts! (not (get currently-in-use parcel-details)) ERR-LAND-OCCUPIED)
        
        ;; Record application for administrator review
        (map-set usage-applications {parcel-identifier: parcel-id, applicant-address: tx-sender} {
            application-block-height: block-height,
            requested-duration-blocks: duration-in-blocks,
            intended-purpose-description: usage-purpose,
            application-approved: false
        })
        
        (ok true)
    )
)

;; Processes and approves land usage applications
;; Administrator reviews applications and grants usage rights
;; Parameters: parcel-id, applicant-address
;; Returns: confirmation of approval and occupancy assignment
(define-public (authorize-land-usage (parcel-id uint) (applicant-address principal))
    (let (
        (application-details (unwrap! (map-get? usage-applications {parcel-identifier: parcel-id, applicant-address: applicant-address}) ERR-PROPOSAL-NOT-FOUND))
        (parcel-details (unwrap! (map-get? land-registry parcel-id) ERR-LAND-NOT-FOUND))
        (calculated-end-block (+ block-height (get requested-duration-blocks application-details)))
    )
        ;; Restrict approval to authorized administrator
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate approval parameters
        (asserts! (validate-principal-address applicant-address) ERR-INVALID-INPUT)
        (asserts! (> parcel-id u0) ERR-INVALID-INPUT)
        
        ;; Verify parcel remains available
        (asserts! (not (get currently-in-use parcel-details)) ERR-LAND-OCCUPIED)
        
        ;; Assign parcel to approved user
        (map-set land-registry parcel-id (merge parcel-details {
            currently-in-use: true,
            current-user: (some applicant-address),
            usage-period-end-block: (some calculated-end-block)
        }))
        
        ;; Update application status
        (map-set usage-applications {parcel-identifier: parcel-id, applicant-address: applicant-address}
            (merge application-details {application-approved: true}))
        
        (ok true)
    )
)

;; Releases land parcel back to available pool
;; Can be called by current occupant or administrator
;; Parameters: parcel-id
;; Returns: confirmation of successful release
(define-public (return-land-to-pool (parcel-id uint))
    (let (
        (parcel-details (unwrap! (map-get? land-registry parcel-id) ERR-LAND-NOT-FOUND))
        (current-occupant (unwrap! (get current-user parcel-details) ERR-UNAUTHORIZED-ACCESS))
        (end-block (unwrap! (get usage-period-end-block parcel-details) ERR-UNAUTHORIZED-ACCESS))
    )
        ;; Validate parcel identifier
        (asserts! (> parcel-id u0) ERR-INVALID-INPUT)
        
        ;; Verify authorization to release parcel
        (asserts! (or (is-eq tx-sender current-occupant) (is-eq tx-sender contract-owner)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Clear occupancy and return to available status
        (map-set land-registry parcel-id (merge parcel-details {
            currently-in-use: false,
            current-user: none,
            usage-period-end-block: none
        }))
        
        (ok true)
    )
)

;; Initiates new governance proposal for community voting
;; Requires minimum shares to prevent spam proposals
;; Parameters: title-text, description-text
;; Returns: unique identifier for the created proposal
(define-public (submit-governance-proposal (title-text (string-ascii 100)) (description-text (string-ascii 500)))
    (let (
        (assigned-proposal-id (var-get next-available-proposal-identifier))
        (proposer-share-balance (default-to u0 (map-get? member-ownership-records tx-sender)))
    )
        ;; Verify governance system is operational
        (asserts! (var-get is-governance-active) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (>= proposer-share-balance minimum-governance-shares) ERR-MINIMUM-SHARES-REQUIRED)
        
        ;; Validate proposal content
        (asserts! (validate-proposal-title title-text) ERR-INVALID-INPUT)
        (asserts! (validate-proposal-description description-text) ERR-INVALID-INPUT)
        
        ;; Create proposal record
        (map-set community-proposals assigned-proposal-id {
            proposal-title: title-text,
            proposal-details: description-text,
            submitted-by: tx-sender,
            supporting-votes: u0,
            opposing-votes: u0,
            submission-block-height: block-height,
            voting-deadline-block: (+ block-height voting-period-blocks),
            has-been-executed: false
        })
        
        ;; Increment identifier for subsequent proposals
        (var-set next-available-proposal-identifier (+ assigned-proposal-id u1))
        
        (ok assigned-proposal-id)
    )
)

;; Records member vote on active governance proposal
;; Voting power weighted by share ownership
;; Parameters: proposal-id, support-proposal (true for yes, false for no)
;; Returns: confirmation of vote recording
(define-public (cast-vote-on-proposal (proposal-id uint) (support-proposal bool))
    (let (
        (proposal-details (unwrap! (map-get? community-proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-weight (default-to u0 (map-get? member-governance-weight tx-sender)))
        (vote-record-key {proposal-identifier: proposal-id, member-address: tx-sender})
    )
        ;; Validate proposal identifier
        (asserts! (> proposal-id u0) ERR-INVALID-INPUT)
        
        ;; Prevent duplicate voting and verify eligibility
        (asserts! (is-none (map-get? recorded-votes vote-record-key)) ERR-ALREADY-VOTED)
        (asserts! (>= voter-weight minimum-governance-shares) ERR-MINIMUM-SHARES-REQUIRED)
        
        ;; Verify proposal voting period is active
        (asserts! (< block-height (get voting-deadline-block proposal-details)) ERR-PROPOSAL-EXPIRED)
        
        ;; Record vote to prevent duplicate voting
        (map-set recorded-votes vote-record-key true)
        
        ;; Apply weighted vote to appropriate tally
        (if support-proposal
            (map-set community-proposals proposal-id (merge proposal-details {
                supporting-votes: (+ (get supporting-votes proposal-details) voter-weight)
            }))
            (map-set community-proposals proposal-id (merge proposal-details {
                opposing-votes: (+ (get opposing-votes proposal-details) voter-weight)
            }))
        )
        
        (ok true)
    )
)

;; Retrieves current share balance for specific member
;; Parameters: member-address
;; Returns: number of shares owned by member
(define-read-only (query-member-share-balance (member-address principal))
    (default-to u0 (map-get? member-ownership-records member-address))
)

;; Retrieves governance voting power for specific member
;; Parameters: member-address
;; Returns: voting weight based on share ownership
(define-read-only (query-member-voting-weight (member-address principal))
    (default-to u0 (map-get? member-governance-weight member-address))
)

;; Retrieves complete details for specific land parcel
;; Parameters: parcel-id
;; Returns: all parcel information including occupancy status
(define-read-only (query-land-parcel-details (parcel-id uint))
    (map-get? land-registry parcel-id)
)

;; Retrieves complete details for specific governance proposal
;; Parameters: proposal-id
;; Returns: all proposal information including vote tallies
(define-read-only (query-proposal-details (proposal-id uint))
    (map-get? community-proposals proposal-id)
)

;; Checks if member has voted on specific proposal
;; Parameters: proposal-id, member-address
;; Returns: true if member has voted, false otherwise
(define-read-only (check-voting-record (proposal-id uint) (member-address principal))
    (is-some (map-get? recorded-votes {proposal-identifier: proposal-id, member-address: member-address}))
)

;; Retrieves land usage application details
;; Parameters: parcel-id, applicant-address
;; Returns: application information and approval status
(define-read-only (query-usage-application (parcel-id uint) (applicant-address principal))
    (map-get? usage-applications {parcel-identifier: parcel-id, applicant-address: applicant-address})
)

;; Retrieves total number of shares currently in circulation
;; Returns: count of all issued shares across all members
(define-read-only (query-total-circulating-shares)
    (var-get currently-issued-shares)
)

;; Calculates remaining shares available for purchase
;; Returns: number of shares that can still be acquired
(define-read-only (calculate-remaining-share-capacity)
    (- maximum-total-shares (var-get currently-issued-shares))
)

;; Determines if land parcel is available for usage applications
;; Parameters: parcel-id
;; Returns: true if available, false if occupied or non-existent
(define-read-only (check-parcel-availability (parcel-id uint))
    (match (map-get? land-registry parcel-id)
        parcel-details (not (get currently-in-use parcel-details))
        false
    )
)

;; Toggles governance system availability
;; Administrator can enable or disable proposal creation and voting
;; Returns: new governance system status
(define-public (toggle-governance-system)
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (var-set is-governance-active (not (var-get is-governance-active)))
        (ok (var-get is-governance-active))
    )
)