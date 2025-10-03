(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-REPORTED (err u102))
(define-constant ERR-INVALID-TIMESTAMP (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))

(define-constant ACHIEVEMENT-FIRST-PICKUP u1)
(define-constant ACHIEVEMENT-WEEKLY-WARRIOR u2)
(define-constant ACHIEVEMENT-ECO-GUARDIAN u3)
(define-constant ACHIEVEMENT-MILESTONE-10 u4)

(define-constant ERR-ACHIEVEMENT-NOT-FOUND (err u200))
(define-constant ERR-BADGE-NOT-OWNED (err u201))
(define-constant ERR-ACHIEVEMENT-ALREADY-EARNED (err u202))


(define-fungible-token waste-token)

(define-data-var token-name (string-ascii 32) "WastePickupToken")
(define-data-var token-symbol (string-ascii 10) "WPT")
(define-data-var token-decimals uint u6)
(define-data-var total-supply uint u0)
(define-data-var reward-per-pickup uint u100000000)
(define-data-var min-time-between-pickups uint u144)

(define-constant ERR-SEASON-NOT-ENDED (err u107))
(define-constant ERR-MILESTONE-NOT-REACHED (err u108))

(define-data-var current-season uint u1)
(define-data-var season-start-block uint u0)
(define-data-var season-duration uint u1008)
(define-data-var top-leaderboard-size uint u10)

(define-map user-stats principal {
  total-pickups: uint,
  total-rewards: uint,
  last-pickup-block: uint,
  is-active: bool
})

(define-map pickup-reports uint {
  reporter: principal,
  timestamp: uint,
  image-hash: (string-ascii 64),
  location: (string-ascii 100),
  reward-amount: uint,
  verified: bool,
  block-height: uint
})

(define-data-var next-report-id uint u1)

(define-read-only (get-name)
  (ok (var-get token-name))
)

(define-read-only (get-symbol)
  (ok (var-get token-symbol))
)

(define-read-only (get-decimals)
  (ok (var-get token-decimals))
)

(define-read-only (get-balance (user principal))
  (ok (ft-get-balance waste-token user))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (get-token-uri)
  (ok none)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-pickup-report (report-id uint))
  (map-get? pickup-reports report-id)
)

(define-read-only (get-reward-amount)
  (var-get reward-per-pickup)
)

(define-read-only (get-min-time-between-pickups)
  (var-get min-time-between-pickups)
)

(define-public (transfer (amount uint) (from principal) (to principal) (memo (optional (buff 34))))
  (begin
    (asserts! (is-eq from tx-sender) (err u4))
    (ft-transfer? waste-token amount from to)
  )
)

(define-public (register-user)
  (let (
    (existing-user (map-get? user-stats tx-sender))
  )
    (if (is-some existing-user)
      (err u106)
      (ok (map-set user-stats tx-sender {
        total-pickups: u0,
        total-rewards: u0,
        last-pickup-block: u0,
        is-active: true
      }))
    )
  )
)

(define-public (report-pickup (image-hash (string-ascii 64)) (location (string-ascii 100)))
  (let (
    (current-block stacks-block-height)
    (report-id (var-get next-report-id))
    (user-data (unwrap! (map-get? user-stats tx-sender) ERR-NOT-FOUND))
    (last-pickup (get last-pickup-block user-data))
    (min-blocks (var-get min-time-between-pickups))
    (reward-amount (var-get reward-per-pickup))
  )
    (asserts! (> current-block (+ last-pickup min-blocks)) ERR-ALREADY-REPORTED)
    (try! (ft-mint? waste-token reward-amount tx-sender))
    (var-set total-supply (+ (var-get total-supply) reward-amount))
    (map-set pickup-reports report-id {
      reporter: tx-sender,
      timestamp: current-block,
      image-hash: image-hash,
      location: location,
      reward-amount: reward-amount,
      verified: false,
      block-height: current-block
    })
    (map-set user-stats tx-sender {
      total-pickups: (+ (get total-pickups user-data) u1),
      total-rewards: (+ (get total-rewards user-data) reward-amount),
      last-pickup-block: current-block,
      is-active: true
    })
    (var-set next-report-id (+ report-id u1))
    (ok report-id)
  )
)

(define-public (verify-pickup (report-id uint) (verified bool))
  (let (
    (report-data (unwrap! (map-get? pickup-reports report-id) ERR-NOT-FOUND))
    (reporter (get reporter report-data))
    (reward-amount (get reward-amount report-data))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (if (not verified)
      (begin
        (try! (ft-burn? waste-token reward-amount reporter))
        (var-set total-supply (- (var-get total-supply) reward-amount))
        (let (
          (user-data (unwrap! (map-get? user-stats reporter) ERR-NOT-FOUND))
        )
          (map-set user-stats reporter {
            total-pickups: (- (get total-pickups user-data) u1),
            total-rewards: (- (get total-rewards user-data) reward-amount),
            last-pickup-block: (get last-pickup-block user-data),
            is-active: (get is-active user-data)
          })
        )
      )
      true
    )
    (map-set pickup-reports report-id (merge report-data { verified: verified }))
    (ok verified)
  )
)

(define-public (set-reward-amount (new-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> new-amount u0) ERR-INVALID-AMOUNT)
    (var-set reward-per-pickup new-amount)
    (ok true)
  )
)

