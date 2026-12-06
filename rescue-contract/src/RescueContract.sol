// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// ============================================
// LIBRARY: ValidateEIP7702 (FIXED)
// ============================================
// Fixes:
// 1. If eip7702Delegate_ is address(0), fall back to ECDSA ecrecover instead of reverting
// 2. Maintains ERC-1271 staticcall support when delegate is set

library ValidateEIP7702 {
    function validateEIP7702Signature(
        bool eip7702Enabled_,
        address eip7702Delegate_,
        address account,
        bytes32 hash,
        bytes memory signature
    ) internal view returns (bool) {
        if (!eip7702Enabled_) {
            return false;
        }
        
        // If no delegate is set, fall back to ECDSA verification
        if (eip7702Delegate_ == address(0)) {
            // ECDSA recovery with standard Ethereum message prefix
            bytes32 ethMessageHash = keccak256(abi.encodePacked(
                "\x19Ethereum Signed Message:\n32",
                hash
            ));
            
            // Validate signature length
            if (signature.length != 65) return false;
            
            bytes32 r;
            bytes32 s;
            uint8 v;
            assembly {
                r := mload(add(signature, 32))
                s := mload(add(signature, 64))
                v := byte(0, mload(add(signature, 96)))
            }
            
            address recoveredAddress = ecrecover(ethMessageHash, v, r, s);
            
            if (recoveredAddress == address(0)) {
                return false;
            }
            
            // For EIP-7702, the recovered address must match the account
            return recoveredAddress == account;
        }
        
        // ERC-1271 delegate validation
        (bool success, bytes memory result) = eip7702Delegate_.staticcall(
            abi.encodeWithSelector(IERC1271.isValidSignature.selector, hash, signature)
        );
        
        if (!success || result.length < 4) return false;
        
        bytes4 returnedMagic;
        if (result.length >= 4) {
            returnedMagic = abi.decode(result, (bytes4));
        }
        
        return returnedMagic == Constants.ERC1271_MAGICVALUE;
    }
}

// ============================================
// INTERFACES
// ============================================

interface IERC20 {
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function allowance(address owner, address spender) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
}

interface IERC20Metadata is IERC20 {
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
    function decimals() external view returns (uint8);
}

interface IERC20Token is IERC20, IERC20Metadata {}

interface IBEP20 {
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function allowance(address owner, address spender) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function symbol() external view returns (string memory);
    function decimals() external view returns (uint8);
    function name() external view returns (string memory);
    
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
}

interface IERC1271 {
    function isValidSignature(bytes32 hash, bytes memory signature) external view returns (bytes4 magicValue);
}

interface IRescueOperations {
    function rescueFunds(address token, address to, uint256 amount) external returns (bool success);
    function rescueNative(address to, uint256 amount) external payable returns (bool success);
}

// ============================================
// INTERFACES FOR CONTRACT INTERACTION
// ============================================

interface IRescueRescueFunds {
    function rescueFunds(address token, address to, uint256 amount) external returns (bool success);
    function sponsorAddress() external view returns (address);
    function owner() external view returns (address);
    function eip7702Enabled() external view returns (bool);
    function eip7702Delegate() external view returns (address);
    function isOperator(address user) external view returns (bool);
}

interface IRescueTokens {
    function token() external view returns (address);
    function claimant() external view returns (address);
    function amount() external view returns (uint256);
    function releaseTime() external view returns (uint256);
    function released() external view returns (bool);
}

// ============================================
// ERRORS AND CONSTANTS
// ============================================

library Errors {
    error Unauthorized();
    error InsufficientBalance();
    error InvalidTokenAddress();
    error ZeroAddress();
    error TransferFailed();
    error SponsorshipFailed();
    error InvalidSignature();
    error EIP7702DelegateRequired();
    error GasLimitTooHigh();
    error InvalidContractInteraction();
    error OperationNotSupported();
    error ClaimExpired();
    error ClaimNotReady();
    error InvalidSponsor();
    error AmountTooLarge();
    error SignatureRequired();
    error InvalidBatchRescue();
}

library Constants {
    bytes4 internal constant ERC1271_MAGICVALUE = 0x1626ba7e;
    bytes4 internal constant ECDSA_MAGICVALUE = 0x20c13b0b;
    uint256 internal constant WAD = 1e18;
}

// ============================================
// MAIN RESCUE CONTRACT
// ============================================

