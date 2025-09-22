
;; title: BTCOraclePool
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool with Bitcoin price oracle integration
;; description: A decentralized AMM that provides liquidity for BTC/STX trading with real-time BTC price feeds

;; traits
;;

;; token definitions
(define-fungible-token lp-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-liquidity (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-slippage-exceeded (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-oracle-not-authorized (err u105))
(define-constant err-price-too-stale (err u106))

;; Pool constants
(define-constant min-liquidity u1000)
(define-constant fee-rate u30) ;; 0.3% fee (30/10000)
(define-constant max-price-age u144) ;; 144 blocks (~24 hours)

;; data vars
(define-data-var pool-stx-reserve uint u0)
(define-data-var pool-btc-reserve uint u0)
(define-data-var total-lp-supply uint u0)
(define-data-var btc-price uint u0)
(define-data-var last-price-update uint u0)
(define-data-var oracle-authorized principal contract-owner)

;; data maps
(define-map user-lp-balances principal uint)
(define-map authorized-oracles principal bool)

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (initial-stx uint) (initial-btc uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (> initial-stx u0) (> initial-btc u0)) err-invalid-amount)
    (asserts! (is-eq (var-get total-lp-supply) u0) (err u107)) ;; Pool already initialized

    ;; Calculate initial LP tokens (geometric mean)
    (let ((initial-liquidity (sqrt-approx (* initial-stx initial-btc))))
      (var-set pool-stx-reserve initial-stx)
      (var-set pool-btc-reserve initial-btc)
      (var-set total-lp-supply initial-liquidity)
      (map-set user-lp-balances tx-sender initial-liquidity)
      (try! (ft-mint? lp-token initial-liquidity tx-sender))
      (ok initial-liquidity)
    )
  )
)

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint) (btc-amount uint) (min-lp-tokens uint))
  (let (
    (stx-reserve (var-get pool-stx-reserve))
    (btc-reserve (var-get pool-btc-reserve))
    (total-supply (var-get total-lp-supply))
  )
    (asserts! (and (> stx-amount u0) (> btc-amount u0)) err-invalid-amount)
    (asserts! (> total-supply u0) (err u108)) ;; Pool not initialized

    ;; Calculate optimal amounts based on current ratio
    (let (
      (stx-needed (/ (* btc-amount stx-reserve) btc-reserve))
      (btc-needed (/ (* stx-amount btc-reserve) stx-reserve))
      (actual-stx (if (<= stx-needed stx-amount) stx-needed stx-amount))
      (actual-btc (if (<= btc-needed btc-amount) btc-needed btc-amount))
      (lp-tokens (min-uint
        (/ (* actual-stx total-supply) stx-reserve)
        (/ (* actual-btc total-supply) btc-reserve)
      ))
    )
      (asserts! (>= lp-tokens min-lp-tokens) err-slippage-exceeded)

      ;; Update reserves
      (var-set pool-stx-reserve (+ stx-reserve actual-stx))
      (var-set pool-btc-reserve (+ btc-reserve actual-btc))
      (var-set total-lp-supply (+ total-supply lp-tokens))

      ;; Update user balance
      (let ((current-balance (default-to u0 (map-get? user-lp-balances tx-sender))))
        (map-set user-lp-balances tx-sender (+ current-balance lp-tokens))
      )

      ;; Mint LP tokens
      (try! (ft-mint? lp-token lp-tokens tx-sender))
      (ok {lp-tokens: lp-tokens, stx-used: actual-stx, btc-used: actual-btc})
    )
  )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-tokens uint) (min-stx uint) (min-btc uint))
  (let (
    (stx-reserve (var-get pool-stx-reserve))
    (btc-reserve (var-get pool-btc-reserve))
    (total-supply (var-get total-lp-supply))
    (user-balance (default-to u0 (map-get? user-lp-balances tx-sender)))
  )
    (asserts! (> lp-tokens u0) err-invalid-amount)
    (asserts! (>= user-balance lp-tokens) err-insufficient-balance)

    ;; Calculate amounts to return
    (let (
      (stx-amount (/ (* lp-tokens stx-reserve) total-supply))
      (btc-amount (/ (* lp-tokens btc-reserve) total-supply))
    )
      (asserts! (and (>= stx-amount min-stx) (>= btc-amount min-btc)) err-slippage-exceeded)

      ;; Update reserves
      (var-set pool-stx-reserve (- stx-reserve stx-amount))
      (var-set pool-btc-reserve (- btc-reserve btc-amount))
      (var-set total-lp-supply (- total-supply lp-tokens))

      ;; Update user balance
      (map-set user-lp-balances tx-sender (- user-balance lp-tokens))

      ;; Burn LP tokens
      (try! (ft-burn? lp-token lp-tokens tx-sender))
      (ok {stx-returned: stx-amount, btc-returned: btc-amount})
    )
  )
)