(define-public (set-min-time-between-pickups (new-blocks uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set min-time-between-pickups new-blocks)
    (ok true)
  )
)

(define-public (deactivate-user (user principal))
  (let (
    (user-data (unwrap! (map-get? user-stats user) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set user-stats user (merge user-data { is-active: false }))
    (ok true)
  )
)

(define-public (mint-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (try! (ft-mint? waste-token amount recipient))
    (var-set total-supply (+ (var-get total-supply) amount))
    (ok true)
  )
)

(define-public (burn-tokens (amount uint))
  (begin
    (try! (ft-burn? waste-token amount tx-sender))
    (var-set total-supply (- (var-get total-supply) amount))
    (ok true)
  )
)


(define-map season-leaderboard { season: uint, rank: uint } { 
  user: principal, 
  score: uint 
})

(define-map user-season-stats { user: principal, season: uint } {
  pickups: uint,
  score: uint,
  rank: uint
})

(define-map milestone-rewards uint uint)

(define-read-only (get-current-season)
  (var-get current-season)
)

(define-read-only (get-season-info)
  (ok {
    current-season: (var-get current-season),
    start-block: (var-get season-start-block),
    duration: (var-get season-duration),
    blocks-remaining: (if (> (+ (var-get season-start-block) (var-get season-duration)) stacks-block-height)
                        (- (+ (var-get season-start-block) (var-get season-duration)) stacks-block-height)
                        u0)
  })
)

(define-read-only (get-user-season-stats-read (user principal) (season uint))
  (map-get? user-season-stats { user: user, season: season })
)

(define-read-only (get-leaderboard-entry (season uint) (rank uint))
  (map-get? season-leaderboard { season: season, rank: rank })
)

(define-read-only (get-milestone-reward (milestone uint))
  (map-get? milestone-rewards milestone)
)

(define-public (update-leaderboard-after-pickup)
  (let (
    (current-season-val (var-get current-season))
    (existing-stats (default-to { pickups: u0, score: u0, rank: u0 } 
                    (map-get? user-season-stats { user: tx-sender, season: current-season-val })))
    (new-pickups (+ (get pickups existing-stats) u1))
    (new-score (+ (get score existing-stats) u100))
  )
    (map-set user-season-stats 
      { user: tx-sender, season: current-season-val }
      { pickups: new-pickups, score: new-score, rank: u0 })
    (simple-leaderboard-insert current-season-val tx-sender new-score)
  )
)

(define-private (simple-leaderboard-insert (season uint) (user principal) (score uint))
  (let (
    (rank-1 (map-get? season-leaderboard { season: season, rank: u1 }))
    (rank-2 (map-get? season-leaderboard { season: season, rank: u2 }))
    (rank-3 (map-get? season-leaderboard { season: season, rank: u3 }))
  )
    (if (is-none rank-1)
      (begin
        (map-set season-leaderboard { season: season, rank: u1 } { user: user, score: score })
        (ok true))
      (if (> score (get score (unwrap-panic rank-1)))
        (begin
          (map-set season-leaderboard { season: season, rank: u3 } (unwrap-panic rank-2))
          (map-set season-leaderboard { season: season, rank: u2 } (unwrap-panic rank-1))
          (map-set season-leaderboard { season: season, rank: u1 } { user: user, score: score })
          (ok true))
        (if (is-none rank-2)
          (begin
            (map-set season-leaderboard { season: season, rank: u2 } { user: user, score: score })
            (ok true))
          (if (> score (get score (unwrap-panic rank-2)))
            (begin
              (map-set season-leaderboard { season: season, rank: u3 } (unwrap-panic rank-2))
              (map-set season-leaderboard { season: season, rank: u2 } { user: user, score: score })
              (ok true))
            (if (is-none rank-3)
              (begin
                (map-set season-leaderboard { season: season, rank: u3 } { user: user, score: score })
                (ok true))
              (if (> score (get score (unwrap-panic rank-3)))
                (begin
                  (map-set season-leaderboard { season: season, rank: u3 } { user: user, score: score })
                  (ok true))
                (ok false)))))))
  )
)

(define-public (start-new-season)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (or (is-eq (var-get season-start-block) u0) 
                  (>= stacks-block-height (+ (var-get season-start-block) (var-get season-duration)))) 
              ERR-SEASON-NOT-ENDED)
    (var-set current-season (+ (var-get current-season) u1))
    (var-set season-start-block stacks-block-height)
    (ok (var-get current-season))
  )
)

(define-public (set-milestone-reward (milestone uint) (reward uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set milestone-rewards milestone reward)
    (ok true)
  )
)

(define-non-fungible-token achievement-badge uint)

(define-data-var next-badge-id uint u1)

(define-map achievement-definitions uint {
  name: (string-ascii 32),
  description: (string-ascii 100),
  criteria-type: (string-ascii 20),
  criteria-value: uint,
  is-active: bool
})

(define-map user-badges principal (list 50 uint))

