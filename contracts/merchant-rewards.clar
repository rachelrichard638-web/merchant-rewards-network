;; Tokenized Local Merchant Reward Network
;; A decentralized loyalty system for local businesses

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_MERCHANT_NOT_FOUND (err u101))
(define-constant ERR_MERCHANT_ALREADY_EXISTS (err u102))
(define-constant ERR_MERCHANT_INACTIVE (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_INVALID_REDEMPTION_RATE (err u106))
(define-constant ERR_TOKEN_CAP_EXCEEDED (err u107))
(define-constant ERR_CUSTOMER_NOT_FOUND (err u108))
(define-constant ERR_SELF_REDEMPTION_NOT_ALLOWED (err u109))
(define-constant ERR_BELOW_MINIMUM_REDEMPTION (err u110))
(define-constant ERR_MERCHANT_SUSPENDED (err u111))
(define-constant ERR_INVALID_MULTIPLIER (err u112))
(define-constant ERR_NETWORK_PAUSED (err u113))

;; Token and Network Parameters
(define-constant MINIMUM_REDEMPTION_AMOUNT u100)
(define-constant MAXIMUM_TOKEN_CAP u1000000000)
(define-constant BASE_REDEMPTION_RATE u100)
(define-constant MAXIMUM_MULTIPLIER u500)

;; Data Variables
(define-data-var network-administrator principal CONTRACT_OWNER)
(define-data-var total-merchants uint u0)
(define-data-var total-customers uint u0)
(define-data-var network-token-circulation uint u0)
(define-data-var network-paused bool false)
(define-data-var merchant-registration-fee uint u1000)

;; Merchant Status Enum
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_INACTIVE u2)
(define-constant STATUS_SUSPENDED u3)

;; Data Maps

;; Merchant profile storage
(define-map merchants
  principal
  {
    business-name: (string-ascii 50),
    redemption-rate: uint,
    reward-multiplier: uint,
    status: uint,
    total-issued: uint,
    total-redeemed: uint,
    reputation-score: uint
  }
)

;; Customer token balances per merchant
(define-map customer-balances
  { customer: principal, merchant: principal }
  { balance: uint }
)

;; Customer profile and total holdings
(define-map customer-profiles
  principal
  {
    total-balance: uint,
    total-earned: uint,
    total-redeemed: uint,
    merchant-count: uint
  }
)

;; Transaction counters for tracking
(define-data-var total-issuances uint u0)
(define-data-var total-redemptions uint u0)
(define-data-var total-transfers uint u0)

;; Network statistics per merchant
(define-map merchant-network-stats
  principal
  {
    total-customers-served: uint,
    average-issuance: uint,
    redemption-ratio: uint,
    active-customer-count: uint
  }
)

;; Merchant approval votes (for governance)
(define-map merchant-votes
  { voter: principal, merchant: principal }
  { vote: bool }
)

;; Read-Only Functions

(define-read-only (get-merchant-info (merchant principal))
  (ok (map-get? merchants merchant))
)

(define-read-only (get-customer-balance (customer principal) (merchant principal))
  (ok (map-get? customer-balances { customer: customer, merchant: merchant }))
)

(define-read-only (get-customer-profile (customer principal))
  (ok (map-get? customer-profiles customer))
)

(define-read-only (get-network-stats)
  (ok {
    total-merchants: (var-get total-merchants),
    total-customers: (var-get total-customers),
    total-circulation: (var-get network-token-circulation),
    network-paused: (var-get network-paused),
    registration-fee: (var-get merchant-registration-fee)
  })
)

(define-read-only (get-merchant-network-stats (merchant principal))
  (ok (map-get? merchant-network-stats merchant))
)

(define-read-only (is-merchant-active (merchant principal))
  (match (map-get? merchants merchant)
    merchant-data (ok (is-eq (get status merchant-data) STATUS_ACTIVE))
    (ok false)
  )
)

