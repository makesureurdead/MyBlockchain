const Token = artifacts.require('Token');

require('chai')
  .use(require('chai-as-promised'))
  .should();

contract('Token', ([deployer, sender, receiver]) => {
  const name = 'Deed Token'
  const symbol = 'Deed'
  const decimals = '18'
  const totalSupply = '1000000000000000000000000'
  let token

  beforeEach(async () => {
    token = await Token.new();
  });

  describe('deployment', () => {

    it('tracks the name', async () => {
      const result = await token.name()
      result.should.equal(name);
    });

    it('tracks the symbol', async () => {
      const result = await token.symbol()
      result.should.equal(symbol);
    });

    it('tracks the decimals', async () => {
      const result = await token.decimals();
      result.toString().should.equal(decimals)
    });

    it('tracks the total supply', async () => {
      const result = await token.totalSupply();
      result.toString().should.equal(totalSupply)
    });

    it('assigns total supply to deployer', async () => {
      const result = await token.balanceOf(deployer)
      result.toString().should.equal(totalSupply)
    });

  });

  describe('sending tokens', () => {

    it('transfers token balances', async () => {
      let result

      // Before transfer
      result = await token.balanceOf(deployer)
      console.log("Deployer before:", result.toString())

      result = await token.balanceOf(receiver)
      console.log("Receiver before:", result.toString())

      // Transfer (FIXED LINE)
      await token.transfer(receiver, '1000000000000000000000000', { from: deployer });

      // After transfer
      let deployerBalance = await token.balanceOf(deployer)
      let receiverBalance = await token.balanceOf(receiver)

      console.log("Deployer after:", deployerBalance.toString())
      console.log("Receiver after:", receiverBalance.toString())

      // ✅ Assertions (VERY IMPORTANT)
      deployerBalance.toString().should.equal('0')
      receiverBalance.toString().should.equal(totalSupply)
    });

  });

});