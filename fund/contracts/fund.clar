;; MilestoneFund - Milestone-based Crowdfunding Platform
;; A decentralized crowdfunding platform where funds are released based on milestone completion

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-campaign-ended (err u105))
(define-constant err-campaign-active (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-milestone-not-pending (err u108))
(define-constant err-already-voted (err u109))
(define-constant err-milestone-not-approved (err u110))
(define-constant err-invalid-milestone (err u111))

;; Data Variables
(define-data-var campaign-nonce uint u0)
(define-data-var milestone-nonce uint u0)

;; Campaign status: pending, active, successful, failed, cancelled
(define-map campaigns
  { campaign-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    goal-amount: uint,
    raised-amount: uint,
    deadline: uint,
    status: (string-ascii 20),
    total-milestones: uint,
    completed-milestones: uint,
    withdrawn-amount: uint
  }
)

;; Milestone data
(define-map milestones
  { campaign-id: uint, milestone-id: uint }
  {
    description: (string-ascii 300),
    amount: uint,
    status: (string-ascii 20), ;; pending, voting, approved, rejected, paid
    votes-for: uint,
    votes-against: uint,
    deadline: uint
  }
)

;; Contributions tracking
(define-map contributions
  { campaign-id: uint, backer: principal }
  { amount: uint }
)

;; Milestone votes tracking
(define-map milestone-votes
  { campaign-id: uint, milestone-id: uint, voter: principal }
  { vote: bool } ;; true = approve, false = reject
)

;; Read-only functions

(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

(define-read-only (get-milestone (campaign-id uint) (milestone-id uint))
  (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id })
)

(define-read-only (get-contribution (campaign-id uint) (backer principal))
  (map-get? contributions { campaign-id: campaign-id, backer: backer })
)

(define-read-only (get-milestone-vote (campaign-id uint) (milestone-id uint) (voter principal))
  (map-get? milestone-votes { campaign-id: campaign-id, milestone-id: milestone-id, voter: voter })
)

(define-read-only (get-campaign-nonce)
  (ok (var-get campaign-nonce))
)

;; Public functions

;; Create a new campaign
(define-public (create-campaign
    (title (string-ascii 100))
    (description (string-ascii 500))
    (goal-amount uint)
    (duration-blocks uint))
  (let
    (
      (campaign-id (var-get campaign-nonce))
      (deadline (+ block-height duration-blocks))
    )
    (asserts! (> goal-amount u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)

    (map-set campaigns
      { campaign-id: campaign-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        goal-amount: goal-amount,
        raised-amount: u0,
        deadline: deadline,
        status: "active",
        total-milestones: u0,
        completed-milestones: u0,
        withdrawn-amount: u0
      }
    )

    (var-set campaign-nonce (+ campaign-id u1))
    (ok campaign-id)
  )
)

;; Add milestone to a campaign
(define-public (add-milestone
    (campaign-id uint)
    (description (string-ascii 300))
    (amount uint)
    (milestone-duration uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (milestone-id (get total-milestones campaign))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) "active") err-campaign-ended)
    (asserts! (> amount u0) err-invalid-amount)

    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      {
        description: description,
        amount: amount,
        status: "pending",
        votes-for: u0,
        votes-against: u0,
        deadline: (+ block-height milestone-duration)
      }
    )

    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { total-milestones: (+ milestone-id u1) })
    )

    (ok milestone-id)
  )
)

;; Back a campaign
(define-public (back-campaign (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (current-contribution (default-to { amount: u0 }
        (get-contribution campaign-id tx-sender)))
    )
    (asserts! (is-eq (get status campaign) "active") err-campaign-ended)
    (asserts! (< block-height (get deadline campaign)) err-campaign-ended)
    (asserts! (> amount u0) err-invalid-amount)

    ;; Transfer STX from backer to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update contribution
    (map-set contributions
      { campaign-id: campaign-id, backer: tx-sender }
      { amount: (+ (get amount current-contribution) amount) }
    )

    ;; Update campaign raised amount
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        raised-amount: (+ (get raised-amount campaign) amount)
      })
    )

    (ok true)
  )
)

;; Request milestone payout (initiates voting)
(define-public (request-milestone-payout (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (milestone (unwrap! (get-milestone campaign-id milestone-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "pending") err-milestone-not-pending)
    (asserts! (>= (get raised-amount campaign) (get goal-amount campaign)) err-insufficient-funds)

    ;; Start voting period
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone { status: "voting" })
    )

    (ok true)
  )
)

;; Vote on milestone completion
(define-public (vote-on-milestone
    (campaign-id uint)
    (milestone-id uint)
    (approve bool))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (milestone (unwrap! (get-milestone campaign-id milestone-id) err-not-found))
      (contribution (unwrap! (get-contribution campaign-id tx-sender) err-unauthorized))
      (existing-vote (get-milestone-vote campaign-id milestone-id tx-sender))
    )
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (is-eq (get status milestone) "voting") err-milestone-not-pending)
    (asserts! (> (get amount contribution) u0) err-unauthorized)

    ;; Record vote
    (map-set milestone-votes
      { campaign-id: campaign-id, milestone-id: milestone-id, voter: tx-sender }
      { vote: approve }
    )

    ;; Update vote counts (weighted by contribution)
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone {
        votes-for: (if approve
          (+ (get votes-for milestone) (get amount contribution))
          (get votes-for milestone)),
        votes-against: (if (not approve)
          (+ (get votes-against milestone) (get amount contribution))
          (get votes-against milestone))
      })
    )

    (ok true)
  )
)

;; Finalize milestone voting
(define-public (finalize-milestone-vote (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (milestone (unwrap! (get-milestone campaign-id milestone-id) err-not-found))
      (total-votes (+ (get votes-for milestone) (get votes-against milestone)))
    )
    (asserts! (is-eq (get status milestone) "voting") err-milestone-not-pending)
    (asserts! (>= block-height (get deadline milestone)) err-campaign-active)

    ;; Check if majority approved (>50% of votes)
    (if (> (get votes-for milestone) (get votes-against milestone))
      (map-set milestones
        { campaign-id: campaign-id, milestone-id: milestone-id }
        (merge milestone { status: "approved" })
      )
      (map-set milestones
        { campaign-id: campaign-id, milestone-id: milestone-id }
        (merge milestone { status: "rejected" })
      )
    )

    (ok true)
  )
)

;; Withdraw approved milestone funds
(define-public (withdraw-milestone (campaign-id uint) (milestone-id uint))
  (let
    (
      (campaign (unwrap! (get-campaign campaign-id) err-not-found))
      (milestone (unwrap! (get-milestone campaign-id milestone-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "approved") err-milestone-not-approved)

    ;; Transfer funds to creator
    (try! (as-contract (stx-transfer?
      (get amount milestone)
      tx-sender
      (get creator campaign)
    )))

    ;; Update milestone status
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone { status: "paid" })
    )

    ;; Update campaign
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        completed-milestones: (+ (get completed-milestones campaign) u1),
        withdrawn-amount: (+ (get withdrawn-amount campaign) (get amount milestone))
      })
    )

    (ok true)
  )
)