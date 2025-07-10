(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-REPORTED (err u102))
(define-constant ERR-INVALID-TIMESTAMP (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))

(define-fungible-token waste-token)

(define-data-var token-name (string-ascii 32) "WastePickupToken")
(define-data-var token-symbol (string-ascii 10) "WPT")
(define-data-var token-decimals uint u6)
(define-data-var total-supply uint u0)
(define-data-var reward-per-pickup uint u100000000)
(define-data-var min-time-between-pickups uint u144)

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