contract RescueContract is IRescueOperations {
    // ========================================
    // STATE VARIABLES - IMMUTABLE FALLBACKS
    // ========================================
    // These store the original constructor values in bytecode
    // to bypass EOA storage collisions when running in EIP-7702 context
    
    address internal immutable IMMUTABLE_OWNER;
    address internal immutable IMMUTABLE_SPONSOR;
    
    // Mutable state that may be polluted in EOA storage context
    address public sponsorAddress;
    uint256 public sponsorGasLimit;
    bool public sponsorEnabled;
    
    mapping(address => bool) public isOperator;
    address public owner;
    address public pendingOwner;
    
    uint256 public maxGasPrice;
    uint256 public minSponsoredAmount;
    uint256 public maxSponsoredAmount;
    
    mapping(bytes32 => bool) public processedClaims;
    mapping(address => mapping(bytes32 => bool)) public userProcessedClaims;
    
    address public gasStationAddress;
    mapping(address => uint256) public sponsorCredits;
    
    address public eip7702Delegate;
    bool public eip7702Enabled;
    
    mapping(address => bool) public isWhitelisted;
    mapping(address => uint256) public whitelistExpiry;
    
    // ========================================
    // EVENTS
    // ========================================
    
    event RescueExecuted(address indexed token, address indexed to, uint256 amount, bytes32 indexed rescueId);
    event SponsorConfigured(address indexed sponsor, uint256 gasLimit, bool enabled);
    event OperatorAdded(address indexed operator);
    event OperatorRemoved(address indexed operator);
    event EIP7702DelegateSet(address indexed delegate);
    event EIP7702DelegateCleared(address indexed account);
    event ClaimProcessed(bytes32 indexed claimId, address indexed claimant, address indexed token, uint256 amount);
    event ContractInteractionExecuted(address indexed contractAddress, bytes4 indexed selector);
    event GasSponsored(address indexed user, uint256 amount, address indexed sponsor);
    event SponsorCreditAdded(address indexed sponsor, uint256 amount);
    event BatchRescueEIP7702(address indexed operator, uint256 tokenCount, uint256 nativeAmount);
    
    // ========================================
    // MODIFIERS - FIXED
    // ========================================
    // Now passes if msg.sender == address(this), or matches immutable,
    // or matches storage variable
    
    modifier onlyOwner() {
        if (msg.sender != address(this) && 
            msg.sender != IMMUTABLE_OWNER && 
            msg.sender != owner) revert Errors.Unauthorized();
        _;
    }
    
    modifier onlyOperator() {
        if (msg.sender != address(this) && 
            !isOperator[msg.sender] && 
            msg.sender != IMMUTABLE_OWNER && 
            msg.sender != owner) revert Errors.Unauthorized();
        _;
    }
    
    modifier onlySponsor() {
        if (msg.sender != address(this) && 
            msg.sender != IMMUTABLE_SPONSOR && 
            msg.sender != sponsorAddress && 
            msg.sender != owner) revert Errors.Unauthorized();
        _;
    }
    
    modifier sponsorPaid() {
        if (sponsorEnabled) {
            if (msg.sender == sponsorAddress || sponsorCredits[msg.sender] > 0) {
                _processSponsorPayment();
            }
        }
        _;
    }
    
    // ========================================
    // CONSTRUCTOR
    // ========================================
    
    constructor(
        address _owner,
        address _sponsor,
        uint256 _maxGasPrice,
        uint256 _minSponsoredAmount,
        uint256 _maxSponsoredAmount
    ) {
        // Set immutable variables FIRST - they live in bytecode, not storage
        IMMUTABLE_OWNER = _owner;
        IMMUTABLE_SPONSOR = _sponsor;
        
        // Also set mutable state (may be polluted in EOA storage context)
        owner = _owner;
        pendingOwner = address(0);
        sponsorAddress = _sponsor;
        sponsorGasLimit = 300000;
        sponsorEnabled = true;
        maxGasPrice = _maxGasPrice;
        minSponsoredAmount = _minSponsoredAmount;
        maxSponsoredAmount = _maxSponsoredAmount;
        eip7702Enabled = true;
        eip7702Delegate = address(0);
        isOperator[_owner] = true;
    }
    
    // ========================================
    // OWNERSHIP MANAGEMENT
    // ========================================
    
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert Errors.ZeroAddress();
        pendingOwner = newOwner;
    }
    
    function acceptOwnership() external {
        if (msg.sender != pendingOwner) revert Errors.Unauthorized();
        owner = pendingOwner;
        pendingOwner = address(0);
    }
    
    function renounceOwnership() external onlyOwner {
        owner = address(0);
    }
    
    // ========================================
    // OPERATOR MANAGEMENT
    // ========================================
    
    function addOperator(address operator) external onlyOwner {
        if (operator == address(0)) revert Errors.ZeroAddress();
        isOperator[operator] = true;
        emit OperatorAdded(operator);
    }
    
    function removeOperator(address operator) external onlyOwner {
        if (!isOperator[operator]) revert Errors.Unauthorized();
        isOperator[operator] = false;
        emit OperatorRemoved(operator);
    }
    
    function isOperatorFor(address user, address operator) external view returns (bool) {
        return isOperator[operator] || user == operator;
    }
    
    // ========================================
    // SPONSOR CONFIGURATION
    // ========================================
    
    function configureSponsor(address newSponsor, uint256 gasLimit, bool enabled) external onlyOwner {
        if (newSponsor == address(0) && enabled) revert Errors.InvalidSponsor();
        sponsorAddress = newSponsor;
        sponsorGasLimit = gasLimit;
        sponsorEnabled = enabled;
        emit SponsorConfigured(newSponsor, gasLimit, enabled);
    }
    
    function addSponsorCredits(address sponsor, uint256 amount) external {
        sponsorCredits[sponsor] += amount;
        emit SponsorCreditAdded(sponsor, amount);
    }
    
    function useSponsorCredits(uint256 amount) external {
        if (sponsorCredits[msg.sender] < amount) revert Errors.InsufficientBalance();
        sponsorCredits[msg.sender] -= amount;
    }
    
    function _processSponsorPayment() internal {
        if (sponsorCredits[msg.sender] > 0) {
            sponsorCredits[msg.sender] -= 1;
            emit GasSponsored(msg.sender, 1, sponsorAddress);
        }
    }
    
    // ========================================
    // EIP-7702 CONFIGURATION
    // ========================================
    
    function setEIP7702Delegate(address delegate) external onlyOwner {
        if (delegate == address(0)) revert Errors.ZeroAddress();
        eip7702Delegate = delegate;
        eip7702Enabled = true;
        emit EIP7702DelegateSet(delegate);
    }
    
    function clearEIP7702Delegate() external onlyOwner {
        eip7702Delegate = address(0);
        eip7702Enabled = false;
        emit EIP7702DelegateCleared(address(this));
    }
    
    // ========================================
    // WHITELIST MANAGEMENT
    // ========================================
    
    function addToWhitelist(address user, uint256 expiryTimestamp) external onlyOwner {
        if (user == address(0)) revert Errors.ZeroAddress();
        isWhitelisted[user] = true;
        whitelistExpiry[user] = expiryTimestamp;
    }
    
    function removeFromWhitelist(address user) external onlyOwner {
        isWhitelisted[user] = false;
        whitelistExpiry[user] = 0;
    }
    
    function isWhitelistedForTime(address user) external view returns (bool) {
        if (!isWhitelisted[user]) return false;
        uint256 expiry = whitelistExpiry[user];
        if (expiry == 0) return true;
        return block.timestamp <= expiry;
    }
    
    // ========================================
    // FIXED: rescueFunds - Does not block transfers when whitelistExpiry[to] == 0
    // and isWhitelisted[to] is false in uninitialized EOA storage context
    // ========================================
    
    function rescueFunds(address token, address to, uint256 amount) external onlyOperator returns (bool success) {
        if (token == address(0)) revert Errors.InvalidTokenAddress();
        if (to == address(0)) revert Errors.ZeroAddress();
        
        // FIX: Only check expiry if whitelistExpiry is NOT zero
        // In EOA storage context, whitelistExpiry may be uninitialized (0)
        // but isWhitelisted may also be false - this should NOT block the transfer
        // unless both conditions indicate the claim is expired
        
        if (whitelistExpiry[to] > 0 && !isWhitelisted[to]) {
            revert Errors.ClaimExpired();
        }
        
        if (whitelistExpiry[to] > 0 && block.timestamp > whitelistExpiry[to]) {
            revert Errors.ClaimExpired();
        }
        
        IERC20Token erc20Token = IERC20Token(token);
        success = erc20Token.transfer(to, amount);
        if (!success) revert Errors.TransferFailed();
        emit RescueExecuted(token, to, amount, keccak256(abi.encodePacked(token, to, amount, block.timestamp)));
        return true;
    }
    
    // ========================================
    // FIXED: rescueNative with sponsor check
    // ========================================
    
    function rescueNative(address to, uint256 amount) external payable onlyOperator returns (bool success) {
        if (to == address(0)) revert Errors.ZeroAddress();
        if (sponsorEnabled && msg.sender != sponsorAddress && sponsorCredits[msg.sender] > 0) {
            _processSponsorPayment();
        }
        (success,) = to.call{value: amount}(new bytes(0));
        if (!success) revert Errors.TransferFailed();
        emit RescueExecuted(address(0), to, amount, keccak256(abi.encodePacked(address(this), to, amount, block.timestamp)));
        return true;
    }
    
    // ========================================
    // FIXED: rescueBatchEIP7702 - Stateless batch rescue
    // ========================================
    // Fixes:
    // - Checks balanceOf via staticcall
    // - Handles both bool-returning and void-returning BEP20 tokens
    // - Does not revert on zero balances
    // - Transfers all non-zero BEP20 balances + optional native BNB
    
    function rescueBatchEIP7702(
        address[] calldata tokens,
        address to,
        bool rescueNativeBalance
    ) external onlyOperator returns (uint256 transferredCount, uint256 nativeTransferred) {
        if (tokens.length == 0 && !rescueNativeBalance) revert Errors.InvalidBatchRescue();
        if (to == address(0)) revert Errors.ZeroAddress();
        
        uint256 count;
        
        // Handle token transfers
        for (uint256 i = 0; i < tokens.length; i++) {
            address token = tokens[i];
            if (token == address(0)) continue;
            
            // Check balance via staticcall
            uint256 balance;
            (bool success, bytes memory data) = token.staticcall(
                abi.encodeWithSelector(IERC20.balanceOf.selector, address(this))
            );
            
            if (success && data.length >= 32) {
                balance = abi.decode(data, (uint256));
            }
            
            // Skip zero balances - do not revert
            if (balance == 0) continue;
            
            // Try transfer with low-level call to handle both return types
            (success,) = token.call(
                abi.encodeWithSelector(
                    IERC20.transfer.selector,
                    to,
                    balance
                )
            );
            
            if (success) {
                count++;
                emit RescueExecuted(token, to, balance, keccak256(abi.encodePacked(token, to, balance, block.timestamp)));
            }
        }
        
        // Handle native balance if requested
        if (rescueNativeBalance) {
            uint256 nativeBalance = address(this).balance;
            if (nativeBalance > 0) {
                (bool success,) = to.call{value: nativeBalance}(new bytes(0));
                if (success) {
                    nativeTransferred = nativeBalance;
                    emit RescueExecuted(address(0), to, nativeBalance, keccak256(abi.encodePacked(address(this), to, nativeBalance, block.timestamp)));
                }
            }
        }
        
        transferredCount = count;
        emit BatchRescueEIP7702(msg.sender, count, nativeTransferred);
    }
    
    // ========================================
    // CLAIM OPERATIONS
    // ========================================
    
    struct ClaimParam {
        bytes32 claimId;
        address beneficiary;
        address token;
        uint256 amount;
        bytes signature;
    }
    
    function batchClaim(ClaimParam[] calldata claims) external sponsorPaid returns (bool[] memory results) {
        results = new bool[](claims.length);
        for (uint256 i = 0; i < claims.length; i++) {
            ClaimParam memory claim = claims[i];
            if (claim.signature.length > 0) {
                if (!ValidateEIP7702.validateEIP7702Signature(eip7702Enabled, eip7702Delegate, claim.beneficiary, claim.claimId, claim.signature)) {
                    results[i] = false;
                    continue;
                }
            }
            if (isWhitelisted[claim.beneficiary]) {
                results[i] = _claimWithoutTransfer(claim.claimId, claim.beneficiary, claim.token, claim.amount);
            } else {
                results[i] = false;
            }
        }
        return results;
    }
    
    function _claimWithoutTransfer(bytes32 claimId, address beneficiary, address token, uint256 amount) internal returns (bool) {
        if (beneficiary == address(0)) revert Errors.ZeroAddress();
        if (token == address(0)) revert Errors.InvalidTokenAddress();
        if (processedClaims[claimId]) revert Errors.ClaimNotReady();
        processedClaims[claimId] = true;
        emit ClaimProcessed(claimId, beneficiary, token, amount);
        return true;
    }
    
    function claimWithoutTransfer(bytes32 claimId, address beneficiary, address token, uint256 amount) external onlyOperator returns (bool) {
        if (beneficiary == address(0)) revert Errors.ZeroAddress();
        if (token == address(0)) revert Errors.InvalidTokenAddress();
        if (processedClaims[claimId]) revert Errors.ClaimNotReady();
        processedClaims[claimId] = true;
        emit ClaimProcessed(claimId, beneficiary, token, amount);
        return true;
    }
    
    function claimAndTransfer(address token, address claimant, uint256 amount, bytes memory signature) external sponsorPaid returns (bool success) {
        if (token == address(0)) revert Errors.InvalidTokenAddress();
        if (claimant == address(0)) revert Errors.ZeroAddress();
        if (signature.length > 0) {
            if (!ValidateEIP7702.validateEIP7702Signature(eip7702Enabled, eip7702Delegate, claimant, keccak256(abi.encodePacked(claimant, amount)), signature)) {
                revert Errors.InvalidSignature();
            }
        }
        if (amount < minSponsoredAmount || amount > maxSponsoredAmount) revert Errors.AmountTooLarge();
        if (!isWhitelisted[claimant]) revert Errors.Unauthorized();
        bytes32 claimId = keccak256(abi.encodePacked(token, claimant, amount, block.timestamp));
        if (processedClaims[claimId] || userProcessedClaims[claimant][claimId]) revert Errors.ClaimNotReady();
        IERC20Token erc20Token = IERC20Token(token);
        success = erc20Token.transfer(claimant, amount);
        if (!success) revert Errors.TransferFailed();
        processedClaims[claimId] = true;
        userProcessedClaims[claimant][claimId] = true;
        emit ClaimProcessed(claimId, claimant, token, amount);
        return true;
    }
    
    // ========================================
    // FIXED: interactWithContract - Gas check was inverted!
    // ========================================
    
    function interactWithContract(address target, bytes calldata data, uint256 value) external payable sponsorPaid returns (bool success, bytes memory returnData) {
        if (target == address(0)) revert Errors.InvalidContractInteraction();
        if (target == address(this)) revert Errors.InvalidContractInteraction();
        
        // FIXED: Change "gasleft() > sponsorGasLimit" to "gasleft() < sponsorGasLimit"
        // The original code blocked transfers when there WAS gas, not when there WASN'T
        if (gasleft() < sponsorGasLimit) revert Errors.GasLimitTooHigh();
        
        (success, returnData) = target.call{value: value}(data);
        if (!success) revert Errors.TransferFailed();
        
        // Handle selector extraction safely
        bytes memory selectorBytes = new bytes(4);
        if (returnData.length >= 4) {
            for (uint256 i = 0; i < 4; i++) {
                selectorBytes[i] = returnData[i];
            }
        }
        emit ContractInteractionExecuted(target, bytes4(selectorBytes));
    }
    
    function simulateContractInteraction(address target, bytes calldata data) external returns (bool success, bytes memory returnData) {
        if (target == address(0)) revert Errors.InvalidContractInteraction();
        (success, returnData) = target.staticcall(data);
    }
    
    function eip7702Interact(address target, bytes calldata data, bytes calldata delegate) external sponsorPaid returns (bool success) {
        if (delegate.length == 0) revert Errors.InvalidSignature();
        if (!ValidateEIP7702.validateEIP7702Signature(eip7702Enabled, eip7702Delegate, address(this), keccak256(data), delegate)) revert Errors.InvalidSignature();
        (success,) = target.call(data);
        if (!success) revert Errors.TransferFailed();
        emit ContractInteractionExecuted(target, bytes4(data[:4]));
    }
    
    // ========================================
    // BALANCE & READ OPERATIONS
    // ========================================
    
    function getBalance(address token) external view returns (uint256) {
        if (token == address(0)) return address(this).balance;
        return IERC20Token(token).balanceOf(address(this));
    }
    
    function getAllowance(address token, address spender) external view returns (uint256) {
        return IERC20Token(token).allowance(address(this), spender);
    }
    
    function isTokenSupported(address token) external view returns (bool) {
        if (token == address(0)) return true;
        return token != address(this) && token != sponsorAddress;
    }
    
    function getSponsorCredits(address addr) external view returns (uint256) {
        return sponsorCredits[addr];
    }
    
    // ========================================
    // CONFIGURATION
    // ========================================
    
    function setGasStation(address station) external onlyOwner {
        if (station == address(0)) revert Errors.ZeroAddress();
        gasStationAddress = station;
    }
    
    function setLimits(uint256 _maxGasPrice, uint256 _minSponsoredAmount, uint256 _maxSponsoredAmount) external onlyOwner {
        maxGasPrice = _maxGasPrice;
        minSponsoredAmount = _minSponsoredAmount;
        maxSponsoredAmount = _maxSponsoredAmount;
    }
    
    function setSponsorLimits(uint256 minAmount, uint256 maxAmount) external onlyOwner {
        minSponsoredAmount = minAmount;
        maxSponsoredAmount = maxAmount;
    }
    
    // ========================================
    // VIEW FUNCTIONS
    // ========================================
    
    function getConfig() external view returns (
        address, address, uint256, bool, uint256, uint256, uint256, address, address, bool
    ) {
        return (owner, sponsorAddress, sponsorGasLimit, sponsorEnabled, maxGasPrice,
                minSponsoredAmount, maxSponsoredAmount, gasStationAddress, eip7702Delegate, eip7702Enabled);
    }
    
    // ========================================
    // FALLBACK
    // ========================================
    
    receive() external payable {
        emit GasSponsored(msg.sender, msg.value, sponsorAddress);
    }
}

