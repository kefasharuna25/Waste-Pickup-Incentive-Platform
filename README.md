# 🗑️ Waste Pickup Incentive Platform

A blockchain-based incentive system that rewards citizens for reporting and cleaning up waste in their communities. Users submit timestamped images of their cleanup activities and receive WPT tokens as rewards.

## 🌟 Features

- 🎯 **Token Rewards**: Earn WPT tokens for each verified waste pickup
- 📸 **Image Verification**: Submit timestamped photos as proof of cleanup
- 📍 **Location Tracking**: Record cleanup locations for community mapping
- ⏰ **Rate Limiting**: Prevents spam with minimum time between pickups
- 👥 **User Management**: Track user statistics and activity
- 🔐 **Admin Controls**: Owner can verify reports and manage settings

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks blockchain testnet access

### Installation

1. Clone the repository
```bash
git clone <repository-url>
cd Waste-Pickup-Incentive-Platform
```

2. Install dependencies
```bash
npm install
```

3. Deploy the contract
```bash
clarinet deploy
```

## 💡 Usage

### For Citizens

#### 1. Register as a User
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform register-user)
```

#### 2. Report a Waste Pickup
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform report-pickup 
  "image-hash-from-ipfs-or-similar" 
  "Street corner of Main St and 5th Ave")
```

#### 3. Check Your Stats
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform get-user-stats tx-sender)
```

#### 4. Check Token Balance
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform get-balance tx-sender)
```

### For Administrators

#### Verify Pickup Reports
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform verify-pickup u1 true)
```

#### Adjust Reward Amount
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform set-reward-amount u150000000)
```

#### Set Minimum Time Between Pickups
```clarity
(contract-call? .Waste-Pickup-Incentive-Platform set-min-time-between-pickups u288)
```

## 🏗️ Contract Structure

### Token Details
- **Name**: WastePickupToken (WPT)
- **Decimals**: 6
- **Default Reward**: 100 WPT per pickup
- **Minimum Time Between Pickups**: 144 blocks (~24 hours)

### Key Functions

| Function | Description | Access |
|----------|-------------|---------|
| `register-user` | Register as a platform user | Public |
| `report-pickup` | Submit a waste pickup report | Public |
| `verify-pickup` | Verify/reject pickup reports | Owner only |
| `set-reward-amount` | Adjust token rewards | Owner only |
| `get-user-stats` | View user statistics | Read-only |
| `get-pickup-report` | View pickup report details | Read-only |

### Data Structures

#### User Stats
```clarity
{
  total-pickups: uint,
  total-rewards: uint,
  last-pickup-block: uint,
  is-active: bool
}
```

#### Pickup Reports
```clarity
{
  reporter: principal,
  timestamp: uint,
  image-hash: (string-ascii 64),
  location: (string-ascii 100),
  reward-amount: uint,
  verified: bool,
  block-height: uint
}
```

## 🛡️ Security Features

- **Rate Limiting**: Users cannot report pickups within minimum time window
- **Owner Controls**: Critical functions restricted to contract owner
- **Verification System**: Reports must be verified before rewards are final
- **Token Burning**: Invalid reports result in token penalties

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 📊 Token Economics

- Initial supply: 0 (tokens minted on demand)
- Reward mechanism: Mint new tokens for verified pickups
- Deflationary option: Burn tokens for invalid reports
- Admin mint capability for special rewards

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License.

## 🌍 Impact

This platform incentivizes community-driven environmental cleanup by:
- Rewarding positive environmental actions
- Creating transparent tracking of cleanup activities
- Building a token economy around environmental stewardship
- Encouraging regular community participation

---

*Together, we can make our communities cleaner, one pickup at a time! 🌱*