(define-read-only (calculate-redeemable-value (customer principal) (merchant principal) (token-amount uint))
  (let
    (
      (balance-info (unwrap! (map-get? customer-balances { customer: customer, merchant: merchant }) ERR_CUSTOMER_NOT_FOUND))
      (merchant-info (unwrap! (map-get? merchants merchant) ERR_MERCHANT_NOT_FOUND))
      (redemption-rate (get redemption-rate merchant-info))
    )
    (ok (/ (* token-amount redemption-rate) BASE_REDEMPTION_RATE))
  )
)

(define-read-only (get-transaction-counts)
  (ok {
    total-issuances: (var-get total-issuances),
    total-redemptions: (var-get total-redemptions),
    total-transfers: (var-get total-transfers)
  })
)

;; Private Functions

(define-private (increment-transaction-counter (tx-type (string-ascii 20)))
  (begin
    (if (is-eq tx-type "ISSUANCE")
      (var-set total-issuances (+ (var-get total-issuances) u1))
      (if (is-eq tx-type "REDEMPTION")
        (var-set total-redemptions (+ (var-get total-redemptions) u1))
        (if (is-eq tx-type "TRANSFER")
          (var-set total-transfers (+ (var-get total-transfers) u1))
          false
        )
      )
    )
    (ok true)
  )
)

(define-private (update-merchant-stats (merchant principal) (issued uint) (redeemed uint))
  (let
    (
      (current-stats (default-to 
        { total-customers-served: u0, average-issuance: u0, redemption-ratio: u0, active-customer-count: u0 }
        (map-get? merchant-network-stats merchant)
      ))
    )
    (map-set merchant-network-stats merchant {
      total-customers-served: (get total-customers-served current-stats),
      average-issuance: (get average-issuance current-stats),
      redemption-ratio: (if (> issued u0) (/ (* redeemed u100) issued) u0),
      active-customer-count: (get active-customer-count current-stats)
    })
    (ok true)
  )
)

;; Public Functions

;; Register a new merchant in the network
(define-public (register-merchant (redemption-rate uint) (business-name (string-ascii 50)))
  (let
    (
      (caller tx-sender)
      (registration-fee (var-get merchant-registration-fee))
    )
    (asserts! (not (var-get network-paused)) ERR_NETWORK_PAUSED)
    (asserts! (is-none (map-get? merchants caller)) ERR_MERCHANT_ALREADY_EXISTS)
    (asserts! (and (>= redemption-rate u50) (<= redemption-rate u200)) ERR_INVALID_REDEMPTION_RATE)
    
    (map-set merchants caller {
      business-name: business-name,
      redemption-rate: redemption-rate,
      reward-multiplier: u100,
      status: STATUS_ACTIVE,
      total-issued: u0,
      total-redeemed: u0,
      reputation-score: u100
    })
    
    (map-set merchant-network-stats caller {
      total-customers-served: u0,
      average-issuance: u0,
      redemption-ratio: u0,
      active-customer-count: u0
    })
    
    (var-set total-merchants (+ (var-get total-merchants) u1))
    (ok true)
  )
)

