;; Open Source Bounty Platform
;; A decentralized platform for rewarding developers with tokens for verified open source contributions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-BOUNTY (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-BOUNTY-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-CLAIMED (err u104))
(define-constant ERR-NOT-CLAIMED (err u105))
(define-constant ERR-ALREADY-COMPLETED (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-CONTRIBUTION-NOT-FOUND (err u108))
(define-constant ERR-INVALID-STATUS (err u109))
(define-constant ERR-CANNOT-CANCEL (err u110))
(define-constant ERR-TRANSFER-FAILED (err u111))
(define-constant ERR-INVALID-DIFFICULTY (err u112))
(define-constant ERR-ALREADY-VERIFIED (err u113))
(define-constant ERR-NO-CONTRIBUTION (err u114))

(define-constant MINIMUM-BOUNTY-AMOUNT u100000000) ;; 100 STX in microSTX
(define-constant DEFAULT-PLATFORM-FEE u250) ;; 2.5% (basis points)
(define-constant BASIS-POINTS u10000)

;; Bounty status constants
(define-constant STATUS-OPEN u1)
(define-constant STATUS-CLAIMED u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)

;; Difficulty levels
(define-constant DIFFICULTY-EASY u1)
(define-constant DIFFICULTY-MEDIUM u2)
(define-constant DIFFICULTY-HARD u3)
(define-constant DIFFICULTY-EXPERT u4)

;; Data Variables
(define-data-var bounty-nonce uint u0)
(define-data-var contribution-nonce uint u0)
(define-data-var platform-fee uint DEFAULT-PLATFORM-FEE)
(define-data-var total-platform-fees uint u0)
(define-data-var total-bounties-created uint u0)
(define-data-var total-bounties-completed uint u0)
(define-data-var contract-initialized bool false)

;; Data Maps

;; Bounty information
(define-map bounties
  { bounty-id: uint }
  {
    creator: principal,
    reward-amount: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    difficulty: uint,
    status: uint,
    created-at: uint,
    claimed-by: (optional principal),
    completed-at: (optional uint),
    contribution-id: (optional uint)
  }
)

;; Contribution submissions
(define-map contributions
  { contribution-id: uint }
  {
    bounty-id: uint,
    contributor: principal,
    proof-url: (string-ascii 256),
    submitted-at: uint,
    verified: bool,
    verified-at: (optional uint),
    verifier-notes: (optional (string-ascii 256))
  }
)

;; Contributor profiles and stats
(define-map contributor-stats
  { contributor: principal }
  {
    total-bounties-completed: uint,
    total-rewards-earned: uint,
    reputation-score: uint,
    last-activity: uint
  }
)

;; Maintainer profiles and stats
(define-map maintainer-stats
  { maintainer: principal }
  {
    total-bounties-created: uint,
    total-bounties-completed: uint,
    total-rewards-distributed: uint,
    reputation-score: uint,
    last-activity: uint
  }
)

;; Pending withdrawals for contributors
(define-map pending-rewards
  { contributor: principal }
  { amount: uint }
)

;; Bounty index by creator
(define-map creator-bounty-index
  { creator: principal, index: uint }
  { bounty-id: uint }
)

(define-map creator-bounty-count
  { creator: principal }
  { count: uint }
)

;; Private Functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee)) BASIS-POINTS)
)

(define-private (calculate-net-reward (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (update-contributor-stats (contributor principal) (reward uint) (current-height uint))
  (let
    (
      (current-stats (default-to
        { total-bounties-completed: u0, total-rewards-earned: u0, reputation-score: u0, last-activity: u0 }
        (map-get? contributor-stats { contributor: contributor })
      ))
    )
    (map-set contributor-stats
      { contributor: contributor }
      {
        total-bounties-completed: (+ (get total-bounties-completed current-stats) u1),
        total-rewards-earned: (+ (get total-rewards-earned current-stats) reward),
        reputation-score: (+ (get reputation-score current-stats) u10),
        last-activity: current-height
      }
    )
  )
)

(define-private (update-maintainer-stats (maintainer principal) (reward uint) (current-height uint))
  (let
    (
      (current-stats (default-to
        { total-bounties-created: u0, total-bounties-completed: u0, total-rewards-distributed: u0, reputation-score: u0, last-activity: u0 }
        (map-get? maintainer-stats { maintainer: maintainer })
      ))
    )
    (map-set maintainer-stats
      { maintainer: maintainer }
      {
        total-bounties-created: (get total-bounties-created current-stats),
        total-bounties-completed: (+ (get total-bounties-completed current-stats) u1),
        total-rewards-distributed: (+ (get total-rewards-distributed current-stats) reward),
        reputation-score: (+ (get reputation-score current-stats) u5),
        last-activity: current-height
      }
    )
  )
)

(define-private (increment-maintainer-bounty-count (maintainer principal) (current-height uint))
  (let
    (
      (current-stats (default-to
        { total-bounties-created: u0, total-bounties-completed: u0, total-rewards-distributed: u0, reputation-score: u0, last-activity: u0 }
        (map-get? maintainer-stats { maintainer: maintainer })
      ))
    )
    (map-set maintainer-stats
      { maintainer: maintainer }
      {
        total-bounties-created: (+ (get total-bounties-created current-stats) u1),
        total-bounties-completed: (get total-bounties-completed current-stats),
        total-rewards-distributed: (get total-rewards-distributed current-stats),
        reputation-score: (get reputation-score current-stats),
        last-activity: current-height
      }
    )
  )
)

(define-private (add-to-creator-index (creator principal) (bounty-id uint))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? creator-bounty-count { creator: creator })))
      (new-count (+ (get count current-count) u1))
    )
    (map-set creator-bounty-index
      { creator: creator, index: new-count }
      { bounty-id: bounty-id }
    )
    (map-set creator-bounty-count
      { creator: creator }
      { count: new-count }
    )
  )
)

