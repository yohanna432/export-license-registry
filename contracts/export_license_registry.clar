;; title: export_license_registry
;; version: 1.0.0
;; summary: Smart contract for Export License Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-INVALID-STATUS u400)
(define-constant ERR-EXPIRED u410)
(define-constant CONTRACT-OWNER tx-sender)

(define-data-var license-counter uint u0)

(define-map licenses
  { license-id: uint }
  {
    exporter: principal,
    product-code: (string-ascii 20),
    destination-country: (string-ascii 50),
    quantity: uint,
    status: (string-ascii 15),
    issued-at: uint,
    expires-at: uint,
    approved-by: principal
  }
)

(define-map license-history
  { license-id: uint, block-height: uint }
  { action: (string-ascii 30), performer: principal }
)

(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

(define-read-only (is-license-valid (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data (< burn-block-height (get expires-at license-data))
    false
  )
)

(define-read-only (get-license-status (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data (ok (get status license-data))
    (err ERR-NOT-FOUND)
  )
)

(define-public (request-export-license
  (product-code (string-ascii 20))
  (destination-country (string-ascii 50))
  (quantity uint)
  (validity-days uint)
)
  (let
    (
      (new-license-id (+ (var-get license-counter) u1))
      (expires-at (+ burn-block-height (* validity-days u144)))
    )
    (var-set license-counter new-license-id)
    (map-set licenses
      { license-id: new-license-id }
      {
        exporter: tx-sender,
        product-code: product-code,
        destination-country: destination-country,
        quantity: quantity,
        status: "pending",
        issued-at: burn-block-height,
        expires-at: expires-at,
        approved-by: (as-contract tx-sender)
      }
    )
    (ok new-license-id)
  )
)

(define-public (approve-license (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data
    (begin
      (map-set licenses
        { license-id: license-id }
        (merge license-data { status: "approved", approved-by: tx-sender })
      )
      (map-set license-history
        { license-id: license-id, block-height: burn-block-height }
        { action: "approved", performer: tx-sender }
      )
      (ok true)
    )
    (err ERR-NOT-FOUND)
  )
)

(define-public (revoke-license (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data
    (begin
      (map-set licenses
        { license-id: license-id }
        (merge license-data { status: "revoked" })
      )
      (map-set license-history
        { license-id: license-id, block-height: burn-block-height }
        { action: "revoked", performer: tx-sender }
      )
      (ok true)
    )
    (err ERR-NOT-FOUND)
  )
)

(define-public (renew-license (license-id uint) (additional-days uint))
  (match (map-get? licenses { license-id: license-id })
    license-data
    (if (is-eq (get exporter license-data) tx-sender)
      (let
        (
          (new-expiry (+ (get expires-at license-data) (* additional-days u144)))
        )
        (map-set licenses
          { license-id: license-id }
          (merge license-data { expires-at: new-expiry })
        )
        (ok true)
      )
      (err ERR-UNAUTHORIZED)
    )
    (err ERR-NOT-FOUND)
  )
)
