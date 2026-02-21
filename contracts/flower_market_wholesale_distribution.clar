;; title: flower_market_wholesale_distribution
;; version: 1.0.0
;; summary: Smart contract for Flower Market Wholesale Distribution

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INSUFFICIENT-STOCK u402)
(define-constant ERR-INVALID-QUANTITY u403)

(define-constant CONTRACT-OWNER tx-sender)
(define-data-var next-order-id uint u0)

(define-map suppliers
  { supplier-id: principal }
  { name: (string-ascii 50), location: (string-ascii 100), active: bool, join-height: uint }
)

(define-map flower-inventory
  { flower-type: (string-ascii 30), supplier-id: principal }
  { quantity: uint, price-per-unit: uint, last-updated: uint }
)

(define-map wholesale-orders
  { order-id: uint }
  { buyer: principal, supplier-id: principal, flower-type: (string-ascii 30), quantity: uint, total-price: uint, status: (string-ascii 20), created-at: uint }
)

(define-map buyer-history
  { buyer: principal }
  { total-orders: uint, total-spent: uint }
)

(define-public (register-supplier (name (string-ascii 50)) (location (string-ascii 100)))
  (let ((supplier tx-sender))
    (map-set suppliers { supplier-id: supplier } { name: name, location: location, active: true, join-height: burn-block-height })
    (ok true)
  )
)

(define-public (add-inventory (flower-type (string-ascii 30)) (quantity uint) (price-per-unit uint))
  (let ((supplier tx-sender))
    (if (is-some (map-get? suppliers { supplier-id: supplier }))
      (begin
        (map-set flower-inventory { flower-type: flower-type, supplier-id: supplier } { quantity: quantity, price-per-unit: price-per-unit, last-updated: burn-block-height })
        (ok true)
      )
      (err ERR-UNAUTHORIZED)
    )
  )
)

(define-public (place-order (supplier-id principal) (flower-type (string-ascii 30)) (quantity uint))
  (let ((inventory (map-get? flower-inventory { flower-type: flower-type, supplier-id: supplier-id }))
        (order-id (var-get next-order-id)))
    (let ((current-quantity (if (is-some inventory) (get quantity (unwrap! inventory (err ERR-NOT-FOUND))) u0))
          (price (if (is-some inventory) (get price-per-unit (unwrap! inventory (err ERR-NOT-FOUND))) u0))
          (total-price (* quantity price)))
      (if (>= current-quantity quantity)
        (begin
          (map-set wholesale-orders { order-id: order-id } { buyer: tx-sender, supplier-id: supplier-id, flower-type: flower-type, quantity: quantity, total-price: total-price, status: "pending", created-at: burn-block-height })
          (map-set flower-inventory { flower-type: flower-type, supplier-id: supplier-id } { quantity: (- current-quantity quantity), price-per-unit: price, last-updated: burn-block-height })
          (var-set next-order-id (+ order-id u1))
          (ok order-id)
        )
        (err ERR-INSUFFICIENT-STOCK)
      )
    )
  )
)

(define-public (confirm-order (order-id uint))
  (let ((order (map-get? wholesale-orders { order-id: order-id })))
    (if (is-some order)
      (let ((current-order (unwrap! order (err ERR-NOT-FOUND))))
        (if (is-eq (get supplier-id current-order) tx-sender)
          (begin
            (map-set wholesale-orders { order-id: order-id } { buyer: (get buyer current-order), supplier-id: (get supplier-id current-order), flower-type: (get flower-type current-order), quantity: (get quantity current-order), total-price: (get total-price current-order), status: "confirmed", created-at: (get created-at current-order) })
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-supplier-info (supplier-id principal))
  (map-get? suppliers { supplier-id: supplier-id })
)

(define-read-only (check-inventory (flower-type (string-ascii 30)) (supplier-id principal))
  (map-get? flower-inventory { flower-type: flower-type, supplier-id: supplier-id })
)

(define-read-only (get-order-details (order-id uint))
  (map-get? wholesale-orders { order-id: order-id })
)