;; Swap STX for BTC
(define-public (swap-stx-for-btc (stx-in uint) (min-btc-out uint))
  (let (
    (stx-reserve (var-get pool-stx-reserve))
    (btc-reserve (var-get pool-btc-reserve))
  )
    (asserts! (> stx-in u0) err-invalid-amount)
    (asserts! (< stx-in stx-reserve) err-insufficient-liquidity)

    ;; Calculate output amount with fee
    (let (
      (stx-in-with-fee (- stx-in (/ (* stx-in fee-rate) u10000)))
      (btc-out (/ (* stx-in-with-fee btc-reserve) (+ stx-reserve stx-in-with-fee)))
    )
      (asserts! (>= btc-out min-btc-out) err-slippage-exceeded)
      (asserts! (< btc-out btc-reserve) err-insufficient-liquidity)

      ;; Update reserves
      (var-set pool-stx-reserve (+ stx-reserve stx-in))
      (var-set pool-btc-reserve (- btc-reserve btc-out))

      (ok {btc-out: btc-out, fee: (/ (* stx-in fee-rate) u10000)})
    )
  )
)

;; Swap BTC for STX
(define-public (swap-btc-for-stx (btc-in uint) (min-stx-out uint))
  (let (
    (stx-reserve (var-get pool-stx-reserve))
    (btc-reserve (var-get pool-btc-reserve))
  )
    (asserts! (> btc-in u0) err-invalid-amount)
    (asserts! (< btc-in btc-reserve) err-insufficient-liquidity)

    ;; Calculate output amount with fee
    (let (
      (btc-in-with-fee (- btc-in (/ (* btc-in fee-rate) u10000)))
      (stx-out (/ (* btc-in-with-fee stx-reserve) (+ btc-reserve btc-in-with-fee)))
    )
      (asserts! (>= stx-out min-stx-out) err-slippage-exceeded)
      (asserts! (< stx-out stx-reserve) err-insufficient-liquidity)

      ;; Update reserves
      (var-set pool-btc-reserve (+ btc-reserve btc-in))
      (var-set pool-stx-reserve (- stx-reserve stx-out))

      (ok {stx-out: stx-out, fee: (/ (* btc-in fee-rate) u10000)})
    )
  )
)

;; Oracle function to update BTC price
(define-public (update-btc-price (new-price uint))
  (begin
    (asserts! (default-to false (map-get? authorized-oracles tx-sender)) err-oracle-not-authorized)
    (asserts! (> new-price u0) err-invalid-amount)

    (var-set btc-price new-price)
    (var-set last-price-update block-height)
    (ok new-price)
  )
)

;; Authorize oracle
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-oracles oracle true)
    (ok true)
  )
)

;; Revoke oracle authorization
(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-oracles oracle)
    (ok true)
  )
)

;; read only functions

;; Get pool reserves
(define-read-only (get-pool-reserves)
  {
    stx-reserve: (var-get pool-stx-reserve),
    btc-reserve: (var-get pool-btc-reserve),
    total-lp-supply: (var-get total-lp-supply)
  }
)

;; Get user LP balance
(define-read-only (get-user-lp-balance (user principal))
  (default-to u0 (map-get? user-lp-balances user))
)

;; Get BTC price and last update
(define-read-only (get-btc-price)
  {
    price: (var-get btc-price),
    last-update: (var-get last-price-update),
    is-stale: (> (- block-height (var-get last-price-update)) max-price-age)
  }
)

;; Calculate swap output (STX to BTC)
(define-read-only (get-stx-to-btc-output (stx-in uint))
  (let (
    (stx-reserve (var-get pool-stx-reserve))
    (btc-reserve (var-get pool-btc-reserve))
    (stx-in-with-fee (- stx-in (/ (* stx-in fee-rate) u10000)))
  )
    (if (> stx-in-with-fee u0)
      (/ (* stx-in-with-fee btc-reserve) (+ stx-reserve stx-in-with-fee))
      u0
    )
  )
)

;; Calculate swap output (BTC to STX)
(define-read-only (get-btc-to-stx-output (btc-in uint))
  (let (
    (stx-reserve (var-get pool-stx-reserve))
    (btc-reserve (var-get pool-btc-reserve))
    (btc-in-with-fee (- btc-in (/ (* btc-in fee-rate) u10000)))
  )
    (if (> btc-in-with-fee u0)
      (/ (* btc-in-with-fee stx-reserve) (+ btc-reserve btc-in-with-fee))
      u0
    )
  )
)

;; Check if oracle is authorized
(define-read-only (is-oracle-authorized (oracle principal))
  (default-to false (map-get? authorized-oracles oracle))
)

;; private functions

;; Helper function to get minimum of two values
(define-private (min-uint (a uint) (b uint))
  (if (<= a b) a b)
)

;; Calculate square root (simplified approximation to avoid circular dependencies)
(define-private (sqrt-approx (n uint))
  (if (<= n u1)
    n
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      ;; For larger numbers, use approximation
                      (/ (+ (/ n u10) u10) u2)
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)
