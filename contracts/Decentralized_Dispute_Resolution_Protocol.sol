// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title Decentralized Dispute Resolution Protocol
 * @dev Smart contract for managing disputes between parties with arbitrator involvement
 */
contract DisputeResolution {
    
    enum DisputeStatus { Created, InProgress, Resolved, Cancelled }
    
    struct Dispute {
        uint256 id;
        address party1;
        address party2;
        address arbitrator;
        uint256 amount;
        string description;
        DisputeStatus status;
        address winner;
        uint256 createdAt;
        uint256 resolvedAt;
        bool party1Agreed;
        bool party2Agreed;
    }
    
    uint256 public disputeCounter;
    mapping(uint256 => Dispute) public disputes;
    mapping(address => uint256[]) public userDisputes;
    mapping(address => bool) public registeredArbitrators;
    
    uint256 public arbitratorFeePercentage = 5; // 5% fee
    address public admin;
    
    event DisputeCreated(uint256 indexed disputeId, address indexed party1, address indexed party2, uint256 amount);
    event DisputeResolved(uint256 indexed disputeId, address winner, uint256 amount);
    event ArbitratorAssigned(uint256 indexed disputeId, address indexed arbitrator);
    event ArbitratorRegistered(address indexed arbitrator);
    
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can perform this action");
        _;
    }
    
    modifier onlyArbitrator(uint256 _disputeId) {
        require(disputes[_disputeId].arbitrator == msg.sender, "Only assigned arbitrator");
        _;
    }
    
    modifier onlyDisputeParty(uint256 _disputeId) {
        require(
            disputes[_disputeId].party1 == msg.sender || 
            disputes[_disputeId].party2 == msg.sender,
            "Only dispute parties"
        );
        _;
    }
    
    constructor() {
        admin = msg.sender;
    }
    
    /**
     * @dev Register as an arbitrator
     */
    function registerArbitrator() external {
        require(!registeredArbitrators[msg.sender], "Already registered");
        registeredArbitrators[msg.sender] = true;
        emit ArbitratorRegistered(msg.sender);
    }
    
    /**
     * @dev Create a new dispute between two parties
     * @param _party2 Address of the second party
     * @param _description Description of the dispute
     */
    function createDispute(address _party2, string memory _description) external payable {
        require(msg.value > 0, "Must deposit funds");
        require(_party2 != address(0), "Invalid party2 address");
        require(_party2 != msg.sender, "Cannot dispute with yourself");
        
        disputeCounter++;
        
        Dispute storage newDispute = disputes[disputeCounter];
        newDispute.id = disputeCounter;
        newDispute.party1 = msg.sender;
        newDispute.party2 = _party2;
        newDispute.amount = msg.value;
        newDispute.description = _description;
        newDispute.status = DisputeStatus.Created;
        newDispute.createdAt = block.timestamp;
        
        userDisputes[msg.sender].push(disputeCounter);
        userDisputes[_party2].push(disputeCounter);
        
        emit DisputeCreated(disputeCounter, msg.sender, _party2, msg.value);
    }
    
    /**
     * @dev Assign an arbitrator to a dispute
     * @param _disputeId ID of the dispute
     * @param _arbitrator Address of the arbitrator
     */
    function assignArbitrator(uint256 _disputeId, address _arbitrator) external onlyDisputeParty(_disputeId) {
        Dispute storage dispute = disputes[_disputeId];
        require(dispute.status == DisputeStatus.Created, "Dispute not in created state");
        require(registeredArbitrators[_arbitrator], "Not a registered arbitrator");
        require(dispute.arbitrator == address(0), "Arbitrator already assigned");
        
        dispute.arbitrator = _arbitrator;
        dispute.status = DisputeStatus.InProgress;
        
        emit ArbitratorAssigned(_disputeId, _arbitrator);
    }
    
    /**
     * @dev Resolve a dispute by determining the winner
     * @param _disputeId ID of the dispute
     * @param _winner Address of the winning party
     */
    function resolveDispute(uint256 _disputeId, address _winner) external onlyArbitrator(_disputeId) {
        Dispute storage dispute = disputes[_disputeId];
        require(dispute.status == DisputeStatus.InProgress, "Dispute not in progress");
        require(_winner == dispute.party1 || _winner == dispute.party2, "Winner must be a party");
        
        dispute.status = DisputeStatus.Resolved;
        dispute.winner = _winner;
        dispute.resolvedAt = block.timestamp;
        
        // Calculate arbitrator fee and winner amount
        uint256 arbitratorFee = (dispute.amount * arbitratorFeePercentage) / 100;
        uint256 winnerAmount = dispute.amount - arbitratorFee;
        
        // Transfer funds
        payable(dispute.arbitrator).transfer(arbitratorFee);
        payable(_winner).transfer(winnerAmount);
        
        emit DisputeResolved(_disputeId, _winner, winnerAmount);
    }
    
    /**
     * @dev Get dispute details
     * @param _disputeId ID of the dispute
     */
    function getDispute(uint256 _disputeId) external view returns (
        address party1,
        address party2,
        address arbitrator,
        uint256 amount,
        string memory description,
        DisputeStatus status,
        address winner
    ) {
        Dispute storage dispute = disputes[_disputeId];
        return (
            dispute.party1,
            dispute.party2,
            dispute.arbitrator,
            dispute.amount,
            dispute.description,
            dispute.status,
            dispute.winner
        );
    }
    
    /**
     * @dev Get all disputes for a user
     * @param _user Address of the user
     */
    function getUserDisputes(address _user) external view returns (uint256[] memory) {
        return userDisputes[_user];
    }
    
    /**
     * @dev Update arbitrator fee percentage (admin only)
     * @param _newFeePercentage New fee percentage
     */
    function updateArbitratorFee(uint256 _newFeePercentage) external onlyAdmin {
        require(_newFeePercentage <= 20, "Fee cannot exceed 20%");
        arbitratorFeePercentage = _newFeePercentage;
    }
}