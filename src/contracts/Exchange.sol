// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

interface IERC20 {
    function transfer(address _to, uint256 _value) external returns (bool success);
    function transferFrom(address _from, address _to, uint256 _value) external returns (bool success);
}

contract Exchange {
    address public constant ETHER = address(0);

    address public owner;
    address public feeAccount;
    uint256 public feePercent;

    struct Order {
        uint256 id;
        address user;
        address tokenGet;
        uint256 amountGet;
        address tokenGive;
        uint256 amountGive;
        uint256 timestamp;
    }

    uint256 public orderCount;
    mapping(uint256 => Order) public orders;
    mapping(uint256 => bool) public orderCancelled;
    mapping(uint256 => bool) public orderFilled;
    mapping(address => mapping(address => uint256)) public tokens;
    bool private locked;

    event Deposit(address token, address user, uint256 amount, uint256 balance);
    event Withdraw(address token, address user, uint256 amount, uint256 balance);
    event OrderCreated(
        uint256 id,
        address user,
        address tokenGet,
        uint256 amountGet,
        address tokenGive,
        uint256 amountGive,
        uint256 timestamp
    );
    event Cancel(
        uint256 id,
        address user,
        address tokenGet,
        uint256 amountGet,
        address tokenGive,
        uint256 amountGive,
        uint256 timestamp
    );
    event Trade(
        uint256 id,
        address user,
        address tokenGet,
        uint256 amountGet,
        address tokenGive,
        uint256 amountGive,
        address userFill,
        uint256 timestamp
    );
    event FeeAccountUpdated(address indexed oldFeeAccount, address indexed newFeeAccount);

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }
    
    modifier nonReentrant() {
        require(!locked, "ReentrancyGuard");
        locked = true;
        _;
        locked = false;
    }

    constructor(address _feeAccount, uint256 _feePercent) {
        require(_feeAccount != address(0), "feeAccount is zero");
        owner = msg.sender;
        feeAccount = _feeAccount;
        feePercent = _feePercent;
    }

    function setFeeAccount(address _feeAccount) external onlyOwner {
        require(_feeAccount != address(0), "feeAccount is zero");
        address old = feeAccount;
        feeAccount = _feeAccount;
        emit FeeAccountUpdated(old, _feeAccount);
    }

    function depositEther() external payable nonReentrant {
        require(msg.value > 0, "No ether sent");
        tokens[ETHER][msg.sender] += msg.value;
        emit Deposit(ETHER, msg.sender, msg.value, tokens[ETHER][msg.sender]);
    }

    function withdrawEther(uint256 _amount) external nonReentrant {
        require(_amount > 0, "Amount is zero");
        require(tokens[ETHER][msg.sender] >= _amount, "Insufficient ether balance");
        tokens[ETHER][msg.sender] -= _amount;
        (bool success, ) = payable(msg.sender).call{value: _amount}("");
        require(success, "Ether transfer failed");
        emit Withdraw(ETHER, msg.sender, _amount, tokens[ETHER][msg.sender]);
    }

    function depositToken(address _token, uint256 _amount) external nonReentrant {
        require(_token != ETHER, "Invalid token");
        require(_amount > 0, "Amount is zero");
        _safeTransferFrom(_token, msg.sender, address(this), _amount);
        tokens[_token][msg.sender] += _amount;
        emit Deposit(_token, msg.sender, _amount, tokens[_token][msg.sender]);
    }

    function withdrawToken(address _token, uint256 _amount) external nonReentrant {
        require(_token != ETHER, "Invalid token");
        require(_amount > 0, "Amount is zero");
        require(tokens[_token][msg.sender] >= _amount, "Insufficient token balance");
        tokens[_token][msg.sender] -= _amount;
        _safeTransfer(_token, msg.sender, _amount);
        emit Withdraw(_token, msg.sender, _amount, tokens[_token][msg.sender]);
    }

    function balanceOf(address _token, address _user) external view returns (uint256) {
        return tokens[_token][_user];
    }

    function makeOrder(
        address _tokenGet,
        uint256 _amountGet,
        address _tokenGive,
        uint256 _amountGive
    ) external {
        require(_amountGet > 0, "amountGet is zero");
        require(_amountGive > 0, "amountGive is zero");
        require(tokens[_tokenGive][msg.sender] >= _amountGive, "Insufficient balance to order");

        orderCount += 1;
        orders[orderCount] = Order(
            orderCount,
            msg.sender,
            _tokenGet,
            _amountGet,
            _tokenGive,
            _amountGive,
            block.timestamp
        );

        emit OrderCreated(
            orderCount,
            msg.sender,
            _tokenGet,
            _amountGet,
            _tokenGive,
            _amountGive,
            block.timestamp
        );
    }

    function cancelOrder(uint256 _id) external {
        require(_id > 0 && _id <= orderCount, "Order does not exist");
        Order memory order = orders[_id];
        require(order.user == msg.sender, "Not order owner");
        orderCancelled[_id] = true;

        emit Cancel(
            order.id,
            msg.sender,
            order.tokenGet,
            order.amountGet,
            order.tokenGive,
            order.amountGive,
            block.timestamp
        );
    }

    function fillOrder(uint256 _id) external nonReentrant {
        require(_id > 0 && _id <= orderCount, "Order does not exist");
        require(!orderFilled[_id], "Order already filled");
        require(!orderCancelled[_id], "Order cancelled");

        Order memory order = orders[_id];
        require(order.user != msg.sender, "Cannot fill own order");
        _trade(order, msg.sender);
        orderFilled[_id] = true;
    }

    function _trade(Order memory order, address _userFill) internal {
        uint256 feeAmount = (order.amountGet * feePercent) / 100;
        require(tokens[order.tokenGet][_userFill] >= (order.amountGet + feeAmount), "Insufficient fill balance");
        require(tokens[order.tokenGive][order.user] >= order.amountGive, "Maker has insufficient balance");

        // tokenGet flows from filler to maker (+ feeAccount)
        tokens[order.tokenGet][_userFill] -= (order.amountGet + feeAmount);
        tokens[order.tokenGet][order.user] += order.amountGet;
        tokens[order.tokenGet][feeAccount] += feeAmount;

        // tokenGive flows from maker to filler
        tokens[order.tokenGive][order.user] -= order.amountGive;
        tokens[order.tokenGive][_userFill] += order.amountGive;

        emit Trade(
            order.id,
            order.user,
            order.tokenGet,
            order.amountGet,
            order.tokenGive,
            order.amountGive,
            _userFill,
            block.timestamp
        );
    }

    function _safeTransfer(address _token, address _to, uint256 _value) internal {
        (bool success, bytes memory data) = _token.call(
            abi.encodeWithSelector(IERC20.transfer.selector, _to, _value)
        );
        require(success && (data.length == 0 || abi.decode(data, (bool))), "Token transfer failed");
    }

    function _safeTransferFrom(address _token, address _from, address _to, uint256 _value) internal {
        (bool success, bytes memory data) = _token.call(
            abi.encodeWithSelector(IERC20.transferFrom.selector, _from, _to, _value)
        );
        require(success && (data.length == 0 || abi.decode(data, (bool))), "Token transfer failed");
    }
}
