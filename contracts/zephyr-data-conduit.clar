;; zephyr-data-conduit
;; Advanced cryptographic vault system for secure data management
;; Built on distributed ledger technology for maximum transparency

(define-data-var total-vault-entries uint u0)

(define-constant vault-overseer tx-sender)

;; Error constants for operational status reporting
(define-constant ERR_PAYLOAD_EXCESSIVE (err u304))
(define-constant ERR_AUTH_TOKEN_CORRUPTED (err u305))
(define-constant ERR_SUPERUSER_ONLY (err u300))
(define-constant ERR_ENTRY_NONEXISTENT (err u301))
(define-constant ERR_ENTRY_COLLISION (err u302))
(define-constant ERR_CURATOR_UNKNOWN (err u306))
(define-constant ERR_KEY_PATTERN_BROKEN (err u303))
(define-constant ERR_TAG_SEQUENCE_INVALID (err u307))
(define-constant ERR_PERMISSION_BREACH (err u308))

;; Core vault entries mapping structure
(define-map vault-entries
  { entry-key: uint }
  {
    entity-code: (string-ascii 64),
    curator-principal: principal,
    payload-size: uint,
    creation-block: uint,
    metadata-digest: (string-ascii 128),
    tag-array: (list 10 (string-ascii 32))
  }
)

;; Access control permissions mapping
(define-map entry-permissions
  { entry-key: uint, accessor-principal: principal }
  { granted: bool }
)

(define-private (check-tag-validity (single-tag (string-ascii 32)))
  (and 
    (> (len single-tag) u0)
    (< (len single-tag) u33)
  )
)

(define-private (verify-tag-array-integrity (tag-sequence (list 10 (string-ascii 32))))
  (and
    (> (len tag-sequence) u0)
    (<= (len tag-sequence) u10)
    (is-eq (len (filter check-tag-validity tag-sequence)) (len tag-sequence))
  )
)

(define-private (entry-exists-check (entry-key uint))
  (is-some (map-get? vault-entries { entry-key: entry-key }))
)

(define-private (validate-curator-ownership (entry-key uint) (curator-principal principal))
  (match (map-get? vault-entries { entry-key: entry-key })
    entry-data (is-eq (get curator-principal entry-data) curator-principal)
    false
  )
)

(define-private (fetch-payload-size (entry-key uint))
  (default-to u0
    (get payload-size
      (map-get? vault-entries { entry-key: entry-key })
    )
  )
)

;; Primary function to establish new vault entry with comprehensive metadata
(define-public (establish-vault-entry 
  (entity-code (string-ascii 64))
  (payload-size uint)
  (metadata-digest (string-ascii 128))
  (tag-array (list 10 (string-ascii 32)))
)
  (let
    (
      (entry-key (+ (var-get total-vault-entries) u1))
    )
    (asserts! (> (len entity-code) u0) ERR_KEY_PATTERN_BROKEN)
    (asserts! (< (len entity-code) u65) ERR_KEY_PATTERN_BROKEN)
    (asserts! (> payload-size u0) ERR_PAYLOAD_EXCESSIVE)
    (asserts! (< payload-size u1000000000) ERR_PAYLOAD_EXCESSIVE)
    (asserts! (> (len metadata-digest) u0) ERR_KEY_PATTERN_BROKEN)
    (asserts! (< (len metadata-digest) u129) ERR_KEY_PATTERN_BROKEN)
    (asserts! (verify-tag-array-integrity tag-array) ERR_TAG_SEQUENCE_INVALID)

    (map-insert vault-entries
      { entry-key: entry-key }
      {
        entity-code: entity-code,
        curator-principal: tx-sender,
        payload-size: payload-size,
        creation-block: block-height,
        metadata-digest: metadata-digest,
        tag-array: tag-array
      }
    )

    (map-insert entry-permissions
      { entry-key: entry-key, accessor-principal: tx-sender }
      { granted: true }
    )

    (var-set total-vault-entries entry-key)
    (ok entry-key)
  )
)

;; Function to transfer curator responsibilities to different principal
(define-public (transfer-curator-role (entry-key uint) (target-curator principal))
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (asserts! (entry-exists-check entry-key) ERR_ENTRY_NONEXISTENT)
    (asserts! (is-eq (get curator-principal entry-data) tx-sender) ERR_AUTH_TOKEN_CORRUPTED)

    (map-set vault-entries
      { entry-key: entry-key }
      (merge entry-data { curator-principal: target-curator })
    )
    (ok true)
  )
)

;; Retrieval function for entry classification tags
(define-public (fetch-entry-tags (entry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (ok (get tag-array entry-data))
  )
)

;; Query function for curator principal information
(define-public (lookup-entry-curator (entry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (ok (get curator-principal entry-data))
  )
)

;; Function to retrieve entry creation timestamp
(define-public (get-entry-timestamp (entry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (ok (get creation-block entry-data))
  )
)

;; System-wide entry counter query
(define-public (get-vault-statistics)
  (ok (var-get total-vault-entries))
)

;; Payload size information retrieval
(define-public (examine-entry-payload-size (entry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (ok (get payload-size entry-data))
  )
)

;; Metadata digest extraction function
(define-public (extract-metadata-digest (entry-key uint))
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (ok (get metadata-digest entry-data))
  )
)

;; Access permission verification function
(define-public (validate-access-rights (entry-key uint) (accessor-principal principal))
  (let
    (
      (permission-data (unwrap! (map-get? entry-permissions { entry-key: entry-key, accessor-principal: accessor-principal }) ERR_PERMISSION_BREACH))
    )
    (ok (get granted permission-data))
  )
)

;; Comprehensive metadata update function with full validation
(define-public (modify-vault-entry-data 
  (entry-key uint)
  (updated-entity-code (string-ascii 64))
  (updated-payload-size uint)
  (updated-metadata-digest (string-ascii 128))
  (updated-tag-array (list 10 (string-ascii 32)))
)
  (let
    (
      (entry-data (unwrap! (map-get? vault-entries { entry-key: entry-key }) ERR_ENTRY_NONEXISTENT))
    )
    (asserts! (entry-exists-check entry-key) ERR_ENTRY_NONEXISTENT)
    (asserts! (is-eq (get curator-principal entry-data) tx-sender) ERR_AUTH_TOKEN_CORRUPTED)
    (asserts! (> (len updated-entity-code) u0) ERR_KEY_PATTERN_BROKEN)
    (asserts! (< (len updated-entity-code) u65) ERR_KEY_PATTERN_BROKEN)
    (asserts! (> updated-payload-size u0) ERR_PAYLOAD_EXCESSIVE)
    (asserts! (< updated-payload-size u1000000000) ERR_PAYLOAD_EXCESSIVE)
    (asserts! (> (len updated-metadata-digest) u0) ERR_KEY_PATTERN_BROKEN)
    (asserts! (< (len updated-metadata-digest) u129) ERR_KEY_PATTERN_BROKEN)
    (asserts! (verify-tag-array-integrity updated-tag-array) ERR_TAG_SEQUENCE_INVALID)

    (map-set vault-entries
      { entry-key: entry-key }
      (merge entry-data { 
        entity-code: updated-entity-code, 
        payload-size: updated-payload-size, 
        metadata-digest: updated-metadata-digest, 
        tag-array: updated-tag-array 
      })
    )
    (ok true)
  )
)