;; Public Functions

;; Initialize contract (can only be called once)
(define-public (initialize-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (var-get contract-initialized)) ERR-INVALID-STATUS)
    (var-set contract-initialized true)
    (ok true)
  )
)

;; Create a new bounty
(define-public (create-bounty (reward-amount uint) (title (string-ascii 100)) (description (string-ascii 500)) (difficulty uint))
  (let
    (
      (bounty-id (+ (var-get bounty-nonce) u1))
      (fee (calculate-platform-fee reward-amount))
      (total-required (+ reward-amount fee))
    )
    (asserts! (>= reward-amount MINIMUM-BOUNTY-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (and (>= difficulty DIFFICULTY-EASY) (<= difficulty DIFFICULTY-EXPERT)) ERR-INVALID-DIFFICULTY)
    
    ;; Transfer funds to contract (reward + platform fee)
    (try! (stx-transfer? total-required tx-sender (as-contract tx-sender)))
    
    ;; Create bounty record
    (map-set bounties
      { bounty-id: bounty-id }
      {
        creator: tx-sender,
        reward-amount: reward-amount,
        title: title,
        description: description,
        difficulty: difficulty,
        status: STATUS-OPEN,
        created-at: stacks-block-height,
        claimed-by: none,
        completed-at: none,
        contribution-id: none
      }
    )
    
    ;; Update counters and stats
    (var-set bounty-nonce bounty-id)
    (var-set total-bounties-created (+ (var-get total-bounties-created) u1))
    (var-set total-platform-fees (+ (var-get total-platform-fees) fee))
    (increment-maintainer-bounty-count tx-sender stacks-block-height)
    (add-to-creator-index tx-sender bounty-id)
    
    (ok bounty-id)
  )
)

;; Claim a bounty to work on it
(define-public (claim-bounty (bounty-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
    )
    (asserts! (is-eq (get status bounty) STATUS-OPEN) ERR-INVALID-STATUS)
    (asserts! (is-none (get claimed-by bounty)) ERR-ALREADY-CLAIMED)
    
    ;; Update bounty status
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty {
        status: STATUS-CLAIMED,
        claimed-by: (some tx-sender)
      })
    )
    
    (ok true)
  )
)

;; Submit a contribution for a bounty
(define-public (submit-contribution (bounty-id uint) (proof-url (string-ascii 256)))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (contribution-id (+ (var-get contribution-nonce) u1))
    )
    (asserts! (is-eq (get status bounty) STATUS-CLAIMED) ERR-NOT-CLAIMED)
    (asserts! (is-eq (some tx-sender) (get claimed-by bounty)) ERR-NOT-AUTHORIZED)
    
    ;; Create contribution record
    (map-set contributions
      { contribution-id: contribution-id }
      {
        bounty-id: bounty-id,
        contributor: tx-sender,
        proof-url: proof-url,
        submitted-at: stacks-block-height,
        verified: false,
        verified-at: none,
        verifier-notes: none
      }
    )
    
    ;; Update bounty with contribution reference
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty { contribution-id: (some contribution-id) })
    )
    
    (var-set contribution-nonce contribution-id)
    (ok contribution-id)
  )
)

