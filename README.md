# Medical Research Data Registry

A decentralized smart contract for managing multi-disciplinary research data, researcher credentials, and institutional registrations on the Stacks blockchain.

## Features

- **Researcher Credential Management** - Tiered access control (Principal Researcher, Co-Researcher, Data Curator, Auditor)
- **Research Project Lifecycle** - Track proposals through approval, implementation, and conclusion states
- **Institutional Verification** - Register and verify research institutions
- **Audit Trail** - Complete state change history with timestamps and approvers
- **Data Collection Tracking** - Monitor progress against target data collection points
- **Budget Allocation** - Track research funding and allocations per project

## Smart Contract

**Network:** Stacks Testnet/Mainnet
**Language:** Clarity 2.1
**File:** `contracts/research-data-registry.clar`

## Setup Instructions

1. Deploy the contract using Clarinet or your preferred deployment tool
2. Initialize the registry with `initialize-registry` (owner only)
3. Register researchers with appropriate credential levels
4. Begin submitting research proposals

## Key Functions

- `initialize-registry()` - Initialize registry (owner only)
- `register-researcher(researcher, level, institution, credentials-hash)` - Add credentialed researchers
- `submit-research-proposal(...)` - Create new research project proposals
- `approve-research-proposal(project-id)` - Approve submitted proposals
- `transition-research-state(project-id, new-state, reason)` - Manage research lifecycle
- `update-data-collection(project-id, collected-count)` - Report progress
- `revoke-researcher-access(researcher)` - Deactivate researcher accounts

## Security Features

- Role-based access control with multiple privilege levels
- State machine validation for research progression
- Immutable audit trail of all changes
- Credential hash verification
- Active/inactive researcher flags
- Budget and data point limit validation
