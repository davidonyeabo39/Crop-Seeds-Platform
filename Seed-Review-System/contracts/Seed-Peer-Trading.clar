;; Decentralized Agricultural Seed Marketplace Smart Contract
;; A peer-to-peer trading platform enabling farmers to purchase quality seeds directly from verified suppliers.
;; Features include escrow-protected transactions, seller reputation tracking, quality assurance metrics,
;; dispute resolution system, and transparent pricing without intermediaries.

(define-constant contract-owner tx-sender)

;; Error constants for transaction failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-PERMISSION-DENIED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-DUPLICATE-ENTRY (err u105))
(define-constant ERR-INVALID-STATE (err u106))
(define-constant ERR-LISTING-EXPIRED (err u107))
(define-constant ERR-INVALID-RATING-VALUE (err u108))
(define-constant ERR-REVIEW-ALREADY-SUBMITTED (err u109))
(define-constant ERR-DISPUTE-ALREADY-FILED (err u110))
(define-constant ERR-INVALID-RESOLUTION (err u111))
(define-constant ERR-VALIDATION-FAILED (err u112))

;; Order status constants
(define-constant status-pending u0)
(define-constant status-confirmed u1)
(define-constant status-shipped u2)
(define-constant status-delivered u3)
(define-constant status-completed u4)
(define-constant status-disputed u5)
(define-constant status-cancelled u6)

;; Platform configuration variables
(define-data-var next-listing-id uint u1)
(define-data-var next-order-id uint u1)
(define-data-var next-dispute-id uint u1)
(define-data-var platform-fee-percentage uint u250)
(define-data-var minimum-seller-stake uint u1000000)

;; Seed listing storage
(define-map seed-listings
    { listing-id: uint }
    {
        seller: principal,
        crop-type: (string-ascii 50),
        variety-name: (string-ascii 50),
        description: (string-ascii 500),
        price-per-unit: uint,
        available-quantity: uint,
        germination-rate: uint,
        maturity-days: uint,
        is-organic: bool,
        created-at-block: uint,
        expires-at-block: uint,
        listing-status: uint
    }
)

;; Purchase order storage
(define-map purchase-orders
    { order-id: uint }
    {
        listing-id: uint,
        buyer: principal,
        seller: principal,
        quantity: uint,
        total-price: uint,
        shipping-address: (string-ascii 200),
        created-at-block: uint,
        shipped-at-block: (optional uint),
        delivered-at-block: (optional uint),
        order-status: uint
    }
)

;; Seller profile storage
(define-map seller-profiles
    { seller: principal }
    {
        total-sales: uint,
        review-count: uint,
        average-rating: uint,
        staked-collateral: uint,
        reputation-score: uint,
        joined-at-block: uint
    }
)

;; Customer review storage
(define-map order-reviews
    { order-id: uint, reviewer: principal }
    {
        rating: uint,
        comment: (string-ascii 500),
        submitted-at-block: uint
    }
)

;; Dispute case storage
(define-map dispute-cases
    { dispute-id: uint }
    {
        order-id: uint,
        complainant: principal,
        respondent: principal,
        reason: (string-ascii 500),
        evidence: (string-ascii 1000),
        filed-at-block: uint,
        resolved-at-block: (optional uint),
        resolution-details: (optional (string-ascii 500)),
        moderator: (optional principal)
    }
)

;; Escrow balance storage
(define-map escrow-balances
    { order-id: uint }
    { amount: uint }
)

;; Seller stake storage
(define-map seller-stakes
    { seller: principal }
    { amount: uint }
)

;; Validates that a string is not empty
(define-private (is-valid-string (text (string-ascii 1000)))
    (> (len text) u0)
)

;; Validates that a number falls within specified bounds
(define-private (is-within-range (value uint) (min-value uint) (max-value uint))
    (and (>= value min-value) (<= value max-value))
)

;; Checks if a listing exists and is valid
(define-private (listing-exists (listing-id uint))
    (and 
        (> listing-id u0)
        (< listing-id (var-get next-listing-id))
        (is-some (map-get? seed-listings { listing-id: listing-id }))
    )
)

;; Checks if an order exists and is valid
(define-private (order-exists (order-id uint))
    (and 
        (> order-id u0)
        (< order-id (var-get next-order-id))
        (is-some (map-get? purchase-orders { order-id: order-id }))
    )
)

;; Checks if a dispute exists and is valid
(define-private (dispute-exists (dispute-id uint))
    (and 
        (> dispute-id u0)
        (< dispute-id (var-get next-dispute-id))
        (is-some (map-get? dispute-cases { dispute-id: dispute-id }))
    )
)

