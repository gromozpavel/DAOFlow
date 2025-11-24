# On-chain Activity Guide

## Deploy to Base Sepolia

```bash
# 1. Deploy all contracts
forge script script/Deploy.s.sol \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --broadcast \
  --verify

# 2. Save deployed addresses
export DAOFLOW_PROXY=<address_from_deployment>
export GOVERNANCE_PROXY=<governance_address>
export ROLES_PROXY=<roles_address>
export TREASURY_PROXY=<treasury_address>
```

## Grant Roles

```bash
# Grant proposer role
cast send $ROLES_PROXY \
  "grantRoleWithPower(bytes32,address,uint256)" \
  $(cast keccak "PROPOSER_ROLE()") \
  $YOUR_ADDRESS \
  0 \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY

# Grant voter role with voting power
cast send $ROLES_PROXY \
  "grantRoleWithPower(bytes32,address,uint256)" \
  $(cast keccak "VOTER_ROLE()") \
  $YOUR_ADDRESS \
  1000000000000000000000000 \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY
```

## Create Proposal

```bash
forge script script/Interact.s.sol \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --broadcast
```

## Vote on Proposal

Wait for voting delay blocks, then:

```bash
export PROPOSAL_ID=1

forge script script/Vote.s.sol \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --broadcast
```

## Queue Proposal

After voting period:

```bash
cast send $GOVERNANCE_PROXY \
  "queueProposal(uint256)" \
  $PROPOSAL_ID \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY
```

## Execute Proposal

After execution delay:

```bash
cast send $GOVERNANCE_PROXY \
  "executeProposal(uint256)" \
  $PROPOSAL_ID \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY
```

## View On-chain Data

```bash
# Get proposal details
cast call $GOVERNANCE_PROXY \
  "getProposal(uint256)(tuple)" \
  $PROPOSAL_ID \
  --rpc-url $BASE_SEPOLIA_RPC_URL

# Get voting power
cast call $ROLES_PROXY \
  "getVotingPower(address)(uint256)" \
  $YOUR_ADDRESS \
  --rpc-url $BASE_SEPOLIA_RPC_URL

# Get treasury balance
cast call $TREASURY_PROXY \
  "getBalance()(uint256)" \
  --rpc-url $BASE_SEPOLIA_RPC_URL
```

## Basescan Links

After deployment, check:
- DAOFlow: `https://sepolia.basescan.org/address/{DAOFLOW_PROXY}`
- Governance: `https://sepolia.basescan.org/address/{GOVERNANCE_PROXY}`
- Treasury: `https://sepolia.basescan.org/address/{TREASURY_PROXY}`
