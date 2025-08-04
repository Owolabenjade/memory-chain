;; MemoryChain - Decentralized Memory Storage on Stacks
;; Core memory vault contract for storing and managing family memories

;; Define memory data structure
(define-map memories
  { memory-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    content-hash: (string-ascii 64),  ;; IPFS hash for encrypted content
    created-at: uint,
    access-level: (string-ascii 20),  ;; "public", "family", "private"
    memory-type: (string-ascii 30),   ;; "story", "recipe", "lesson", "skill"
    metadata: (string-ascii 200)
  }
)

;; Track memory ownership and access
(define-map memory-access
  { memory-id: uint, accessor: principal }
  { can-read: bool, can-edit: bool, granted-at: uint }
)

;; Basic inheritance tracking
(define-map memory-inheritance
  { memory-id: uint }
  {
    beneficiaries: (list 5 principal),
    unlock-height: uint,
    inheritance-active: bool,
    inheritance-message: (string-ascii 200)
  }
)

;; Memory counter for unique IDs
(define-data-var memory-counter uint u0)

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-MEMORY-NOT-FOUND (err u404))
(define-constant ERR-INVALID-MEMORY-TYPE (err u400))
(define-constant ERR-INVALID-ACCESS-LEVEL (err u402))
(define-constant ERR-INVALID-TITLE (err u403))
(define-constant ERR-INVALID-CONTENT-HASH (err u405))
(define-constant ERR-INVALID-UNLOCK-HEIGHT (err u407))
(define-constant ERR-INHERITANCE-LOCKED (err u408))

;; Create a new memory entry
(define-public (create-memory 
    (title (string-ascii 100))
    (content-hash (string-ascii 64))
    (access-level (string-ascii 20))
    (memory-type (string-ascii 30))
    (metadata (string-ascii 200))
  )
  (let 
    (
      (memory-id (+ (var-get memory-counter) u1))
    )
    ;; Validate inputs
    (asserts! (and (> (len title) u0) (<= (len title) u100)) ERR-INVALID-TITLE)
    (asserts! (and (> (len content-hash) u40) (<= (len content-hash) u64)) ERR-INVALID-CONTENT-HASH)
    (asserts! (is-valid-access-level access-level) ERR-INVALID-ACCESS-LEVEL)
    (asserts! (is-valid-memory-type memory-type) ERR-INVALID-MEMORY-TYPE)
    
    ;; Store the memory
    (map-set memories
      { memory-id: memory-id }
      {
        creator: tx-sender,
        title: title,
        content-hash: content-hash,
        created-at: block-height,
        access-level: access-level,
        memory-type: memory-type,
        metadata: metadata
      }
    )
    
    ;; Grant creator full access
    (map-set memory-access
      { memory-id: memory-id, accessor: tx-sender }
      { can-read: true, can-edit: true, granted-at: block-height }
    )
    
    ;; Update counter
    (var-set memory-counter memory-id)
    
    (ok memory-id)
  )
)

;; Grant access to another user
(define-public (grant-access (memory-id uint) (user principal) (can-read bool) (can-edit bool))
  (let 
    (
      (memory (unwrap! (map-get? memories { memory-id: memory-id }) ERR-MEMORY-NOT-FOUND))
    )
    ;; Only creator can grant access
    (asserts! (is-eq (get creator memory) tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Grant access
    (map-set memory-access
      { memory-id: memory-id, accessor: user }
      { can-read: can-read, can-edit: can-edit, granted-at: block-height }
    )
    
    (ok true)
  )
)

;; Set inheritance for a memory
(define-public (set-inheritance 
    (memory-id uint)
    (beneficiaries (list 5 principal))
    (unlock-height uint)
    (inheritance-message (string-ascii 200))
  )
  (let 
    (
      (memory (unwrap! (map-get? memories { memory-id: memory-id }) ERR-MEMORY-NOT-FOUND))
    )
    ;; Only creator can set inheritance
    (asserts! (is-eq (get creator memory) tx-sender) ERR-NOT-AUTHORIZED)
    ;; Unlock height must be in the future
    (asserts! (> unlock-height block-height) ERR-INVALID-UNLOCK-HEIGHT)
    
    ;; Set inheritance details
    (map-set memory-inheritance
      { memory-id: memory-id }
      {
        beneficiaries: beneficiaries,
        unlock-height: unlock-height,
        inheritance-active: true,
        inheritance-message: inheritance-message
      }
    )
    
    (ok true)
  )
)

;; Claim inherited memory
(define-public (claim-inheritance (memory-id uint))
  (let 
    (
      (inheritance (unwrap! (map-get? memory-inheritance { memory-id: memory-id }) ERR-MEMORY-NOT-FOUND))
      (is-beneficiary (is-some (index-of (get beneficiaries inheritance) tx-sender)))
    )
    ;; Check if caller is a beneficiary
    (asserts! is-beneficiary ERR-NOT-AUTHORIZED)
    ;; Check if inheritance is unlocked
    (asserts! (>= block-height (get unlock-height inheritance)) ERR-INHERITANCE-LOCKED)
    
    ;; Grant access to the beneficiary
    (map-set memory-access
      { memory-id: memory-id, accessor: tx-sender }
      { can-read: true, can-edit: false, granted-at: block-height }
    )
    
    (ok true)
  )
)

;; Get memory details
(define-read-only (get-memory (memory-id uint))
  (map-get? memories { memory-id: memory-id })
)

;; Check if user can access memory
(define-read-only (can-access-memory (memory-id uint) (user principal))
  (default-to 
    { can-read: false, can-edit: false, granted-at: u0 }
    (map-get? memory-access { memory-id: memory-id, accessor: user })
  )
)

;; Check if inheritance is unlocked
(define-read-only (is-inheritance-unlocked (memory-id uint))
  (match (map-get? memory-inheritance { memory-id: memory-id })
    inheritance (and 
                  (get inheritance-active inheritance)
                  (>= block-height (get unlock-height inheritance)))
    false
  )
)

;; Get inheritance details
(define-read-only (get-inheritance-info (memory-id uint))
  (map-get? memory-inheritance { memory-id: memory-id })
)

;; Validation helper functions
(define-private (is-valid-access-level (access-level (string-ascii 20)))
  (or 
    (is-eq access-level "public")
    (is-eq access-level "family") 
    (is-eq access-level "private")
  )
)

(define-private (is-valid-memory-type (memory-type (string-ascii 30)))
  (or 
    (is-eq memory-type "story")
    (is-eq memory-type "recipe") 
    (is-eq memory-type "lesson")
    (is-eq memory-type "skill")
    (is-eq memory-type "photo")
    (is-eq memory-type "document")
  )
)

;; Get total memory count
(define-read-only (get-memory-count)
  (var-get memory-counter)
)

;; Get memories created by a specific user (simplified)
(define-read-only (get-user-memory-count (user principal))
  (let 
    (
      (total-memories (var-get memory-counter))
    )
    ;; Simple implementation for now
    (fold check-memory-creator (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) { user: user, count: u0 })
  )
)

;; Helper for counting user memories
(define-private (check-memory-creator (memory-id uint) (acc { user: principal, count: uint }))
  (match (map-get? memories { memory-id: memory-id })
    memory (if (is-eq (get creator memory) (get user acc))
             { user: (get user acc), count: (+ (get count acc) u1) }
             acc)
    acc
  )
)