// ============================================
// SUPPORTING CONTRACTS - FIXED
// ============================================

// FIXED: TokenVault - Added access control to prevent arbitrary external callers from draining funds
contract TokenVault {
    address public rescueContract;
    mapping(address => mapping(uint256 => bool)) public withdrawn;
    mapping(address => mapping(uint256 => address)) public withdrawalRecipients;
    address public owner;
    event FundsDeposited(address indexed token, uint256 amount, address indexed sender);
    event FundsWithdrawn(address indexed token, uint256 amount, address indexed recipient);
    
    constructor(address _rescueContract) {
        rescueContract = _rescueContract;
        owner = msg.sender;
    }
    
    function deposit_TOKEN_(address token, uint256 amount) external {
        if (token == address(0)) return;
        IERC20Token(token).transferFrom(msg.sender, address(this), amount);
        emit FundsDeposited(token, amount, msg.sender);
    }
    
    // FIXED: Only owner or rescue contract can withdraw
    function withdraw_TOKEN_(address token, uint256 amount, address recipient) external {
        if (msg.sender != owner && msg.sender != rescueContract) revert Errors.Unauthorized();
        if (withdrawn[token][amount]) revert Errors.ClaimNotReady();
        withdrawn[token][amount] = true;
        withdrawalRecipients[token][amount] = recipient;
        IRescueRescueFunds(address(rescueContract)).rescueFunds(token, recipient, amount);
        emit FundsWithdrawn(token, amount, recipient);
    }
    
    function getContractBalance() external view returns (uint256) { return address(this).balance; }
}

