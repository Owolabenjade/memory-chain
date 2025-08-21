;; memory-storage.clar - Core Memory Management Contract
;; MemoryChain - Decentralized Memory Palace on Bitcoin

;; ===============================================
;; DATA STRUCTURES
;; ===============================================

;; Memory data structure
(define-map memories 
    uint ;; memory-id (unique identifier)
    {
        title: (string-ascii 100),
        description: (string-ascii 500), 
        ipfs-hash: (string-ascii 100),
        owner: principal,
        family-id: (optional uint),
        category: (string-ascii 20), ;; "photo", "document", "video", "letter"
        created-at: uint,
        updated-at: uint,
        is-active: bool
    }
)

;; Memory counter for unique IDs
(define-data-var memory-counter uint u0)

;; User memory count for easy querying
(define-map user-memory-count principal uint)

;; ===============================================
;; ERROR CONSTANTS
;; ===============================================

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-MEMORY-NOT-FOUND (err u101))
(define-constant ERR-INVALID-MEMORY-DATA (err u102))
(define-constant ERR-MEMORY-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-CATEGORY (err u104))

;; ===============================================
;; PRIVATE FUNCTIONS
;; ===============================================

;; Validate memory category
(define-private (is-valid-category (category (string-ascii 20)))
    (or 
        (is-eq category "photo")
        (is-eq category "document") 
        (is-eq category "video")
        (is-eq category "letter")
        (is-eq category "other")
    )
)

;; Generate next memory ID
(define-private (get-next-memory-id)
    (let ((current-id (var-get memory-counter)))
        (var-set memory-counter (+ current-id u1))
        (+ current-id u1)
    )
)

;; Update user memory count
(define-private (increment-user-memory-count (user principal))
    (let ((current-count (default-to u0 (map-get? user-memory-count user))))
        (map-set user-memory-count user (+ current-count u1))
        (ok true)
    )
)

;; ===============================================
;; PUBLIC FUNCTIONS
;; ===============================================

;; Create new memory
(define-public (create-memory 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (ipfs-hash (string-ascii 100))
    (category (string-ascii 20))
    (family-id (optional uint))
)
    (let (
        (memory-id (get-next-memory-id))
        (caller tx-sender)
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
        ;; Validate inputs
        (asserts! (> (len title) u0) ERR-INVALID-MEMORY-DATA)
        (asserts! (> (len ipfs-hash) u0) ERR-INVALID-MEMORY-DATA)
        (asserts! (is-valid-category category) ERR-INVALID-CATEGORY)
        
        ;; Create memory record
        (map-set memories memory-id {
            title: title,
            description: description,
            ipfs-hash: ipfs-hash,
            owner: caller,
            family-id: family-id,
            category: category,
            created-at: current-time,
            updated-at: current-time,
            is-active: true
        })
        
        ;; Update user memory count
        (try! (increment-user-memory-count caller))
        
        ;; Return memory ID
        (ok memory-id)
    )
)

;; Update existing memory (owner only)
(define-public (update-memory 
    (memory-id uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
)
    (let (
        (memory-data (unwrap! (map-get? memories memory-id) ERR-MEMORY-NOT-FOUND))
        (caller tx-sender)
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
        ;; Check authorization
        (asserts! (is-eq caller (get owner memory-data)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active memory-data) ERR-MEMORY-NOT-FOUND)
        
        ;; Validate inputs
        (asserts! (> (len title) u0) ERR-INVALID-MEMORY-DATA)
        
        ;; Update memory
        (map-set memories memory-id (merge memory-data {
            title: title,
            description: description,
            updated-at: current-time
        }))
        
        (ok memory-id)
    )
)

;; Transfer memory ownership
(define-public (transfer-memory (memory-id uint) (new-owner principal))
    (let (
        (memory-data (unwrap! (map-get? memories memory-id) ERR-MEMORY-NOT-FOUND))
        (caller tx-sender)
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
        ;; Check authorization
        (asserts! (is-eq caller (get owner memory-data)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active memory-data) ERR-MEMORY-NOT-FOUND)
        
        ;; Transfer ownership
        (map-set memories memory-id (merge memory-data {
            owner: new-owner,
            updated-at: current-time
        }))
        
        ;; Update memory counts
        (let ((old-owner-count (default-to u0 (map-get? user-memory-count caller)))
              (new-owner-count (default-to u0 (map-get? user-memory-count new-owner))))
            (map-set user-memory-count caller (- old-owner-count u1))
            (map-set user-memory-count new-owner (+ new-owner-count u1))
        )
        
        (ok memory-id)
    )
)

;; Soft delete memory (mark as inactive)
(define-public (delete-memory (memory-id uint))
    (let (
        (memory-data (unwrap! (map-get? memories memory-id) ERR-MEMORY-NOT-FOUND))
        (caller tx-sender)
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
        ;; Check authorization
        (asserts! (is-eq caller (get owner memory-data)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active memory-data) ERR-MEMORY-NOT-FOUND)
        
        ;; Mark as inactive
        (map-set memories memory-id (merge memory-data {
            is-active: false,
            updated-at: current-time
        }))
        
        ;; Update user memory count
        (let ((current-count (default-to u0 (map-get? user-memory-count caller))))
            (map-set user-memory-count caller (- current-count u1))
        )
        
        (ok memory-id)
    )
)

;; ===============================================
;; READ-ONLY FUNCTIONS
;; ===============================================

;; Get memory details (with access control - basic version)
(define-read-only (get-memory (memory-id uint))
    (match (map-get? memories memory-id)
        memory-data 
            (if (get is-active memory-data)
                (ok memory-data)
                ERR-MEMORY-NOT-FOUND
            )
        ERR-MEMORY-NOT-FOUND
    )
)

;; Get user's memory count
(define-read-only (get-user-memory-count (user principal))
    (default-to u0 (map-get? user-memory-count user))
)

;; Check if user owns memory
(define-read-only (is-memory-owner (memory-id uint) (user principal))
    (match (map-get? memories memory-id)
        memory-data 
            (and 
                (is-eq user (get owner memory-data))
                (get is-active memory-data)
            )
        false
    )
)

;; Get total memory count in system
(define-read-only (get-total-memory-count)
    (var-get memory-counter)
)

;; Get memory by category (simplified version)
(define-read-only (get-memory-category (memory-id uint))
    (match (map-get? memories memory-id)
        memory-data (ok (get category memory-data))
        ERR-MEMORY-NOT-FOUND
    )
)
