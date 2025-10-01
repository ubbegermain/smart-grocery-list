;; title: inventory-tracker
;; version: 1.0.0
;; summary: Smart contract for tracking pantry inventory and expiration dates
;; description: Manages pantry items, quantities, expiration tracking, consumption patterns, and stock alerts for smart grocery management

;; constants
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-invalid-quantity (err u203))
(define-constant err-expired-item (err u204))
(define-constant err-insufficient-stock (err u205))
(define-constant err-already-exists (err u206))
(define-constant err-unauthorized (err u207))
(define-constant err-invalid-date (err u208))

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var item-id-nonce uint u0)
(define-data-var transaction-id-nonce uint u0)
(define-data-var alert-id-nonce uint u0)

;; data maps
(define-map inventory-items
  { item-id: uint }
  {
    name: (string-ascii 100),
    category: (string-ascii 50),
    brand: (string-ascii 50),
    current-quantity: uint,
    unit: (string-ascii 20),
    purchase-date: uint,
    expiration-date: uint,
    cost-per-unit: uint,
    storage-location: (string-ascii 50),
    barcode: (string-ascii 50),
    owner: principal,
    is-perishable: bool,
    alert-threshold: uint
  }
)

(define-map item-transactions
  { transaction-id: uint }
  {
    item-id: uint,
    transaction-type: (string-ascii 20), ;; "add", "consume", "expire", "waste"
    quantity: uint,
    date: uint,
    reason: (string-ascii 100),
    user: principal
  }
)

(define-map category-totals
  { owner: principal, category: (string-ascii 50) }
  {
    total-items: uint,
    total-value: uint,
    expiring-soon: uint,
    expired-count: uint
  }
)

(define-map consumption-patterns
  { owner: principal, item-name: (string-ascii 100) }
  {
    total-consumed: uint,
    average-weekly-usage: uint,
    last-purchase-date: uint,
    predicted-next-purchase: uint,
    consumption-trend: (string-ascii 20) ;; "increasing", "stable", "decreasing"
  }
)

(define-map stock-alerts
  { alert-id: uint }
  {
    item-id: uint,
    alert-type: (string-ascii 30), ;; "low_stock", "expired", "expiring_soon"
    message: (string-ascii 200),
    created-date: uint,
    is-acknowledged: bool,
    owner: principal
  }
)

(define-map shopping-suggestions
  { owner: principal, item-name: (string-ascii 100) }
  {
    suggested-quantity: uint,
    suggested-unit: (string-ascii 20),
    priority: uint, ;; 1-5 scale
    estimated-cost: uint,
    reason: (string-ascii 100),
    generated-date: uint
  }
)

(define-map user-settings
  { user: principal }
  {
    default-alert-days: uint, ;; Days before expiration to alert
    auto-suggestions: bool,
    preferred-brands: (list 10 (string-ascii 50)),
    budget-limit: uint,
    waste-tracking: bool
  }
)

;; public functions
(define-public (add-inventory-item 
    (name (string-ascii 100))
    (category (string-ascii 50))
    (brand (string-ascii 50))
    (quantity uint)
    (unit (string-ascii 20))
    (expiration-date uint)
    (cost-per-unit uint)
    (storage-location (string-ascii 50))
    (barcode (string-ascii 50))
    (is-perishable bool)
    (alert-threshold uint)
  )
  (let
    (
      (item-id (+ (var-get item-id-nonce) u1))
      (current-date stacks-block-height)
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (> (len unit) u0) err-invalid-input)
    (asserts! (>= expiration-date current-date) err-invalid-date)
    
    (map-set inventory-items
      { item-id: item-id }
      {
        name: name,
        category: category,
        brand: brand,
        current-quantity: quantity,
        unit: unit,
        purchase-date: current-date,
        expiration-date: expiration-date,
        cost-per-unit: cost-per-unit,
        storage-location: storage-location,
        barcode: barcode,
        owner: tx-sender,
        is-perishable: is-perishable,
        alert-threshold: alert-threshold
      }
    )
    
    ;; Create transaction record
    (unwrap-panic (record-transaction item-id "add" quantity "Initial stock" tx-sender))
    
    ;; Update category totals
    (unwrap-panic (update-category-totals category quantity cost-per-unit))
    
    (var-set item-id-nonce item-id)
    (ok item-id)
  )
)