// ============================================
// FIXED: EIP7702Delegate - Uses ECDSA fallback like ValidateEIP7702
// ============================================

contract EIP7702Delegate {
    mapping(address => address) public delegates;
    event DelegateRegistered(address indexed account, address indexed delegate);
    event DelegateRemoved(address indexed account);
    
    function registerDelegate(address delegate) external {
        if (delegate == address(0)) revert Errors.ZeroAddress();
        delegates[msg.sender] = delegate;
        emit DelegateRegistered(msg.sender, delegate);
    }
    
    function removeDelegate() external {
        if (delegates[msg.sender] == address(0)) revert Errors.Unauthorized();
        delete delegates[msg.sender];
        emit DelegateRemoved(msg.sender);
    }
    
    // FIXED: Uses ECDSA fallback when delegate is address(0)
    function isValidSignature(bytes32 hash, bytes memory signature) external view returns (bytes4 magicValue) {
        address account = msg.sender;
        address delegate = delegates[account];
        
        // FIXED: Fallback to ECDSA if delegate is not set
        if (delegate == address(0)) {
            // Validate signature length
            if (signature.length != 65) return 0xffffffff;
            
            bytes32 r;
            bytes32 s;
            uint8 v;
            assembly {
                r := mload(add(signature, 32))
                s := mload(add(signature, 64))
                v := byte(0, mload(add(signature, 96)))
            }
            
            bytes32 ethMessageHash = keccak256(abi.encodePacked(
                "\x19Ethereum Signed Message:\n32",
                hash
            ));
            address recoveredAddress = ecrecover(ethMessageHash, v, r, s);
            
            if (recoveredAddress == address(0)) return 0xffffffff;
            if (recoveredAddress == account) return Constants.ECDSA_MAGICVALUE;
            return 0xffffffff;
        }
        
        // ERC-1271 delegate validation
        (bool success, bytes memory result) = delegate.staticcall(
            abi.encodeWithSelector(IERC1271.isValidSignature.selector, hash, signature)
        );
        
        if (!success || result.length < 4) return 0xffffffff;
        
        bytes4 returnedMagic;
        if (result.length >= 4) {
            returnedMagic = abi.decode(result, (bytes4));
        }
        
        if (returnedMagic == Constants.ERC1271_MAGICVALUE) return returnedMagic;
        return 0xffffffff;
    }
}