;; Issue reward tokens to a customer
(define-public (issue-tokens (customer principal) (amount uint))
  (let
    (
      (merchant tx-sender)
      (merchant-info (unwrap! (map-get? merchants merchant) ERR_MERCHANT_NOT_FOUND))
      (multiplier (get reward-multiplier merchant-info))
      (adjusted-amount (/ (* amount multiplier) u100))
      (current-balance (default-to { balance: u0 } 
        (map-get? customer-balances { customer: customer, merchant: merchant })))
      (customer-profile (default-to 
        { total-balance: u0, total-earned: u0, total-redeemed: u0, merchant-count: u0 }
        (map-get? customer-profiles customer)))
    )
    (asserts! (not (var-get network-paused)) ERR_NETWORK_PAUSED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-eq (get status merchant-info) STATUS_ACTIVE) ERR_MERCHANT_INACTIVE)
    (asserts! (<= (+ (var-get network-token-circulation) adjusted-amount) MAXIMUM_TOKEN_CAP) ERR_TOKEN_CAP_EXCEEDED)
    
    ;; Update customer balance for this merchant
    (map-set customer-balances 
      { customer: customer, merchant: merchant }
      { 
        balance: (+ (get balance current-balance) adjusted-amount)
      }
    )
    
    ;; Update customer profile
    (if (is-eq (get total-balance customer-profile) u0)
      (var-set total-customers (+ (var-get total-customers) u1))
      true
    )
    
    (map-set customer-profiles customer {
      total-balance: (+ (get total-balance customer-profile) adjusted-amount),
      total-earned: (+ (get total-earned customer-profile) adjusted-amount),
      total-redeemed: (get total-redeemed customer-profile),
      merchant-count: (get merchant-count customer-profile)
    })
    
    ;; Update merchant totals
    (map-set merchants merchant (merge merchant-info {
      total-issued: (+ (get total-issued merchant-info) adjusted-amount)
    }))
    
    ;; Update network circulation
    (var-set network-token-circulation (+ (var-get network-token-circulation) adjusted-amount))
    
    ;; Record transaction
    (begin
      (unwrap-panic (increment-transaction-counter "ISSUANCE"))
      (unwrap-panic (update-merchant-stats merchant adjusted-amount u0))
      (ok adjusted-amount)
    )
  )
)

;; Redeem tokens at any merchant in the network
(define-public (redeem-tokens (merchant principal) (amount uint))
  (let
    (
      (customer tx-sender)
      (merchant-info (unwrap! (map-get? merchants merchant) ERR_MERCHANT_NOT_FOUND))
      (original-merchant tx-sender)
    )
    (asserts! (not (var-get network-paused)) ERR_NETWORK_PAUSED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= amount MINIMUM_REDEMPTION_AMOUNT) ERR_BELOW_MINIMUM_REDEMPTION)
    (asserts! (is-eq (get status merchant-info) STATUS_ACTIVE) ERR_MERCHANT_INACTIVE)
    
    ;; Find and deduct from customer's total balance across all merchants
    (let
      (
        (customer-profile (unwrap! (map-get? customer-profiles customer) ERR_CUSTOMER_NOT_FOUND))
      )
      (asserts! (>= (get total-balance customer-profile) amount) ERR_INSUFFICIENT_BALANCE)
      
      ;; Update customer profile
      (map-set customer-profiles customer {
        total-balance: (- (get total-balance customer-profile) amount),
        total-earned: (get total-earned customer-profile),
        total-redeemed: (+ (get total-redeemed customer-profile) amount),
        merchant-count: (get merchant-count customer-profile)
      })
      
      ;; Update merchant redemption totals
      (map-set merchants merchant (merge merchant-info {
        total-redeemed: (+ (get total-redeemed merchant-info) amount)
      }))
      
      ;; Update network circulation
      (var-set network-token-circulation (- (var-get network-token-circulation) amount))
      
      ;; Record transaction
      (begin
        (unwrap-panic (increment-transaction-counter "REDEMPTION"))
        (unwrap-panic (update-merchant-stats merchant u0 amount))
        (ok amount)
      )
    )
  )
)

;; Transfer tokens between customers
(define-public (transfer-tokens (recipient principal) (amount uint) (merchant principal))
  (let
    (
      (sender tx-sender)
      (sender-balance (unwrap! (map-get? customer-balances { customer: sender, merchant: merchant }) ERR_CUSTOMER_NOT_FOUND))
      (recipient-balance (default-to { balance: u0 }
        (map-get? customer-balances { customer: recipient, merchant: merchant })))
      (sender-profile (unwrap! (map-get? customer-profiles sender) ERR_CUSTOMER_NOT_FOUND))
      (recipient-profile (default-to 
        { total-balance: u0, total-earned: u0, total-redeemed: u0, merchant-count: u0 }
        (map-get? customer-profiles recipient)))
    )
    (asserts! (not (var-get network-paused)) ERR_NETWORK_PAUSED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get balance sender-balance) amount) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update sender balance
    (map-set customer-balances
      { customer: sender, merchant: merchant }
      {
        balance: (- (get balance sender-balance) amount)
      }
    )
    
    ;; Update recipient balance
    (map-set customer-balances
      { customer: recipient, merchant: merchant }
      {
        balance: (+ (get balance recipient-balance) amount)
      }
    )
    
    ;; Update sender profile
    (map-set customer-profiles sender (merge sender-profile {
      total-balance: (- (get total-balance sender-profile) amount)
    }))
    
    ;; Update recipient profile
    (map-set customer-profiles recipient (merge recipient-profile {
      total-balance: (+ (get total-balance recipient-profile) amount)
    }))
    
    ;; Record transaction
    (begin
      (unwrap-panic (increment-transaction-counter "TRANSFER"))
      (ok amount)
    )
  )
)

