# Tab-Collector-Garbage-Noncollector

A decentralized tab management system built on Stacks blockchain that transforms your browser chaos into a curated collection of procrastination artifacts.

## Overview

Tab-Collector-Garbage-Noncollector is a smart contract system that helps users manage their ever-growing collection of browser tabs. It provides a blockchain-based solution for tracking "read later" items and enforcing mindful context switching through cooldown mechanisms.

### The Problem

Modern browsers enable infinite tab accumulation, leading to:
- 173+ open tabs becoming a "living museum of good intentions"
- Lost productivity from constant context switching
- Cognitive overload from unmanaged information streams
- No accountability for actually reading saved content

### The Solution

This project implements two interconnected smart contracts:

1. **read-later-forever-queue**: A persistent, blockchain-backed queue for storing links and articles you intend to read, complete with categorization, prioritization, and completion tracking.

2. **context-switch-cooldown**: An enforcement mechanism that creates intentional friction between context switches, encouraging focused work sessions and mindful browsing habits.

## Features

### Read Later Queue
- **Persistent Storage**: Links stored on-chain, never lost across devices or browser sessions
- **Priority Management**: Assign urgency levels to items
- **Category Organization**: Tag items by topic or project
- **Completion Tracking**: Mark items as read and track your progress
- **Item Metadata**: Store titles, descriptions, and timestamps

### Context Switch Cooldown
- **Enforced Delays**: Configurable cooldown periods between context switches
- **Session Tracking**: Monitor your switching patterns over time
- **Streak Rewards**: Build streaks for maintaining focus
- **Customizable Rules**: Set personal cooldown durations
- **Override Mechanism**: Emergency bypass with logged accountability

## Architecture

### Smart Contracts

Both contracts are written in Clarity and designed to be:
- **Self-contained**: No cross-contract calls or external dependencies
- **Gas-efficient**: Optimized for minimal transaction costs
- **User-friendly**: Clear error messages and intuitive function names
- **Auditable**: Transparent on-chain behavior

### Data Structures

**read-later-forever-queue**:
- Queue entries with URL, title, description, category, priority
- User-specific collections
- Completion status tracking
- Timestamp metadata

**context-switch-cooldown**:
- Cooldown state per user
- Last switch timestamp
- Cooldown duration settings
- Override logs
- Focus streak counters

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Tab-Collector-Garbage-Noncollector

# Install dependencies
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create new contract
clarinet contract new <contract-name>

# Open Clarinet console
clarinet console

# Deploy to testnet
clarinet deploy --testnet
```

## Usage Examples

### Adding Items to Read Later Queue

```clarity
;; Add a new article to your queue
(contract-call? .read-later-forever-queue add-item
  "https://example.com/article"
  "Interesting Article Title"
  "A fascinating piece about blockchain"
  "blockchain"
  u2) ;; priority level 2
```

### Starting a Focus Session

```clarity
;; Begin a focus session with 30-minute cooldown
(contract-call? .context-switch-cooldown start-cooldown u1800)
```

## Testing

The project includes comprehensive test suites for both contracts:

```bash
# Run all tests
npm test

# Run specific contract tests
npm test -- read-later-forever-queue
npm test -- context-switch-cooldown

# Check contract syntax
clarinet check
```

## Deployment

### Testnet Deployment

```bash
clarinet deploy --testnet
```

### Mainnet Deployment

```bash
clarinet deploy --mainnet
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## Project Philosophy

This project embraces the absurdity of digital hoarding while providing practical tools for managing it. We recognize that:

- Saving links is easier than reading them
- Intention doesn't equal action
- Context switching is addictive
- Sometimes you need enforced boundaries

The blockchain layer adds:
- **Permanence**: Your shame is forever recorded
- **Accountability**: Can't hide from your queue size
- **Portability**: Access your collection anywhere
- **Transparency**: Your procrastination is auditable

## License

MIT License - See LICENSE file for details

## Acknowledgments

- Stacks blockchain community
- Clarinet development team
- All the productivity gurus whose advice we ignore
- Every browser tab that deserves better

## Roadmap

- [ ] Social features: Share queues with accountability partners
- [ ] Analytics dashboard: Visualize your procrastination patterns
- [ ] NFT achievements: Mint badges for focus streaks
- [ ] Integration: Browser extension for seamless tab capture
- [ ] Gamification: Leaderboards for longest focus sessions

---

**Remember**: The first step to managing your tabs is admitting you have a problem. The second step is putting it on the blockchain. 🗂️✨
