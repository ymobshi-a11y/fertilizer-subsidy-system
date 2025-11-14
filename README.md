
## Overview

A blockchain-based platform that enables governments to distribute fertilizer subsidies directly to verified farmers. The system ensures transparency, reduces intermediaries, and provides an auditable trail of subsidy allocations and claims.

## Core Features

### Farmer Registration & Verification
- Farmers register with their land details and identification
- Government officials verify farmer credentials
- Each farmer receives a unique identity on-chain

### Subsidy Allocation
- Government allocates subsidy budgets for distribution periods
- Subsidies are assigned based on land size and crop type
- Multiple allocation rounds supported

### Direct Distribution
- Verified farmers claim their allocated subsidies
- Automatic validation of eligibility
- Real-time tracking of distribution status

### Transparency & Auditing
- All transactions recorded on-chain
- Public verification of subsidy amounts
- Historical tracking of all distributions

## Smart Contract Functions

### Administrative Functions
- Initialize system with government authority
- Add/remove authorized verifiers
- Create subsidy distribution rounds
- Allocate subsidies to farmers

### Farmer Functions
- Register as a farmer with land details
- Update registration information
- Claim allocated subsidies
- View subsidy history

### Query Functions
- Check farmer verification status
- View available subsidies
- Track distribution statistics
- Audit subsidy allocations

## Technical Details

- **Language**: Clarity
- **Platform**: Stacks Blockchain
- **Testing**: Clarinet CLI

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

## Security Considerations

- Only authorized government accounts can verify farmers
- Subsidies can only be claimed by verified farmers
- Each subsidy can only be claimed once
- All state changes are permanently recorded

## License

MIT
