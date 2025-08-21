;; family-access.clar - Family Management and Access Control
;; MemoryChain - Decentralized Memory Palace on Bitcoin

;; ===============================================
;; DATA STRUCTURES  
;; ===============================================

;; Family group structure
(define-map families
    uint ;; family-id
    {
        name: (string-ascii 50),
        owner: principal,
        created-at: uint,
        member-count: uint,
        is-active: bool
    }
)

;; Family membership with roles
(define-map family-members
    {family-id: uint, member: principal}
    {
        role: (string-ascii 10), ;; "owner", "admin", "member", "viewer" 
        joined-at: uint,
        invited-by: principal,
        is-active: bool
    }
)

;; Pending invitations
(define-map family-invitations
    {family-id: uint, invitee: principal}
    {
        inviter: principal,
        role: (string-ascii 10),
        invited-at: uint,
        expires-at: uint
    }
)

;; Family counter for unique IDs
(define-data-var family-counter uint u0)

;; ===============================================
;; ERROR CONSTANTS
;; ===============================================

(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-FAMILY-NOT-FOUND (err u201))
(define-constant ERR-MEMBER-NOT-FOUND (err u202))
(define-constant ERR-INVALID-ROLE (err u203))
(define-constant ERR-MEMBER-ALREADY-EXISTS (err u204))
(define-constant ERR-INVITATION-NOT-FOUND (err u205))
(define-constant ERR-INVITATION-EXPIRED (err u206))
(define-constant ERR-INVALID-FAMILY-DATA (err u207))

;; ===============================================
;; PRIVATE FUNCTIONS
;; ===============================================

;; Validate family member role
(define-private (is-valid-role (role (string-ascii 10)))
    (or 
        (is-eq role "owner")
        (is-eq role "admin")
        (is-eq role "member")
        (is-eq role "viewer")
    )
)

;; Check if user has admin privileges in family
(define-private (has-admin-privileges (family-id uint) (user principal))
    (match (map-get? family-members {family-id: family-id, member: user})
        member-data 
            (and 
                (get is-active member-data)
                (or 
                    (is-eq (get role member-data) "owner")
                    (is-eq (get role member-data) "admin")
                )
            )
        false
    )
)

;; Generate next family ID
(define-private (get-next-family-id)
    (let ((current-id (var-get family-counter)))
        (var-set family-counter (+ current-id u1))
        (+ current-id u1)
    )
)

;; Check if invitation is still valid (not expired)
(define-private (is-invitation-valid (family-id uint) (invitee principal))
    (match (map-get? family-invitations {family-id: family-id, invitee: invitee})
        invitation-data
            (let ((current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1)))))
                (> (get expires-at invitation-data) current-time)
            )
        false
    )
)

;; ===============================================
;; PUBLIC FUNCTIONS
;; ===============================================

;; Create new family group
(define-public (create-family (family-name (string-ascii 50)))
    (let (
        (family-id (get-next-family-id))
        (caller tx-sender)
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
        ;; Validate input
        (asserts! (> (len family-name) u0) ERR-INVALID-FAMILY-DATA)
        
        ;; Create family record
        (map-set families family-id {
            name: family-name,
            owner: caller,
            created-at: current-time,
            member-count: u1,
            is-active: true
        })
        
        ;; Add creator as owner/member
        (map-set family-members 
            {family-id: family-id, member: caller}
            {
                role: "owner",
                joined-at: current-time,
                invited-by: caller,
                is-active: true
            }
        )
        
        (ok family-id)
    )
)

;; Invite member to family
(define-public (invite-member 
    (family-id uint) 
    (invitee principal) 
    (role (string-ascii 10))
)
    (let (
        (family-data (unwrap! (map-get? families family-id) ERR-FAMILY-NOT-FOUND))
        (caller tx-sender)
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
        (expiry-time (+ current-time u604800)) ;; 7 days from now
    )
        ;; Check authorization
        (asserts! (has-admin-privileges family-id caller) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active family-data) ERR-FAMILY-NOT-FOUND)
        
        ;; Validate role
        (asserts! (is-valid-role role) ERR-INVALID-ROLE)
        
        ;; Check if already a member
        (asserts! (is-none (map-get? family-members {family-id: family-id, member: invitee})) 
                 ERR-MEMBER-ALREADY-EXISTS)
        
        ;; Create invitation
        (map-set family-invitations
            {family-id: family-id, invitee: invitee}
            {
                inviter: caller,
                role: role,
                invited-at: current-time,
                expires-at: expiry-time
            }
        )
        
        (ok family-id)
    )
)

