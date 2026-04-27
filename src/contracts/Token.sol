// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;


contract Token {
    string public name = "Deed Token";
    string public symbol = "Deed";
    uint8 public decimals = 18;                          // Fix 1: uint8, not uint256
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance; // Fix 2: added

    // ── Events ──────────────────────────────────────────────────────────────
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value); // Fix 3: added

    // ── Constructor ─────────────────────────────────────────────────────────
    constructor() {
        totalSupply = 1_000_000 * (10 ** decimals);
        balanceOf[msg.sender] = totalSupply;
        emit Transfer(address(0), msg.sender, totalSupply);
    }

    // ── External / Public Functions ─────────────────────────────────────────

    /**
     * @notice Transfer tokens to a recipient.
     * @param _to     Recipient address (must not be zero address).
     * @param _value  Amount to transfer.
     */
    function transfer(address _to, uint256 _value)
        public
        returns (bool success)
    {
        require(_to != address(0), "Transfer to zero address"); // Fix 4: added
        require(balanceOf[msg.sender] >= _value, "Insufficient balance");

        balanceOf[msg.sender] -= _value;
        balanceOf[_to]        += _value;

        emit Transfer(msg.sender, _to, _value);
        return true;
    }

    /**
     * @notice Approve a spender to use up to `_value` tokens on your behalf.
     * @param _spender  Address authorised to spend.
     * @param _value    Maximum amount they may spend.
     */
    function approve(address _spender, uint256 _value)
        public
        returns (bool success)
    {
        require(_spender != address(0), "Approve to zero address");

        allowance[msg.sender][_spender] = _value;

        emit Approval(msg.sender, _spender, _value);
        return true;
    }

    /**
     * @notice Transfer tokens on behalf of `_from` (requires prior approval).
     * @param _from   Token owner.
     * @param _to     Recipient address (must not be zero address).
     * @param _value  Amount to transfer.
     */
    function transferFrom(
        address _from,
        address _to,
        uint256 _value
    ) public returns (bool success) {
        require(_to != address(0), "Transfer to zero address");
        require(balanceOf[_from] >= _value, "Insufficient balance");
        require(allowance[_from][msg.sender] >= _value, "Allowance exceeded");

        allowance[_from][msg.sender] -= _value;
        balanceOf[_from]             -= _value;
        balanceOf[_to]               += _value;

        emit Transfer(_from, _to, _value);
        return true;
    }
}
