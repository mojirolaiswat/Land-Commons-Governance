# Community Land Trust Governance Contract

## Overview

A decentralized smart contract system for managing collective land ownership through tokenized shares. This contract enables democratic governance, transparent land allocation, and community-driven decision making for land trusts.

## Key Features

- Tokenized ownership shares representing fractional land ownership
- Democratic governance through weighted voting based on share ownership
- Land parcel registration and usage application system
- Community proposal and voting mechanism
- Transparent allocation and tracking of land resources

## System Architecture

### Core Components

1. **Share Management**: Members purchase ownership shares that grant both fractional ownership and governance rights
2. **Land Registry**: Tracks all land parcels with detailed location, size, and occupancy information
3. **Governance System**: Enables community proposals and weighted voting on trust decisions
4. **Usage Applications**: Members can apply for temporary usage rights of available land parcels

### Constants

- **Maximum Total Shares**: 1,000,000
- **Minimum Governance Shares**: 100 shares required to participate in governance
- **Voting Period**: 144 blocks per proposal
- **Contract Owner**: Set at deployment time

## Functions

### Share Management

#### acquire-ownership-shares
Allows members to purchase ownership shares in the community land trust.

**Parameters:**
- `number-of-shares` (uint): Quantity of shares to purchase

**Returns:** Number of shares successfully purchased

**Requirements:**
- Purchase amount must be greater than 0
- Total shares cannot exceed maximum capacity (1,000,000)

#### transfer-ownership-shares
Enables share transfers between community members.

**Parameters:**
- `receiving-member` (principal): Recipient address
- `transfer-amount` (uint): Number of shares to transfer

**Returns:** Confirmation of successful transfer

**Requirements:**
- Transfer amount must be greater than 0
- Sender must have sufficient shares
- Cannot transfer to self
- Recipient must be valid principal address

### Land Management

#### register-new-land-parcel
Registers new land parcels into the community trust. Only executable by contract administrator.

**Parameters:**
- `location-description` (string-ascii 100): Geographic location details
- `area-size` (uint): Area in square meters
- `usage-category` (string-ascii 50): Designated use category

**Returns:** Unique identifier for the newly registered parcel

**Access Control:** Contract owner only

#### submit-land-usage-application
Members submit applications to use specific land parcels.

**Parameters:**
- `parcel-id` (uint): Identifier of desired parcel
- `duration-in-blocks` (uint): Requested usage duration
- `usage-purpose` (string-ascii 200): Intended purpose description

**Returns:** Confirmation of application submission

**Requirements:**
- Applicant must hold at least 100 shares
- Parcel must be available (not currently occupied)

#### authorize-land-usage
Administrator reviews and approves land usage applications.

**Parameters:**
- `parcel-id` (uint): Identifier of parcel to allocate
- `applicant-address` (principal): Address of approved applicant

**Returns:** Confirmation of approval and occupancy assignment

**Access Control:** Contract owner only

#### return-land-to-pool
Releases land parcel back to available pool.

**Parameters:**
- `parcel-id` (uint): Identifier of parcel to release

**Returns:** Confirmation of successful release

**Access Control:** Current occupant or contract owner

### Governance

#### submit-governance-proposal
Creates new governance proposal for community voting.

**Parameters:**
- `title-text` (string-ascii 100): Proposal title
- `description-text` (string-ascii 500): Detailed proposal description

**Returns:** Unique identifier for the created proposal

**Requirements:**
- Proposer must hold at least 100 shares
- Governance system must be active

#### cast-vote-on-proposal
Records member vote on active governance proposal with weighted voting power.

**Parameters:**
- `proposal-id` (uint): Identifier of proposal
- `support-proposal` (bool): true for yes vote, false for no vote

**Returns:** Confirmation of vote recording

**Requirements:**
- Voter must hold at least 100 shares
- Cannot vote twice on same proposal
- Proposal voting period must be active

#### toggle-governance-system
Enables or disables the governance system.

**Returns:** New governance system status