(define-map badge-owners uint principal)

(define-map user-achievement-progress { user: principal, achievement-id: uint } uint)

(map-set achievement-definitions ACHIEVEMENT-FIRST-PICKUP {
  name: "First Pickup",
  description: "Completed your first waste pickup",
  criteria-type: "pickup-count",
  criteria-value: u1,
  is-active: true
})

(map-set achievement-definitions ACHIEVEMENT-WEEKLY-WARRIOR {
  name: "Weekly Warrior",
  description: "Complete 7 pickups in one week",
  criteria-type: "weekly-pickups",
  criteria-value: u7,
  is-active: true
})

(map-set achievement-definitions ACHIEVEMENT-ECO-GUARDIAN {
  name: "Eco Guardian",
  description: "Reach 50 total pickups",
  criteria-type: "pickup-count",
  criteria-value: u50,
  is-active: true
})

(map-set achievement-definitions ACHIEVEMENT-MILESTONE-10 {
  name: "Milestone 10",
  description: "Complete 10 verified pickups",
  criteria-type: "pickup-count",
  criteria-value: u10,
  is-active: true
})

(define-read-only (get-achievement-definition (achievement-id uint))
  (map-get? achievement-definitions achievement-id)
)

(define-read-only (get-user-badges (user principal))
  (default-to (list) (map-get? user-badges user))
)

(define-read-only (get-badge-owner (badge-id uint))
  (nft-get-owner? achievement-badge badge-id)
)

(define-read-only (check-user-progress (user principal) (achievement-id uint))
  (default-to u0 (map-get? user-achievement-progress { user: user, achievement-id: achievement-id }))
)

(define-public (award-achievement (user principal) (achievement-id uint))
  (let (
    (achievement (unwrap! (map-get? achievement-definitions achievement-id) ERR-ACHIEVEMENT-NOT-FOUND))
    (badge-id (var-get next-badge-id))
    (current-badges (get-user-badges user))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (try! (nft-mint? achievement-badge badge-id user))
    (map-set badge-owners badge-id user)
    (map-set user-badges user (unwrap-panic (as-max-len? (append current-badges badge-id) u50)))
    (var-set next-badge-id (+ badge-id u1))
    (ok badge-id)
  )
)

(define-public (transfer-badge (badge-id uint) (sender principal) (recipient principal))
  (let (
    (current-owner (unwrap! (nft-get-owner? achievement-badge badge-id) ERR-BADGE-NOT-OWNED))
  )
    (asserts! (is-eq tx-sender sender) ERR-OWNER-ONLY)
    (asserts! (is-eq current-owner sender) ERR-BADGE-NOT-OWNED)
    (try! (nft-transfer? achievement-badge badge-id sender recipient))
    (map-set badge-owners badge-id recipient)
    (ok true)
  )
)

(define-constant ERR-REPUTATION-UPDATE-FAILED (err u300))

(define-map user-reputation principal {
  score: uint,
  verification-rate: uint,
  total-verified: uint,
  total-rejected: uint,
  trust-level: uint,
  reward-multiplier: uint
})

(define-read-only (get-user-reputation (user principal))
  (default-to {
    score: u0,
    verification-rate: u100,
    total-verified: u0,
    total-rejected: u0,
    trust-level: u1,
    reward-multiplier: u100
  } (map-get? user-reputation user))
)

(define-read-only (calculate-trust-level (verification-rate uint) (total-verified uint))
  (if (and (>= verification-rate u95) (>= total-verified u50))
    u5
    (if (and (>= verification-rate u90) (>= total-verified u30))
      u4
      (if (and (>= verification-rate u85) (>= total-verified u15))
        u3
        (if (and (>= verification-rate u75) (>= total-verified u5))
          u2
          u1))))
)

(define-read-only (get-multiplier-for-trust-level (trust-level uint))
  (if (is-eq trust-level u5) u300
    (if (is-eq trust-level u4) u250
      (if (is-eq trust-level u3) u200
        (if (is-eq trust-level u2) u150
          u100))))
)

(define-public (update-reputation-on-verification (user principal) (verified bool))
  (let (
    (current-rep (get-user-reputation user))
    (current-verified (get total-verified current-rep))
    (current-rejected (get total-rejected current-rep))
    (new-verified (if verified (+ current-verified u1) current-verified))
    (new-rejected (if verified current-rejected (+ current-rejected u1)))
    (total-reports (+ new-verified new-rejected))
    (new-rate (if (> total-reports u0) (/ (* new-verified u100) total-reports) u100))
    (new-trust (calculate-trust-level new-rate new-verified))
    (new-multiplier (get-multiplier-for-trust-level new-trust))
    (base-score (get score current-rep))
    (score-change (if verified u10 u0))
    (penalty (if verified u0 u25))
    (new-score (if (> base-score penalty) (+ (- base-score penalty) score-change) score-change))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set user-reputation user {
      score: new-score,
      verification-rate: new-rate,
      total-verified: new-verified,
      total-rejected: new-rejected,
      trust-level: new-trust,
      reward-multiplier: new-multiplier
    })
    (ok new-trust)
  )
)