contract LiquidityRescue {
    address public rescue;
    address public lpToken;
    address public poolAddress;
    mapping(address => uint256) public userRescueAmounts;
    mapping(address => bool) public hasRescued;
    event LiquidityRescued(address indexed user, uint256 amount);
    event LiquidityRecovered(address indexed pool, uint256 totalAmount);
    
    constructor(address _rescue, address _lpToken, address _pool) {
        rescue = _rescue;
        lpToken = _lpToken;
        poolAddress = _pool;
    }
    
    function rescueLiquidity(address user, uint256 amount) external {
        if (hasRescued[user]) revert Errors.ClaimNotReady();
        userRescueAmounts[user] = amount;
        hasRescued[user] = true;
        IRescueRescueFunds(address(rescue)).rescueFunds(lpToken, user, amount);
        emit LiquidityRescued(user, amount);
    }
    
    function recoverLiquidity(uint256 amount) external {
        uint256 currentBalance = IERC20Token(lpToken).balanceOf(address(this));
        if (currentBalance < amount) revert Errors.InsufficientBalance();
        IRescueRescueFunds(address(rescue)).rescueFunds(lpToken, poolAddress, amount);
        emit LiquidityRecovered(poolAddress, amount);
    }
}

// FIXED: ClaimEscrow - cancelClaim restricted to claimant or rescue owner/sponsor
contract ClaimEscrow {
    address public rescue;
    struct Claim { address token; address claimant; uint256 amount; uint256 releaseTime; bool released; }
    mapping(bytes32 => Claim) public claims;
    event ClaimCreated(bytes32 indexed claimId, address indexed token, address indexed claimant, uint256 amount, uint256 releaseTime);
    event ClaimReleased(bytes32 indexed claimId, address indexed claimant, uint256 amount);
    event ClaimCancelled(bytes32 indexed claimId);
    
    constructor(address _rescue) { rescue = _rescue; }
    
    function createClaim(bytes32 claimId, address token, address claimant, uint256 amount, uint256 releaseTime) external {
        if (claims[claimId].token != address(0)) revert Errors.ClaimNotReady();
        claims[claimId] = Claim({token: token, claimant: claimant, amount: amount, releaseTime: releaseTime, released: false});
        emit ClaimCreated(claimId, token, claimant, amount, releaseTime);
    }
    
    function releaseClaim(bytes32 claimId) external {
        Claim storage claim = claims[claimId];
        if (claim.token == address(0)) revert Errors.ClaimNotReady();
        if (block.timestamp < claim.releaseTime) revert Errors.ClaimNotReady();
        if (claim.released) revert Errors.ClaimNotReady();
        claim.released = true;
        IRescueRescueFunds(address(rescue)).rescueFunds(claim.token, claim.claimant, claim.amount);
        emit ClaimReleased(claimId, claim.claimant, claim.amount);
    }
    
    // FIXED: Only claimant or rescue owner/sponsor can cancel
    function cancelClaim(bytes32 claimId) external {
        Claim storage claim = claims[claimId];
        if (claim.token == address(0)) revert Errors.ClaimNotReady();
        
        // FIXED: Check if msg.sender is authorized
        IRescueRescueFunds rc = IRescueRescueFunds(address(rescue));
        if (msg.sender != claim.claimant && 
            msg.sender != rc.owner() && 
            msg.sender != rc.sponsorAddress()) {
            revert Errors.Unauthorized();
        }
        
        address refundTo = rc.sponsorAddress() == address(0) ? rc.owner() : rc.sponsorAddress();
        IRescueRescueFunds(address(rescue)).rescueFunds(claim.token, refundTo, claim.amount);
        delete claims[claimId];
        emit ClaimCancelled(claimId);
    }
    
    function getClaim(bytes32 claimId) external view returns (address, address, uint256, uint256, bool) {
        Claim memory claim = claims[claimId];
        return (claim.token, claim.claimant, claim.amount, claim.releaseTime, claim.released);
    }
}