**Access Control:** Contract owner only

## Read-Only Functions

### query-member-share-balance
Retrieves current share balance for a specific member.

**Parameters:**
- `member-address` (principal): Address to query

**Returns:** Number of shares owned

### query-member-voting-weight
Retrieves governance voting power for a specific member.

**Parameters:**
- `member-address` (principal): Address to query

**Returns:** Voting weight based on share ownership

### query-land-parcel-details
Retrieves complete details for a specific land parcel.

**Parameters:**
- `parcel-id` (uint): Parcel identifier

**Returns:** All parcel information including location, size, category, and occupancy status

### query-proposal-details
Retrieves complete details for a specific governance proposal.

**Parameters:**
- `proposal-id` (uint): Proposal identifier

**Returns:** All proposal information including vote tallies and status

### check-voting-record
Checks if a member has voted on a specific proposal.

**Parameters:**
- `proposal-id` (uint): Proposal identifier
- `member-address` (principal): Member address

**Returns:** Boolean indicating if member has voted

### query-usage-application
Retrieves land usage application details.

**Parameters:**
- `parcel-id` (uint): Parcel identifier
- `applicant-address` (principal): Applicant address

**Returns:** Application information and approval status

### query-total-circulating-shares
Retrieves total number of shares currently in circulation.

**Returns:** Count of all issued shares

### calculate-remaining-share-capacity
Calculates remaining shares available for purchase.

**Returns:** Number of shares that can still be acquired

### check-parcel-availability
Determines if a land parcel is available for usage applications.

**Parameters:**
- `parcel-id` (uint): Parcel identifier

**Returns:** Boolean indicating availability status

## Error Codes

### Access Control
- **ERR-UNAUTHORIZED-ACCESS (100)**: Caller lacks required permissions
- **ERR-MINIMUM-SHARES-REQUIRED (109)**: Insufficient shares for operation

### Invalid Operations
- **ERR-INSUFFICIENT-SHARES (101)**: Not enough shares for transfer
- **ERR-INVALID-AMOUNT (107)**: Invalid quantity specified
- **ERR-INVALID-DURATION (111)**: Invalid duration parameter
- **ERR-INVALID-INPUT (112)**: Input validation failed
- **ERR-TRANSFER-FAILED (108)**: Share transfer operation failed

### Resource Not Found
- **ERR-LAND-NOT-FOUND (102)**: Land parcel does not exist
- **ERR-PROPOSAL-NOT-FOUND (104)**: Proposal does not exist

### State Conflicts
- **ERR-LAND-ALREADY-EXISTS (103)**: Land parcel already registered
- **ERR-LAND-OCCUPIED (110)**: Land parcel currently in use
- **ERR-PROPOSAL-EXPIRED (105)**: Voting period has ended
- **ERR-ALREADY-VOTED (106)**: Member has already voted on proposal

## Usage Example

### Joining the Community

1. Acquire ownership shares: `(contract-call? .clt-governance acquire-ownership-shares u500)`
2. Check your balance: `(contract-call? .clt-governance query-member-share-balance tx-sender)`

### Applying for Land Usage

1. Find available parcels: `(contract-call? .clt-governance check-parcel-availability u1)`
2. Submit application: `(contract-call? .clt-governance submit-land-usage-application u1 u1000 "Community garden")`
3. Wait for administrator approval

### Participating in Governance

1. Create proposal: `(contract-call? .clt-governance submit-governance-proposal "New Initiative" "Detailed description...")`
2. Vote on proposals: `(contract-call? .clt-governance cast-vote-on-proposal u1 true)`
3. Check proposal status: `(contract-call? .clt-governance query-proposal-details u1)`

## Security Considerations

- Only the contract owner can register land parcels and approve usage applications
- Members must hold minimum shares (100) to participate in governance
- Voting power is weighted by share ownership to align incentives
- Land parcels cannot be double-allocated
- Members cannot vote twice on the same proposal
- String inputs are validated for length and content
- Principal addresses are validated to prevent burn address usage