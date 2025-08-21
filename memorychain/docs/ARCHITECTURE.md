# MemoryChain Architecture

## Overview
MemoryChain is built on Stacks with a multi-contract architecture for secure family memory management.

## Smart Contract Architecture

### Core Contracts
1. **memory-storage.clar** - Memory metadata and ownership
2. **family-access.clar** - Family member permissions  
3. **inheritance.clar** - Memory transfer logic (Level 3+)

### Data Flow
User Upload → Frontend → IPFS Storage → Smart Contract (metadata) → Bitcoin (security)

## Storage Strategy
- **On-chain**: Metadata, permissions, ownership records
- **IPFS**: Actual files (photos, documents, videos)
- **Client-side**: Encryption/decryption before storage

## Security Model
- Client-side encryption before any storage
- Smart contract access controls
- Multi-signature for sensitive operations
- Bitcoin finality for permanent records

*This document will be expanded during development.*