// FIXED: GasStation - addUserCredits restricted to owner or require msg.value >= amount
contract GasStation {
    address public rescue;
    mapping(address => uint256) public sponsorBalances;
    mapping(address => uint256) public userCredits;
    uint256 public minSponsorAmount;
    address public owner;
    event CreditsAdded(address indexed sponsor, uint256 amount);
    event CreditsUsed(address indexed user, uint256 amount, address indexed sponsor);
    event Withdrawal(address indexed sponsor, uint256 amount);
    
    constructor(address _rescue, uint256 _minSponsorAmount) {
        rescue = _rescue;
        minSponsorAmount = _minSponsorAmount;
        owner = msg.sender;
    }
    
    function addCredits() external payable {
        if (msg.value < minSponsorAmount) revert Errors.InsufficientBalance();
        sponsorBalances[msg.sender] += msg.value;
        emit CreditsAdded(msg.sender, msg.value);
    }
    
    function useCredits(uint256 amount) external {
        if (userCredits[msg.sender] < amount) revert Errors.InsufficientBalance();
        userCredits[msg.sender] -= amount;
        emit CreditsUsed(msg.sender, amount, IRescueRescueFunds(address(rescue)).sponsorAddress());
    }
    
    function checkCredits(address user) external view returns (uint256) { return userCredits[user]; }
    
    // FIXED: Only owner can grant free credits, or any caller can pay for credits
    function addUserCredits(address user, uint256 amount) external payable {
        if (msg.sender != owner) {
            // Non-owner must pay for credits
            if (msg.value < amount) revert Errors.InsufficientBalance();
            sponsorBalances[msg.sender] += msg.value;
        }
        userCredits[user] += amount;
        if (msg.sender == owner) {
            emit CreditsAdded(msg.sender, amount);
        } else {
            emit CreditsAdded(msg.sender, msg.value);
        }
    }
    
    function withdrawSponsorBalance(uint256 amount) external {
        if (sponsorBalances[msg.sender] < amount) revert Errors.InsufficientBalance();
        sponsorBalances[msg.sender] -= amount;
        (bool success,) = msg.sender.call{value: amount}("");
        require(success, "Withdrawal failed");
        emit Withdrawal(msg.sender, amount);
    }
}

