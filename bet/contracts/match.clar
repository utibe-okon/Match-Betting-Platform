;; Match Betting Platform
;; Allows users to bet on match outcomes with automated settlement

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-betting-closed (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-outcome (err u105))
(define-constant err-already-settled (err u106))
(define-constant err-not-settled (err u107))

;; Data structures
(define-map matches
    { match-id: uint }
    {
        team-a: (string-ascii 50),
        team-b: (string-ascii 50),
        start-time: uint,
        betting-deadline: uint,
        total-pool: uint,
        team-a-pool: uint,
        team-b-pool: uint,
        draw-pool: uint,
        settled: bool,
        winner: (optional uint),
        oracle: principal
    }
)

(define-map user-bets
    { match-id: uint, bettor: principal }
    {
        outcome: uint,
        amount: uint,
        claimed: bool
    }
)

(define-data-var match-nonce uint u0)

;; Public functions
(define-public (create-match (team-a (string-ascii 50)) (team-b (string-ascii 50)) 
                             (start-time uint) (betting-deadline uint) (oracle principal))
    (let ((match-id (+ (var-get match-nonce) u1)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> betting-deadline block-height) err-betting-closed)
        (asserts! (> start-time betting-deadline) err-betting-closed)
        (map-set matches { match-id: match-id }
            {
                team-a: team-a,
                team-b: team-b,
                start-time: start-time,
                betting-deadline: betting-deadline,
                total-pool: u0,
                team-a-pool: u0,
                team-b-pool: u0,
                draw-pool: u0,
                settled: false,
                winner: none,
                oracle: oracle
            }
        )
        (var-set match-nonce match-id)
        (ok match-id)
    )
)

(define-public (place-bet (match-id uint) (outcome uint) (amount uint))
    (let (
        (match-data (unwrap! (map-get? matches { match-id: match-id }) err-not-found))
        (existing-bet (map-get? user-bets { match-id: match-id, bettor: tx-sender }))
    )
        (asserts! (is-none existing-bet) err-already-exists)
        (asserts! (<= block-height (get betting-deadline match-data)) err-betting-closed)
        (asserts! (or (is-eq outcome u1) (or (is-eq outcome u2) (is-eq outcome u3))) err-invalid-outcome)
        (asserts! (> amount u0) err-insufficient-funds)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (map-set user-bets { match-id: match-id, bettor: tx-sender }
            { outcome: outcome, amount: amount, claimed: false }
        )
        
        (map-set matches { match-id: match-id }
            (merge match-data {
                total-pool: (+ (get total-pool match-data) amount),
                team-a-pool: (if (is-eq outcome u1) (+ (get team-a-pool match-data) amount) (get team-a-pool match-data)),
                team-b-pool: (if (is-eq outcome u2) (+ (get team-b-pool match-data) amount) (get team-b-pool match-data)),
                draw-pool: (if (is-eq outcome u3) (+ (get draw-pool match-data) amount) (get draw-pool match-data))
            })
        )
        (ok true)
    )
)

(define-public (settle-match (match-id uint) (winner uint))
    (let (
        (match-data (unwrap! (map-get? matches { match-id: match-id }) err-not-found))
    )
        (asserts! (is-eq tx-sender (get oracle match-data)) err-owner-only)
        (asserts! (not (get settled match-data)) err-already-settled)
        (asserts! (>= block-height (get start-time match-data)) err-betting-closed)
        (asserts! (or (is-eq winner u1) (or (is-eq winner u2) (is-eq winner u3))) err-invalid-outcome)
        
        (map-set matches { match-id: match-id }
            (merge match-data { settled: true, winner: (some winner) })
        )
        (ok true)
    )
)

(define-public (claim-winnings (match-id uint))
    (let (
        (match-data (unwrap! (map-get? matches { match-id: match-id }) err-not-found))
        (bet-data (unwrap! (map-get? user-bets { match-id: match-id, bettor: tx-sender }) err-not-found))
        (winner (unwrap! (get winner match-data) err-not-settled))
        (winning-pool (if (is-eq winner u1) (get team-a-pool match-data)
                         (if (is-eq winner u2) (get team-b-pool match-data) (get draw-pool match-data))))
    )
        (asserts! (get settled match-data) err-not-settled)
        (asserts! (not (get claimed bet-data)) err-already-exists)
        (asserts! (is-eq (get outcome bet-data) winner) err-invalid-outcome)
        
        (let ((payout (if (> winning-pool u0)
                         (/ (* (get amount bet-data) (get total-pool match-data)) winning-pool)
                         u0)))
            (map-set user-bets { match-id: match-id, bettor: tx-sender }
                (merge bet-data { claimed: true })
            )
            (if (> payout u0)
                (as-contract (stx-transfer? payout tx-sender tx-sender))
                (ok true)
            )
        )
    )
)

;; Read-only functions
(define-read-only (get-match (match-id uint))
    (map-get? matches { match-id: match-id })
)

(define-read-only (get-bet (match-id uint) (bettor principal))
    (map-get? user-bets { match-id: match-id, bettor: bettor })
)

(define-read-only (calculate-potential-winnings (match-id uint) (bettor principal))
    (let (
        (match-data (unwrap! (map-get? matches { match-id: match-id }) err-not-found))
        (bet-data (unwrap! (map-get? user-bets { match-id: match-id, bettor: bettor }) err-not-found))
        (outcome (get outcome bet-data))
        (winning-pool (if (is-eq outcome u1) (get team-a-pool match-data)
                         (if (is-eq outcome u2) (get team-b-pool match-data) (get draw-pool match-data))))
    )
        (if (> winning-pool u0)
            (ok (/ (* (get amount bet-data) (get total-pool match-data)) winning-pool))
            (ok u0)
        )
    )
)

(define-read-only (get-match-count)
    (ok (var-get match-nonce))
)