
A decentralized platform that rewards developers with tokens for verified contributions to open source projects. Project maintainers can post bounties for specific tasks, and contributors earn tokens upon successful verification of their work.

## Overview

This smart contract enables a trustless bounty system where:
- Project maintainers create bounties with specific requirements and token rewards
- Developers submit contributions linked to bounties
- Maintainers verify and approve contributions
- Approved contributors receive automatic token payouts
- The platform tracks reputation scores for both maintainers and contributors

## Core Features

### Bounty Management
- Create bounties with STX token rewards
- Set difficulty levels and requirements
- Track bounty status (open, claimed, completed, cancelled)
- Support for multiple contributors per bounty

### Contribution Tracking
- Submit work with proof links (GitHub PR, commit hash, etc.)
- Maintainer verification system
- Automatic reward distribution upon approval
- Dispute resolution mechanism

### Reputation System
- Track total bounties completed by contributors
- Monitor total rewards earned
- Maintainer credibility scoring
- Historical contribution records

### Treasury Management
- Secure escrow of bounty funds
- Automatic fund release upon approval
- Refund mechanism for cancelled bounties
- Platform fee collection (configurable)

## Contract Functions

### Admin Functions
- `initialize-contract` - Set up contract owner and initial parameters
- `update-platform-fee` - Adjust platform fee percentage
- `withdraw-platform-fees` - Collect accumulated fees

### Maintainer Functions
- `create-bounty` - Post new bounty with requirements and reward
- `verify-contribution` - Approve or reject submitted work
- `cancel-bounty` - Cancel open bounty and refund funds
- `update-bounty-details` - Modify bounty description or requirements

### Contributor Functions
- `submit-contribution` - Submit completed work for a bounty
- `claim-bounty` - Express interest in working on a bounty
- `withdraw-rewards` - Withdraw accumulated earnings

### Read-Only Functions
- `get-bounty-details` - Fetch complete bounty information
- `get-contributor-stats` - View contributor reputation and earnings
- `get-maintainer-stats` - View maintainer activity and reputation
- `get-platform-stats` - View overall platform metrics
- `get-available-bounties` - List all open bounties

## Data Structures

### Bounty
- Unique ID
- Creator (maintainer)
- Reward amount in STX
- Description and requirements
- Difficulty level
- Status (open, in-progress, completed, cancelled)
- Creation timestamp
- Claimant address (if claimed)
- Completion timestamp

### Contribution
- Contribution ID
- Bounty ID
- Contributor address
- Proof URL (GitHub link, etc.)
- Submission timestamp
- Verification status
- Verifier notes

### User Profile
- Total bounties completed
- Total rewards earned
- Reputation score
- Bounties created (for maintainers)
- Total verification count

## Usage Example

1. **Maintainer creates bounty**: Calls `create-bounty` with 1000 STX reward for a bug fix
2. **Contributor claims bounty**: Calls `claim-bounty` to express interest
3. **Contributor submits work**: Calls `submit-contribution` with GitHub PR link
4. **Maintainer verifies**: Calls `verify-contribution` to approve the work
5. **Automatic payout**: Contract transfers 1000 STX to contributor
6. **Reputation updated**: Both parties' stats are updated automatically

## Security Features

- Funds held in escrow until verification
- Only bounty creator can verify contributions
- Reentrancy protection on reward distributions
- Owner-only admin functions
- Immutable bounty history

## Configuration

Default platform fee: 2.5%
Minimum bounty amount: 100 STX
Maximum bounty duration: 180 days

## Development

Built with Clarity smart contract language for the Stacks blockchain.

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
Configure your deployment settings in `Clarinet.toml` and deploy to Testnet or Mainnet.

## License

MIT License