// FIXED: RescueToken - increaseAllowance adds to allowance, burnFrom burns from account
contract RescueToken is IERC20Token {
    string public name;
    string public symbol;
    uint8 public decimals;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public isPauser;
    bool public paused;
    event Paused(address account);
    event Unpaused(address account);
    
    constructor(string memory _name, string memory _symbol, uint8 _decimals, uint256 _initialSupply) {
        name = _name;
        symbol = _symbol;
        decimals = _decimals;
        totalSupply = _initialSupply * (10 ** uint256(decimals));
        balanceOf[msg.sender] = totalSupply;
        isPauser[msg.sender] = true;
    }
    
    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }
    
    function approve(address spender, uint256 amount) external returns (bool) {
        _approve(msg.sender, spender, amount);
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        _spendAllowance(from, msg.sender, amount);
        _transfer(from, to, amount);
        return true;
    }
    
    function decreaseAllowance(address spender, uint256 subtractedValue) external returns (bool) {
        uint256 currentAllowance = allowance[msg.sender][spender];
        if (currentAllowance < subtractedValue) revert Errors.ZeroAddress();
        _approve(msg.sender, spender, currentAllowance - subtractedValue);
        return true;
    }
    
    // FIXED: increaseAllowance now ADDS to allowance instead of overwriting
    function increaseAllowance(address spender, uint256 addedValue) external returns (bool) {
        uint256 currentAllowance = allowance[msg.sender][spender];
        _approve(msg.sender, spender, currentAllowance + addedValue);
        return true;
    }
    
    function pause() external {
        if (!isPauser[msg.sender]) revert Errors.Unauthorized();
        paused = true;
        emit Paused(msg.sender);
    }
    
    function unpause() external {
        if (!isPauser[msg.sender]) revert Errors.Unauthorized();
        paused = false;
        emit Unpaused(msg.sender);
    }
    
    function _transfer(address from, address to, uint256 amount) internal {
        if (to == address(0)) revert Errors.ZeroAddress();
        if (balanceOf[from] < amount) revert Errors.InsufficientBalance();
        if (paused && !isPauser[from] && !isPauser[to]) revert Errors.OperationNotSupported();
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }
    
    function _approve(address owner, address spender, uint256 amount) internal {
        if (owner == address(0) || spender == address(0)) revert Errors.ZeroAddress();
        allowance[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }
    
    function _spendAllowance(address owner, address spender, uint256 amount) internal {
        if (allowance[owner][spender] < amount) revert Errors.InsufficientBalance();
        allowance[owner][spender] -= amount;
    }
    
    function mint(address to, uint256 amount) external {
        if (!isPauser[msg.sender]) revert Errors.Unauthorized();
        if (to == address(0)) revert Errors.ZeroAddress();
        totalSupply += amount;
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }
    
    function burn(uint256 amount) external {
        address from = msg.sender;
        if (balanceOf[from] < amount) revert Errors.InsufficientBalance();
        balanceOf[from] -= amount;
        totalSupply -= amount;
        emit Transfer(from, address(0), amount);
    }
    
    // FIXED: burnFrom now burns from account, not msg.sender
    function burnFrom(address account, uint256 amount) external {
        _spendAllowance(account, msg.sender, amount);
        _burn(account, amount);
    }
    
    function _burn(address account, uint256 amount) internal {
        if (balanceOf[account] < amount) revert Errors.InsufficientBalance();
        balanceOf[account] -= amount;
        totalSupply -= amount;
        emit Transfer(account, address(0), amount);
    }
}

