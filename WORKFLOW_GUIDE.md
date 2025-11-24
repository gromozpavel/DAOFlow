# GitHub Actions Workflow Guide

Complete guide for deploying and interacting with DAOFlow on Base using GitHub Actions.

## Prerequisites

### Required GitHub Secrets

Go to **Settings → Secrets and variables → Actions** and add:

```
PRIVATE_KEY=0x...                                    # Your deployer private key
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org       # Base Sepolia RPC
BASE_MAINNET_RPC_URL=https://mainnet.base.org       # Base Mainnet RPC
BASESCAN_API_KEY=YOUR_API_KEY                       # From basescan.org
```

After deployment, add contract addresses:
```
DAOFLOW_PROXY_ADDRESS=0x...
GOVERNANCE_PROXY_ADDRESS=0x...
ROLES_PROXY_ADDRESS=0x...
TREASURY_PROXY_ADDRESS=0x...
REGISTRY_PROXY_ADDRESS=0x...
```

## Workflows

### 1. Deploy Workflow

**File:** `.github/workflows/deploy.yml`

**Purpose:** Deploy all DAOFlow contracts to Base

**Usage:**
1. Go to **Actions → Deploy**
2. Click **Run workflow**
3. Select network: `base-sepolia` or `base`
4. Click **Run workflow**

**What it does:**
- ✅ Deploys all 5 modules as UUPS proxies
- ✅ Initializes with correct parameters
- ✅ Verifies contracts on Basescan
- ✅ Saves deployment addresses to artifacts

**After deployment:**
1. Download artifacts from workflow run
2. Copy contract addresses
3. Add to GitHub Secrets (see above)

### 2. On-chain Interaction Workflow

**File:** `.github/workflows/onchain-interact.yml`

**Purpose:** Interact with deployed contracts on-chain

**Usage:**
1. Go to **Actions → On-chain Interaction**
2. Click **Run workflow**
3. Choose action and parameters
4. Click **Run workflow**

#### Available Actions:

##### A. Grant Roles (First Time Setup)
```yaml
Action: grant-roles
Network: base-sepolia
```
Grants Proposer, Voter, and Executor roles to your address.

##### B. Create Proposal
```yaml
Action: create-proposal
Network: base-sepolia
Recipient: 0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb1
Amount: 50000
```
Creates a treasury payout proposal.

##### C. Vote on Proposal
```yaml
Action: vote-on-proposal
Network: base-sepolia
Proposal ID: 1
```
Casts a FOR vote on the proposal.

##### D. Queue Proposal
```yaml
Action: queue-proposal
Network: base-sepolia
Proposal ID: 1
```
Queues proposal after voting period ends.

##### E. Execute Proposal
```yaml
Action: execute-proposal
Network: base-sepolia
Proposal ID: 1
```
Executes proposal after execution delay.

### 3. Test Workflow

**File:** `.github/workflows/test.yml`

**Purpose:** Run all Foundry tests on push/PR

**Runs automatically on:**
- Push to `main` or `claude/**` branches
- Pull requests to `main`

**What it does:**
- ✅ Runs forge test suite
- ✅ Generates coverage report
- ✅ Validates contract compilation

## Complete On-chain Flow

### Step 1: Deploy Contracts

```bash
Actions → Deploy → Run workflow
  Network: base-sepolia
```

Wait for completion, download artifacts, add addresses to secrets.

### Step 2: Grant Roles

```bash
Actions → On-chain Interaction → Run workflow
  Action: grant-roles
  Network: base-sepolia
```

This gives your wallet all necessary permissions.

### Step 3: Create Proposal

```bash
Actions → On-chain Interaction → Run workflow
  Action: create-proposal
  Network: base-sepolia
  Recipient: 0xYourRecipient...
  Amount: 1000
```

Proposal ID will be shown in logs (usually 1 for first proposal).

### Step 4: Wait for Voting Delay

Default: 7200 blocks (~24 hours on Base)

Check on Basescan: `https://sepolia.basescan.org/address/{GOVERNANCE_PROXY}`

### Step 5: Vote

```bash
Actions → On-chain Interaction → Run workflow
  Action: vote-on-proposal
  Network: base-sepolia
  Proposal ID: 1
```

### Step 6: Wait for Voting Period

Default: 50400 blocks (~7 days on Base)

### Step 7: Queue Proposal

```bash
Actions → On-chain Interaction → Run workflow
  Action: queue-proposal
  Network: base-sepolia
  Proposal ID: 1
```

### Step 8: Wait for Execution Delay

Default: 86400 seconds (24 hours)

### Step 9: Execute Proposal

```bash
Actions → On-chain Interaction → Run workflow
  Action: execute-proposal
  Network: base-sepolia
  Proposal ID: 1
```

✅ **Treasury payout executes on-chain!**

## Viewing On-chain Activity

### Basescan

**Testnet:**
- DAOFlow: `https://sepolia.basescan.org/address/{DAOFLOW_PROXY}`
- Governance: `https://sepolia.basescan.org/address/{GOVERNANCE_PROXY}`
- All transactions visible in "Transactions" tab

**Mainnet:**
- DAOFlow: `https://basescan.org/address/{DAOFLOW_PROXY}`

### Workflow Logs

Every interaction workflow shows:
- Transaction hashes
- Gas used
- Current on-chain state
- Proposal details
- Voting results

### Artifacts

Each workflow run saves:
- Transaction logs
- Deployment addresses
- Contract interactions

Download from workflow run page.

## Troubleshooting

### "Insufficient funds for gas"
Add ETH to your deployer wallet on Base Sepolia:
- Get Sepolia ETH from faucet
- Bridge to Base Sepolia via bridge.base.org

### "Not a proposer/voter"
Run `grant-roles` action first.

### "Below threshold"
Your voting power is too low. Default threshold: 100000e18

### "Voting not started"
Wait for voting delay blocks to pass after proposal creation.

### Network Errors
Workflows have automatic retry with exponential backoff (2s, 4s, 8s, 16s).

## Security Notes

⚠️ **NEVER commit private keys to repo**

✅ Always use GitHub Secrets for:
- `PRIVATE_KEY`
- API keys
- RPC URLs (optional, but recommended)

✅ Mainnet deployments:
- Test on Sepolia first
- Verify all contracts
- Double-check proposal data

✅ Contract addresses are public:
- Safe to commit after deployment
- Add to README for community

## Advanced: Custom Scripts

To add new on-chain interactions:

1. Create script in `script/` directory
2. Add action to `onchain-interact.yml`
3. Test on Sepolia first
4. Document in this guide

Example:
```solidity
// script/CustomAction.s.sol
contract CustomActionScript is Script {
    function run() external {
        // Your custom logic
    }
}
```

Then add to workflow:
```yaml
- name: Custom Action
  if: inputs.action == 'custom-action'
  run: |
    forge script script/CustomAction.s.sol \
      --rpc-url $RPC_URL \
      --broadcast
```

## Resources

- [Foundry Book](https://book.getfoundry.sh/)
- [Base Documentation](https://docs.base.org/)
- [GitHub Actions Docs](https://docs.github.com/en/actions)
- [Basescan](https://basescan.org/)