;; Accept family invitation
(define-public (accept-invitation (family-id uint))
    (let (
        (caller tx-sender)
        (invitation-data (unwrap! (map-get? family-invitations {family-id: family-id, invitee: caller}) 
                                 ERR-INVITATION-NOT-FOUND))
        (family-data (unwrap! (map-get? families family-id) ERR-FAMILY-NOT-FOUND))
        (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
        ;; Check if invitation is still valid
        (asserts! (is-invitation-valid family-id caller) ERR-INVITATION-EXPIRED)
        (asserts! (get is-active family-data) ERR-FAMILY-NOT-FOUND)
        
        ;; Add member to family
        (map-set family-members
            {family-id: family-id, member: caller}
            {
                role: (get role invitation-data),
                joined-at: current-time,
                invited-by: (get inviter invitation-data),
                is-active: true
            }
        )
        
        ;; Update family member count
        (map-set families family-id 
            (merge family-data {
                member-count: (+ (get member-count family-data) u1)
            })
        )
        
        ;; Remove invitation
        (map-delete family-invitations {family-id: family-id, invitee: caller})
        
        (ok family-id)
    )
)

;; Remove member from family (admin only)
(define-public (remove-member (family-id uint) (member principal))
    (let (
        (caller tx-sender)
        (family-data (unwrap! (map-get? families family-id) ERR-FAMILY-NOT-FOUND))
        (member-data (unwrap! (map-get? family-members {family-id: family-id, member: member}) 
                             ERR-MEMBER-NOT-FOUND))
    )
        ;; Check authorization
        (asserts! (has-admin-privileges family-id caller) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active family-data) ERR-FAMILY-NOT-FOUND)
        (asserts! (get is-active member-data) ERR-MEMBER-NOT-FOUND)
        
        ;; Cannot remove family owner
        (asserts! (not (is-eq (get role member-data) "owner")) ERR-NOT-AUTHORIZED)
        
        ;; Remove member
        (map-set family-members
            {family-id: family-id, member: member}
            (merge member-data {is-active: false})
        )
        
        ;; Update family member count
        (map-set families family-id 
            (merge family-data {
                member-count: (- (get member-count family-data) u1)
            })
        )
        
        (ok family-id)
    )
)

;; Change member role (owner only)
(define-public (change-member-role 
    (family-id uint) 
    (member principal) 
    (new-role (string-ascii 10))
)
    (let (
        (caller tx-sender)
        (family-data (unwrap! (map-get? families family-id) ERR-FAMILY-NOT-FOUND))
        (member-data (unwrap! (map-get? family-members {family-id: family-id, member: member}) 
                             ERR-MEMBER-NOT-FOUND))
    )
        ;; Check authorization (only family owner can change roles)
        (asserts! (is-eq caller (get owner family-data)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active family-data) ERR-FAMILY-NOT-FOUND)
        (asserts! (get is-active member-data) ERR-MEMBER-NOT-FOUND)
        (asserts! (is-valid-role new-role) ERR-INVALID-ROLE)
        
        ;; Cannot change owner role or make someone else owner
        (asserts! (not (is-eq (get role member-data) "owner")) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq new-role "owner")) ERR-NOT-AUTHORIZED)
        
        ;; Update role
        (map-set family-members
            {family-id: family-id, member: member}
            (merge member-data {role: new-role})
        )
        
        (ok family-id)
    )
)

;; ===============================================
;; READ-ONLY FUNCTIONS
;; ===============================================

;; Get family details
(define-read-only (get-family (family-id uint))
    (map-get? families family-id)
)

;; Get member details
(define-read-only (get-member-details (family-id uint) (member principal))
    (map-get? family-members {family-id: family-id, member: member})
)

;; Check if user is family member
(define-read-only (is-family-member (family-id uint) (user principal))
    (match (map-get? family-members {family-id: family-id, member: user})
        member-data (get is-active member-data)
        false
    )
)

;; Check if user has specific role in family
(define-read-only (has-family-role (family-id uint) (user principal) (required-role (string-ascii 10)))
    (match (map-get? family-members {family-id: family-id, member: user})
        member-data 
            (and 
                (get is-active member-data)
                (is-eq (get role member-data) required-role)
            )
        false
    )
)

;; Check if user can access memory through family membership
(define-read-only (has-family-access (family-id uint) (user principal) (required-permission (string-ascii 10)))
    (match (map-get? family-members {family-id: family-id, member: user})
        member-data 
            (let ((user-role (get role member-data)))
                (and 
                    (get is-active member-data)
                    ;; Role hierarchy: owner > admin > member > viewer
                    (or 
                        (is-eq user-role "owner")
                        (and (is-eq required-permission "admin") 
                             (or (is-eq user-role "owner") (is-eq user-role "admin")))
                        (and (is-eq required-permission "member")
                             (or (is-eq user-role "owner") (is-eq user-role "admin") (is-eq user-role "member")))
                        (is-eq required-permission "viewer") ;; All roles can view
                    )
                )
            )
        false
    )
)

;; Get pending invitation
(define-read-only (get-invitation (family-id uint) (invitee principal))
    (map-get? family-invitations {family-id: family-id, invitee: invitee})
)

;; Get total family count
(define-read-only (get-total-family-count)
    (var-get family-counter)
)