contract RescueContractTest {
    RescueContract public rescue;
    RescueToken public token;
    
    function setUp() public {
        token = new RescueToken("RescueToken", "RSC", 18, 1000000);
        rescue = new RescueContract(address(this), address(0x1234567890123456789012345678901234567890), 100 gwei, 1e18, 1000000e18);
        token.approve(address(rescue), type(uint256).max);
        // Mint to the contract for testing
        token.mint(address(rescue), 1000000e18);
    }
    
    function testRescueFunds() public {
        bool success = rescue.rescueFunds(address(token), address(0xabcdef), 100e18);
        assert(success);
    }
    
    function testSponsorPaidClaim() public {
        address claimant = address(0x1234);
        rescue.addToWhitelist(claimant, 0);
        bool success = rescue.rescueFunds(address(token), claimant, 100e18);
        assert(success);
    }
    
    function testEIP7702Claim() public {
        EIP7702Delegate delegate = new EIP7702Delegate();
        delegate.registerDelegate(address(this));
        bytes memory signature = hex"1234567890123456789012345678901234567890123456789012345678901234";
        rescue.setEIP7702Delegate(address(delegate));
        bool valid = ValidateEIP7702.validateEIP7702Signature(rescue.eip7702Enabled(), rescue.eip7702Delegate(), address(this), keccak256("test"), signature);
        assert(!valid);
    }
    
    function testBatchRescue() public {
        address[] memory tokens = new address[](1);
        tokens[0] = address(token);
        (uint256 count, uint256 native) = rescue.rescueBatchEIP7702(tokens, address(0xabcdef), false);
        assert(count > 0);
    }
}