(define-public (consume-item (item-id uint) (quantity uint) (reason (string-ascii 100)))
  (let
    (
      (item-data (unwrap! (map-get? inventory-items { item-id: item-id }) err-not-found))
    )
    (asserts! (is-eq (get owner item-data) tx-sender) err-unauthorized)
    (asserts! (>= (get current-quantity item-data) quantity) err-insufficient-stock)
    (asserts! (> quantity u0) err-invalid-quantity)
    
    (let
      (
        (new-quantity (- (get current-quantity item-data) quantity))
      )
      (map-set inventory-items
        { item-id: item-id }
        (merge item-data { current-quantity: new-quantity })
      )
      
      ;; Record transaction
      (unwrap-panic (record-transaction item-id "consume" quantity reason tx-sender))
      
      ;; Update consumption patterns
      (unwrap-panic (update-consumption-pattern (get name item-data) quantity))
      
      ;; Check if stock is low and create alert
      (if (<= new-quantity (get alert-threshold item-data))
          (unwrap-panic (create-stock-alert item-id "low_stock" "Item running low in stock"))
          u0
      )
      
      (ok new-quantity)
    )
  )
)

(define-public (update-item-quantity (item-id uint) (new-quantity uint) (reason (string-ascii 100)))
  (let
    (
      (item-data (unwrap! (map-get? inventory-items { item-id: item-id }) err-not-found))
    )
    (asserts! (is-eq (get owner item-data) tx-sender) err-unauthorized)
    (asserts! (>= new-quantity u0) err-invalid-quantity)
    
    (let
      (
        (quantity-diff (if (> new-quantity (get current-quantity item-data))
                          (- new-quantity (get current-quantity item-data))
                          (- (get current-quantity item-data) new-quantity)))
        (transaction-type (if (> new-quantity (get current-quantity item-data)) "add" "consume"))
      )
      (map-set inventory-items
        { item-id: item-id }
        (merge item-data { current-quantity: new-quantity })
      )
      
      ;; Record transaction
      (unwrap-panic (record-transaction item-id transaction-type quantity-diff reason tx-sender))
      
      (ok new-quantity)
    )
  )
)

(define-public (mark-item-expired (item-id uint))
  (let
    (
      (item-data (unwrap! (map-get? inventory-items { item-id: item-id }) err-not-found))
    )
    (asserts! (is-eq (get owner item-data) tx-sender) err-unauthorized)
    (asserts! (<= (get expiration-date item-data) stacks-block-height) err-invalid-date)
    
    ;; Record expiration transaction
    (unwrap-panic (record-transaction item-id "expire" (get current-quantity item-data) "Item expired" tx-sender))
    
    ;; Set quantity to 0
    (map-set inventory-items
      { item-id: item-id }
      (merge item-data { current-quantity: u0 })
    )
    
    ;; Create expiration alert
    (unwrap-panic (create-stock-alert item-id "expired" "Item has expired and was removed from inventory"))
    
    (ok true)
  )
)

(define-public (extend-expiration-date (item-id uint) (new-expiration-date uint))
  (let
    (
      (item-data (unwrap! (map-get? inventory-items { item-id: item-id }) err-not-found))
    )
    (asserts! (is-eq (get owner item-data) tx-sender) err-unauthorized)
    (asserts! (> new-expiration-date (get expiration-date item-data)) err-invalid-date)
    
    (map-set inventory-items
      { item-id: item-id }
      (merge item-data { expiration-date: new-expiration-date })
    )
    (ok true)
  )
)

(define-public (acknowledge-alert (alert-id uint))
  (let
    (
      (alert-data (unwrap! (map-get? stock-alerts { alert-id: alert-id }) err-not-found))
    )
    (asserts! (is-eq (get owner alert-data) tx-sender) err-unauthorized)
    
    (map-set stock-alerts
      { alert-id: alert-id }
      (merge alert-data { is-acknowledged: true })
    )
    (ok true)
  )
)

