# MemoryChain API Documentation

## Smart Contract APIs

### memory-storage.clar

#### Public Functions

##### `create-memory`
```clarity
(create-memory (title (string-ascii 100)) (description (string-ascii 500)) (ipfs-hash (string-ascii 100)))
Description: Store new memory metadata on-chain

Parameters:

title: Memory title (max 100 chars)

description: Memory description (max 500 chars)

ipfs-hash: IPFS content hash for the actual file

Returns: (ok uint) - Memory ID on success

Access: Any authenticated user

update-memory
clarity
Copy
(update-memory (memory-id uint) (title (string-ascii 100)) (description (string-ascii 500)))
Description: Modify existing memory metadata

Access: Memory owner only

transfer-memory
clarity
Copy
(transfer-memory (memory-id uint) (new-owner principal))
Description: Transfer memory ownership to another user

Access: Memory owner only

delete-memory
clarity
Copy
(delete-memory (memory-id uint))
Description: Remove memory from storage

Access: Memory owner only

Read-Only Functions
get-memory
clarity
Copy
(get-memory (memory-id uint))
Returns: Memory details if user has access permission

get-user-memories
clarity
Copy
(get-user-memories (user principal))
Returns: List of memory IDs owned by user

get-memory-count
clarity
Copy
(get-memory-count)
Returns: Total number of memories in the system

is-memory-owner
clarity
Copy
(is-memory-owner (memory-id uint) (user principal))
Returns: true if user owns the memory

family-access.clar
Public Functions
create-family
clarity
Copy
(create-family (family-name (string-ascii 50)))
Description: Create a new family group

Returns: (ok uint) - Family ID on success

invite-member
clarity
Copy
(invite-member (family-id uint) (member principal) (role (string-ascii 10)))
Description: Invite user to family with specific role

Roles: "owner", "admin", "member", "viewer"

Access: Family owner/admin only

accept-invitation
clarity
Copy
(accept-invitation (family-id uint))
Description: Accept family membership invitation

Access: Invited user only

remove-member
clarity
Copy
(remove-member (family-id uint) (member principal))
Description: Remove member from family

Access: Family owner/admin only

Read-Only Functions
get-family-members
clarity
Copy
(get-family-members (family-id uint))
Returns: List of family members and their roles

get-user-families
clarity
Copy
(get-user-families (user principal))
Returns: List of families user belongs to

has-family-access
clarity
Copy
(has-family-access (family-id uint) (user principal) (memory-id uint))
Returns: true if user can access memory through family membership

Frontend API (Planned)
Memory Management Endpoints
Upload Memory
Method: POST

Endpoint: /api/memories/upload

Process:

Client-side file encryption

IPFS upload

Smart contract metadata storage

Response: Memory ID and transaction hash

Retrieve Memory
Method: GET

Endpoint: /api/memories/{id}

Process:

Verify user access permissions

Retrieve IPFS content hash

Fetch and decrypt file

Response: Decrypted memory content

List Memories
Method: GET

Endpoint: /api/memories

Query Parameters: family_id, category, date_range

Response: Paginated list of accessible memories

Family Management Endpoints
Create Family
Method: POST

Endpoint: /api/families

Body: { "name": "Family Name" }

Response: Family ID and invitation link

Manage Members
Method: POST/DELETE

Endpoint: /api/families/{id}/members

Operations: Invite, remove, change role

Response: Updated member list

Error Codes
Smart Contract Errors
100: Unauthorized access

101: Memory not found

102: Invalid memory data

103: Family not found

104: Member already exists

105: Invalid role assignment

Frontend Errors
400: Invalid request format

401: Authentication required

403: Insufficient permissions

404: Resource not found

500: Internal server error

Rate Limits
Smart Contract Calls
Memory creation: 10 per hour per user

Family operations: 5 per hour per user

Read operations: Unlimited

IPFS Operations
File upload: 100MB per day per user

File retrieval: Unlimited

Pinning requests: 50 per day per user

Authentication
Stacks Authentication
Wallet-based authentication (Leather, Xverse)

Principal-based identity verification

Session management through wallet connection

API Authentication (Future)
JWT tokens for session management

Rate limiting per authenticated user

API key management for developers

This API documentation will be updated as development progresses and features are implemented.