;; Retrieves listing information
(define-read-only (get-listing (listing-id uint))
    (map-get? seed-listings { listing-id: listing-id })
)

;; Retrieves order information
(define-read-only (get-order (order-id uint))
    (map-get? purchase-orders { order-id: order-id })
)

;; Retrieves seller profile
(define-read-only (get-seller-profile (seller principal))
    (map-get? seller-profiles { seller: seller })
)

;; Retrieves order review
(define-read-only (get-review (order-id uint) (reviewer principal))
    (map-get? order-reviews { order-id: order-id, reviewer: reviewer })
)

;; Retrieves dispute information
(define-read-only (get-dispute (dispute-id uint))
    (map-get? dispute-cases { dispute-id: dispute-id })
)

;; Retrieves escrow balance for an order
(define-read-only (get-escrow-balance (order-id uint))
    (map-get? escrow-balances { order-id: order-id })
)

;; Retrieves seller stake balance
(define-read-only (get-seller-stake (seller principal))
    (map-get? seller-stakes { seller: seller })
)

;; Returns current platform fee
(define-read-only (get-platform-fee)
    (var-get platform-fee-percentage)
)

;; Returns minimum required stake
(define-read-only (get-minimum-stake)
    (var-get minimum-seller-stake)
)

;; Calculates platform fee for a transaction
(define-read-only (calculate-fee (total-price uint))
    (/ (* total-price (var-get platform-fee-percentage)) u10000)
)

;; Registers a new seller with collateral deposit
(define-public (register-seller (stake-amount uint))
    (let (
        (current-stake (default-to u0 (get amount (map-get? seller-stakes { seller: tx-sender }))))
        (existing-profile (map-get? seller-profiles { seller: tx-sender }))
        (new-total-stake (+ current-stake stake-amount))
    )
        (asserts! (is-within-range stake-amount (var-get minimum-seller-stake) u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (>= stake-amount (var-get minimum-seller-stake)) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
        (map-set seller-stakes
            { seller: tx-sender }
            { amount: new-total-stake }
        )
        (match existing-profile
            profile
                (map-set seller-profiles
                    { seller: tx-sender }
                    (merge profile { staked-collateral: new-total-stake })
                )
            (map-set seller-profiles
                { seller: tx-sender }
                {
                    total-sales: u0,
                    review-count: u0,
                    average-rating: u0,
                    staked-collateral: new-total-stake,
                    reputation-score: u0,
                    joined-at-block: block-height
                }
            )
        )
        (ok true)
    )
)

;; Creates a new seed listing
(define-public (create-listing 
    (crop-type (string-ascii 50))
    (variety-name (string-ascii 50))
    (description (string-ascii 500))
    (price-per-unit uint)
    (available-quantity uint)
    (germination-rate uint)
    (maturity-days uint)
    (is-organic bool)
    (duration-in-blocks uint)
)
    (let (
        (listing-id (var-get next-listing-id))
        (seller-profile (map-get? seller-profiles { seller: tx-sender }))
    )
        (asserts! (is-valid-string crop-type) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string variety-name) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string description) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range price-per-unit u1 u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range available-quantity u1 u1000000000) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range germination-rate u0 u100) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range maturity-days u1 u1000) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range duration-in-blocks u1 u1000000) ERR-VALIDATION-FAILED)
        (asserts! (is-some seller-profile) ERR-PERMISSION-DENIED)
        (map-set seed-listings
            { listing-id: listing-id }
            {
                seller: tx-sender,
                crop-type: crop-type,
                variety-name: variety-name,
                description: description,
                price-per-unit: price-per-unit,
                available-quantity: available-quantity,
                germination-rate: germination-rate,
                maturity-days: maturity-days,
                is-organic: is-organic,
                created-at-block: block-height,
                expires-at-block: (+ block-height duration-in-blocks),
                listing-status: status-pending
            }
        )
        (var-set next-listing-id (+ listing-id u1))
        (ok listing-id)
    )
)

;; Cancels an active listing
(define-public (cancel-listing (listing-id uint))
    (let (
        (listing (unwrap! (map-get? seed-listings { listing-id: listing-id }) ERR-RESOURCE-NOT-FOUND))
    )
        (asserts! (listing-exists listing-id) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender (get seller listing)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get listing-status listing) status-pending) ERR-INVALID-STATE)
        (map-set seed-listings
            { listing-id: listing-id }
            (merge listing { listing-status: status-cancelled })
        )
        (ok true)
    )
)