(define-public (generate-shopping-suggestion (item-name (string-ascii 100)) (quantity uint) (priority uint) (reason (string-ascii 100)))
  (begin
    (asserts! (> (len item-name) u0) err-invalid-input)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (and (>= priority u1) (<= priority u5)) err-invalid-input)
    
    (map-set shopping-suggestions
      { owner: tx-sender, item-name: item-name }
      {
        suggested-quantity: quantity,
        suggested-unit: "pieces",
        priority: priority,
        estimated-cost: u0,
        reason: reason,
        generated-date: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (update-user-settings 
    (default-alert-days uint)
    (auto-suggestions bool)
    (budget-limit uint)
    (waste-tracking bool)
  )
  (begin
    (map-set user-settings
      { user: tx-sender }
      {
        default-alert-days: default-alert-days,
        auto-suggestions: auto-suggestions,
        preferred-brands: (list),
        budget-limit: budget-limit,
        waste-tracking: waste-tracking
      }
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-inventory-item (item-id uint))
  (map-get? inventory-items { item-id: item-id })
)

(define-read-only (get-item-transaction (transaction-id uint))
  (map-get? item-transactions { transaction-id: transaction-id })
)

(define-read-only (get-category-totals (owner principal) (category (string-ascii 50)))
  (default-to { total-items: u0, total-value: u0, expiring-soon: u0, expired-count: u0 }
             (map-get? category-totals { owner: owner, category: category }))
)

(define-read-only (get-consumption-pattern (owner principal) (item-name (string-ascii 100)))
  (default-to { total-consumed: u0, average-weekly-usage: u0, last-purchase-date: u0, predicted-next-purchase: u0, consumption-trend: "stable" }
             (map-get? consumption-patterns { owner: owner, item-name: item-name }))
)

(define-read-only (get-stock-alert (alert-id uint))
  (map-get? stock-alerts { alert-id: alert-id })
)

(define-read-only (get-shopping-suggestion (owner principal) (item-name (string-ascii 100)))
  (map-get? shopping-suggestions { owner: owner, item-name: item-name })
)

(define-read-only (get-user-settings (user principal))
  (default-to { default-alert-days: u3, auto-suggestions: true, preferred-brands: (list), budget-limit: u10000, waste-tracking: true }
             (map-get? user-settings { user: user }))
)

(define-read-only (get-current-item-id)
  (var-get item-id-nonce)
)

(define-read-only (get-current-transaction-id)
  (var-get transaction-id-nonce)
)

(define-read-only (get-current-alert-id)
  (var-get alert-id-nonce)
)

(define-read-only (check-item-expiration (item-id uint))
  (let
    (
      (item-data (unwrap! (map-get? inventory-items { item-id: item-id }) (err u0)))
      (current-date stacks-block-height)
    )
    (ok {
      is-expired: (<= (get expiration-date item-data) current-date),
      days-until-expiration: (if (> (get expiration-date item-data) current-date)
                               (- (get expiration-date item-data) current-date)
                               u0),
      should-alert: (and (get is-perishable item-data) 
                        (<= (- (get expiration-date item-data) current-date) u3))
    })
  )
)

(define-read-only (calculate-inventory-value (owner principal))
  (ok u0) ;; Simplified - would require iteration in real implementation
)

;; private functions
(define-private (record-transaction (item-id uint) (transaction-type (string-ascii 20)) (quantity uint) (reason (string-ascii 100)) (user principal))
  (let
    (
      (transaction-id (+ (var-get transaction-id-nonce) u1))
    )
    (map-set item-transactions
      { transaction-id: transaction-id }
      {
        item-id: item-id,
        transaction-type: transaction-type,
        quantity: quantity,
        date: stacks-block-height,
        reason: reason,
        user: user
      }
    )
    (var-set transaction-id-nonce transaction-id)
    (ok transaction-id)
  )
)

(define-private (update-category-totals (category (string-ascii 50)) (quantity uint) (cost uint))
  (let
    (
      (current-totals (default-to { total-items: u0, total-value: u0, expiring-soon: u0, expired-count: u0 }
                                 (map-get? category-totals { owner: tx-sender, category: category })))
    )
    (map-set category-totals
      { owner: tx-sender, category: category }
      {
        total-items: (+ (get total-items current-totals) u1),
        total-value: (+ (get total-value current-totals) (* quantity cost)),
        expiring-soon: (get expiring-soon current-totals),
        expired-count: (get expired-count current-totals)
      }
    )
    (ok true)
  )
)

(define-private (update-consumption-pattern (item-name (string-ascii 100)) (consumed-quantity uint))
  (let
    (
      (current-pattern (default-to { total-consumed: u0, average-weekly-usage: u0, last-purchase-date: u0, predicted-next-purchase: u0, consumption-trend: "stable" }
                                  (map-get? consumption-patterns { owner: tx-sender, item-name: item-name })))
    )
    (map-set consumption-patterns
      { owner: tx-sender, item-name: item-name }
      {
        total-consumed: (+ (get total-consumed current-pattern) consumed-quantity),
        average-weekly-usage: consumed-quantity, ;; Simplified calculation
        last-purchase-date: (get last-purchase-date current-pattern),
        predicted-next-purchase: (+ stacks-block-height u7), ;; Predict next week
        consumption-trend: "stable"
      }
    )
    (ok true)
  )
)

(define-private (create-stock-alert (item-id uint) (alert-type (string-ascii 30)) (message (string-ascii 200)))
  (let
    (
      (alert-id (+ (var-get alert-id-nonce) u1))
      (item-data (unwrap-panic (map-get? inventory-items { item-id: item-id })))
    )
    (map-set stock-alerts
      { alert-id: alert-id }
      {
        item-id: item-id,
        alert-type: alert-type,
        message: message,
        created-date: stacks-block-height,
        is-acknowledged: false,
        owner: (get owner item-data)
      }
    )
    (var-set alert-id-nonce alert-id)
    (ok alert-id)
  )
)