;; Update merchant redemption rate
(define-public (update-redemption-rate (new-rate uint))
  (let
    (
      (merchant tx-sender)
      (merchant-info (unwrap! (map-get? merchants merchant) ERR_MERCHANT_NOT_FOUND))
    )
    (asserts! (and (>= new-rate u50) (<= new-rate u200)) ERR_INVALID_REDEMPTION_RATE)
    
    (map-set merchants merchant (merge merchant-info {
      redemption-rate: new-rate
    }))
    
    (ok true)
  )
)

;; Update merchant reward multiplier for promotions
(define-public (update-reward-multiplier (new-multiplier uint))
  (let
    (
      (merchant tx-sender)
      (merchant-info (unwrap! (map-get? merchants merchant) ERR_MERCHANT_NOT_FOUND))
    )
    (asserts! (and (>= new-multiplier u50) (<= new-multiplier MAXIMUM_MULTIPLIER)) ERR_INVALID_MULTIPLIER)
    
    (map-set merchants merchant (merge merchant-info {
      reward-multiplier: new-multiplier
    }))
    
    (ok true)
  )
)

;; Update merchant status
(define-public (update-merchant-status (merchant principal) (new-status uint))
  (let
    (
      (merchant-info (unwrap! (map-get? merchants merchant) ERR_MERCHANT_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (var-get network-administrator)) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq new-status STATUS_ACTIVE) 
                  (or (is-eq new-status STATUS_INACTIVE) 
                      (is-eq new-status STATUS_SUSPENDED))) ERR_INVALID_AMOUNT)
    
    (map-set merchants merchant (merge merchant-info {
      status: new-status
    }))
    
    (ok true)
  )
)

;; Burn tokens for special promotions
(define-public (burn-tokens (amount uint) (merchant principal))
  (let
    (
      (customer tx-sender)
      (customer-balance (unwrap! (map-get? customer-balances { customer: customer, merchant: merchant }) ERR_CUSTOMER_NOT_FOUND))
      (customer-profile (unwrap! (map-get? customer-profiles customer) ERR_CUSTOMER_NOT_FOUND))
    )
    (asserts! (not (var-get network-paused)) ERR_NETWORK_PAUSED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get balance customer-balance) amount) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update customer balance
    (map-set customer-balances
      { customer: customer, merchant: merchant }
      {
        balance: (- (get balance customer-balance) amount)
      }
    )
    
    ;; Update customer profile
    (map-set customer-profiles customer (merge customer-profile {
      total-balance: (- (get total-balance customer-profile) amount)
    }))
    
    ;; Update network circulation
    (var-set network-token-circulation (- (var-get network-token-circulation) amount))
    
    ;; Record transaction
    (var-set network-token-circulation (var-get network-token-circulation))
    
    (ok amount)
  )
)

;; Network Administrator Functions

(define-public (set-network-pause (paused bool))
  (begin
    (asserts! (is-eq tx-sender (var-get network-administrator)) ERR_UNAUTHORIZED)
    (var-set network-paused paused)
    (ok true)
  )
)

(define-public (update-registration-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender (var-get network-administrator)) ERR_UNAUTHORIZED)
    (var-set merchant-registration-fee new-fee)
    (ok true)
  )
)

(define-public (transfer-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get network-administrator)) ERR_UNAUTHORIZED)
    (var-set network-administrator new-admin)
    (ok true)
  )
)