;; Creates a new purchase order
(define-public (create-order 
    (listing-id uint) 
    (quantity uint)
    (shipping-address (string-ascii 200))
)
    (let (
        (listing (unwrap! (map-get? seed-listings { listing-id: listing-id }) ERR-RESOURCE-NOT-FOUND))
        (order-id (var-get next-order-id))
        (total-price (* (get price-per-unit listing) quantity))
        (platform-fee (calculate-fee total-price))
    )
        (asserts! (listing-exists listing-id) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range quantity u1 u1000000000) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string shipping-address) ERR-VALIDATION-FAILED)
        (asserts! (is-eq (get listing-status listing) status-pending) ERR-INVALID-STATE)
        (asserts! (>= (get available-quantity listing) quantity) ERR-INSUFFICIENT-BALANCE)
        (asserts! (< block-height (get expires-at-block listing)) ERR-LISTING-EXPIRED)
        (try! (stx-transfer? total-price tx-sender (as-contract tx-sender)))
        (map-set escrow-balances
            { order-id: order-id }
            { amount: total-price }
        )
        (map-set purchase-orders
            { order-id: order-id }
            {
                listing-id: listing-id,
                buyer: tx-sender,
                seller: (get seller listing),
                quantity: quantity,
                total-price: total-price,
                shipping-address: shipping-address,
                created-at-block: block-height,
                shipped-at-block: none,
                delivered-at-block: none,
                order-status: status-confirmed
            }
        )
        (map-set seed-listings
            { listing-id: listing-id }
            (merge listing { 
                available-quantity: (- (get available-quantity listing) quantity),
                listing-status: (if (is-eq (- (get available-quantity listing) quantity) u0) status-confirmed status-pending)
            })
        )
        (var-set next-order-id (+ order-id u1))
        (ok order-id)
    )
)