;; Verify and approve a contribution
(define-public (verify-contribution (bounty-id uint) (approved bool) (notes (string-ascii 256)))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (contribution-id (unwrap! (get contribution-id bounty) ERR-NO-CONTRIBUTION))
      (contribution (unwrap! (map-get? contributions { contribution-id: contribution-id }) ERR-CONTRIBUTION-NOT-FOUND))
      (contributor (get contributor contribution))
      (reward-amount (get reward-amount bounty))
      (net-reward (calculate-net-reward reward-amount))
    )
    (asserts! (is-eq tx-sender (get creator bounty)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status bounty) STATUS-CLAIMED) ERR-INVALID-STATUS)
    (asserts! (not (get verified contribution)) ERR-ALREADY-VERIFIED)
    
    (if approved
      (begin
        ;; Update contribution as verified
        (map-set contributions
          { contribution-id: contribution-id }
          (merge contribution {
            verified: true,
            verified-at: (some stacks-block-height),
            verifier-notes: (some notes)
          })
        )
        
        ;; Update bounty as completed
        (map-set bounties
          { bounty-id: bounty-id }
          (merge bounty {
            status: STATUS-COMPLETED,
            completed-at: (some stacks-block-height)
          })
        )
        
        ;; Transfer reward to contributor
        (try! (as-contract (stx-transfer? net-reward tx-sender contributor)))
        
        ;; Update statistics
        (update-contributor-stats contributor net-reward stacks-block-height)
        (update-maintainer-stats (get creator bounty) reward-amount stacks-block-height)
        (var-set total-bounties-completed (+ (var-get total-bounties-completed) u1))
        
        (ok true)
      )
      (begin
        ;; Mark as rejected
        (map-set contributions
          { contribution-id: contribution-id }
          (merge contribution {
            verifier-notes: (some notes)
          })
        )
        (ok false)
      )
    )
  )
)

;; Cancel a bounty and refund the creator
(define-public (cancel-bounty (bounty-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (reward-amount (get reward-amount bounty))
      (fee (calculate-platform-fee reward-amount))
      (refund-amount (+ reward-amount fee))
    )
    (asserts! (is-eq tx-sender (get creator bounty)) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq (get status bounty) STATUS-OPEN) (is-eq (get status bounty) STATUS-CLAIMED)) ERR-CANNOT-CANCEL)
    
    ;; Update bounty status
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty { status: STATUS-CANCELLED })
    )
    
    ;; Refund creator
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get creator bounty))))
    
    ;; Adjust platform fees
    (var-set total-platform-fees (- (var-get total-platform-fees) fee))
    
    (ok true)
  )
)

;; Update platform fee (admin only)
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee u1000) ERR-INVALID-AMOUNT) ;; Max 10%
    (var-set platform-fee new-fee)
    (ok true)
  )
)

;; Withdraw accumulated platform fees (admin only)
(define-public (withdraw-platform-fees)
  (let
    (
      (fees (var-get total-platform-fees))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> fees u0) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? fees tx-sender CONTRACT-OWNER)))
    (var-set total-platform-fees u0)
    
    (ok fees)
  )
)

;; Read-Only Functions

(define-read-only (get-bounty-details (bounty-id uint))
  (ok (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
)

(define-read-only (get-contribution-details (contribution-id uint))
  (ok (unwrap! (map-get? contributions { contribution-id: contribution-id }) ERR-CONTRIBUTION-NOT-FOUND))
)

(define-read-only (get-contributor-stats (contributor principal))
  (ok (default-to
    { total-bounties-completed: u0, total-rewards-earned: u0, reputation-score: u0, last-activity: u0 }
    (map-get? contributor-stats { contributor: contributor })
  ))
)

(define-read-only (get-maintainer-stats (maintainer principal))
  (ok (default-to
    { total-bounties-created: u0, total-bounties-completed: u0, total-rewards-distributed: u0, reputation-score: u0, last-activity: u0 }
    (map-get? maintainer-stats { maintainer: maintainer })
  ))
)

(define-read-only (get-platform-stats)
  (ok {
    total-bounties-created: (var-get total-bounties-created),
    total-bounties-completed: (var-get total-bounties-completed),
    total-platform-fees: (var-get total-platform-fees),
    current-platform-fee: (var-get platform-fee),
    bounty-nonce: (var-get bounty-nonce),
    contribution-nonce: (var-get contribution-nonce)
  })
)

(define-read-only (get-bounty-by-creator (creator principal) (index uint))
  (ok (map-get? creator-bounty-index { creator: creator, index: index }))
)

(define-read-only (get-creator-bounty-count (creator principal))
  (ok (default-to { count: u0 } (map-get? creator-bounty-count { creator: creator })))
)

(define-read-only (get-current-bounty-nonce)
  (ok (var-get bounty-nonce))
)

(define-read-only (get-current-contribution-nonce)
  (ok (var-get contribution-nonce))
)

(define-read-only (is-bounty-open (bounty-id uint))
  (match (map-get? bounties { bounty-id: bounty-id })
    bounty (ok (is-eq (get status bounty) STATUS-OPEN))
    ERR-BOUNTY-NOT-FOUND
  )
)

(define-read-only (is-bounty-completed (bounty-id uint))
  (match (map-get? bounties { bounty-id: bounty-id })
    bounty (ok (is-eq (get status bounty) STATUS-COMPLETED))
    ERR-BOUNTY-NOT-FOUND
  )
)

(define-read-only (get-bounty-status (bounty-id uint))
  (match (map-get? bounties { bounty-id: bounty-id })
    bounty (ok (get status bounty))
    ERR-BOUNTY-NOT-FOUND
  )
)

(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

(define-read-only (is-contract-initialized)
  (ok (var-get contract-initialized))
)

;; title: bounty-platform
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