;; Marks order as shipped by seller
(define-public (mark-shipped (order-id uint))
    (let (
        (order (unwrap! (map-get? purchase-orders { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
    )
        (asserts! (order-exists order-id) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender (get seller order)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get order-status order) status-confirmed) ERR-INVALID-STATE)
        (map-set purchase-orders
            { order-id: order-id }
            (merge order {
                order-status: status-shipped,
                shipped-at-block: (some block-height)
            })
        )
        (ok true)
    )
)

;; Confirms delivery and releases payment
(define-public (confirm-delivery (order-id uint))
    (let (
        (order (unwrap! (map-get? purchase-orders { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
        (escrow (unwrap! (map-get? escrow-balances { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
        (platform-fee (calculate-fee (get total-price order)))
        (seller-payment (- (get total-price order) platform-fee))
    )
        (asserts! (order-exists order-id) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender (get buyer order)) ERR-PERMISSION-DENIED)
        (asserts! (is-eq (get order-status order) status-shipped) ERR-INVALID-STATE)
        (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller order))))
        (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
        (map-delete escrow-balances { order-id: order-id })
        (map-set purchase-orders
            { order-id: order-id }
            (merge order {
                order-status: status-delivered,
                delivered-at-block: (some block-height)
            })
        )
        (let (
            (seller-profile (unwrap! (map-get? seller-profiles { seller: (get seller order) }) ERR-RESOURCE-NOT-FOUND))
        )
            (map-set seller-profiles
                { seller: (get seller order) }
                (merge seller-profile {
                    total-sales: (+ (get total-sales seller-profile) u1)
                })
            )
        )
        (ok true)
    )
)

;; Submits a review for a completed order
(define-public (submit-review 
    (order-id uint) 
    (rating uint) 
    (comment (string-ascii 500))
)
    (let (
        (order (unwrap! (map-get? purchase-orders { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
        (existing-review (map-get? order-reviews { order-id: order-id, reviewer: tx-sender }))
    )
        (asserts! (order-exists order-id) ERR-VALIDATION-FAILED)
        (asserts! (is-within-range rating u1 u5) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string comment) ERR-VALIDATION-FAILED)
        (asserts! (is-eq (get order-status order) status-delivered) ERR-INVALID-STATE)
        (asserts! (or (is-eq tx-sender (get buyer order)) (is-eq tx-sender (get seller order))) ERR-PERMISSION-DENIED)
        (asserts! (is-none existing-review) ERR-REVIEW-ALREADY-SUBMITTED)
        (map-set order-reviews
            { order-id: order-id, reviewer: tx-sender }
            {
                rating: rating,
                comment: comment,
                submitted-at-block: block-height
            }
        )
        (if (is-eq tx-sender (get buyer order))
            (let (
                (seller-profile (unwrap! (map-get? seller-profiles { seller: (get seller order) }) ERR-RESOURCE-NOT-FOUND))
                (current-reviews (get review-count seller-profile))
                (current-average (get average-rating seller-profile))
                (new-review-count (+ current-reviews u1))
                (new-average (/ (+ (* current-average current-reviews) (* rating u100)) new-review-count))
            )
                (map-set seller-profiles
                    { seller: (get seller order) }
                    (merge seller-profile {
                        review-count: new-review-count,
                        average-rating: new-average,
                        reputation-score: (+ (get reputation-score seller-profile) rating)
                    })
                )
            )
            true
        )
        (ok true)
    )
)

;; Files a dispute for an order
(define-public (file-dispute 
    (order-id uint) 
    (reason (string-ascii 500))
    (evidence (string-ascii 1000))
)
    (let (
        (order (unwrap! (map-get? purchase-orders { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
        (dispute-id (var-get next-dispute-id))
    )
        (asserts! (order-exists order-id) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string reason) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string evidence) ERR-VALIDATION-FAILED)
        (asserts! (or (is-eq tx-sender (get buyer order)) (is-eq tx-sender (get seller order))) ERR-PERMISSION-DENIED)
        (asserts! (not (is-eq (get order-status order) status-disputed)) ERR-DISPUTE-ALREADY-FILED)
        (map-set dispute-cases
            { dispute-id: dispute-id }
            {
                order-id: order-id,
                complainant: tx-sender,
                respondent: (if (is-eq tx-sender (get buyer order)) (get seller order) (get buyer order)),
                reason: reason,
                evidence: evidence,
                filed-at-block: block-height,
                resolved-at-block: none,
                resolution-details: none,
                moderator: none
            }
        )
        (map-set purchase-orders
            { order-id: order-id }
            (merge order { order-status: status-disputed })
        )
        (var-set next-dispute-id (+ dispute-id u1))
        (ok dispute-id)
    )
)

;; Resolves a dispute with moderator decision
(define-public (resolve-dispute 
    (dispute-id uint) 
    (resolution-details (string-ascii 500))
    (refund-buyer bool)
)
    (let (
        (dispute (unwrap! (map-get? dispute-cases { dispute-id: dispute-id }) ERR-RESOURCE-NOT-FOUND))
        (order-id (get order-id dispute))
        (order (unwrap! (map-get? purchase-orders { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
        (escrow (unwrap! (map-get? escrow-balances { order-id: order-id }) ERR-RESOURCE-NOT-FOUND))
    )
        (asserts! (dispute-exists dispute-id) ERR-VALIDATION-FAILED)
        (asserts! (is-valid-string resolution-details) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-none (get resolved-at-block dispute)) ERR-INVALID-RESOLUTION)
        (if refund-buyer
            (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer order))))
            (let (
                (platform-fee (calculate-fee (get amount escrow)))
                (seller-payment (- (get amount escrow) platform-fee))
            )
                (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller order))))
                (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
            )
        )
        (map-delete escrow-balances { order-id: order-id })
        (map-set dispute-cases
            { dispute-id: dispute-id }
            (merge dispute {
                resolved-at-block: (some block-height),
                resolution-details: (some resolution-details),
                moderator: (some tx-sender)
            })
        )
        (map-set purchase-orders
            { order-id: order-id }
            (merge order { order-status: status-completed })
        )
        (ok true)
    )
)

;; Withdraws seller stake
(define-public (withdraw-stake (amount uint))
    (let (
        (current-stake (unwrap! (map-get? seller-stakes { seller: tx-sender }) ERR-RESOURCE-NOT-FOUND))
        (remaining-stake (- (get amount current-stake) amount))
    )
        (asserts! (is-within-range amount u1 u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (>= (get amount current-stake) amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (>= remaining-stake (var-get minimum-seller-stake)) ERR-INVALID-AMOUNT)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-set seller-stakes
            { seller: tx-sender }
            { amount: remaining-stake }
        )
        (let (
            (seller-profile (unwrap! (map-get? seller-profiles { seller: tx-sender }) ERR-RESOURCE-NOT-FOUND))
        )
            (map-set seller-profiles
                { seller: tx-sender }
                (merge seller-profile { staked-collateral: remaining-stake })
            )
        )
        (ok true)
    )
)

;; Updates platform fee percentage
(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-within-range new-fee u0 u1000) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

;; Updates minimum seller stake requirement
(define-public (update-minimum-stake (new-amount uint))
    (begin
        (asserts! (is-within-range new-amount u1 u1000000000000) ERR-VALIDATION-FAILED)
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (var-set minimum-seller-stake new-amount)
        (ok true)
    )
)