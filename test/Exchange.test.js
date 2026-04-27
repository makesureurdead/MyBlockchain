const { tokens, EVM_REVERT } = require('./helpers')

const Exchange = artifacts.require('./Exchange')
const Token = artifacts.require('./Token')

require('chai')
  .use(require('chai-as-promised'))
  .should()

contract('Exchange', ([deployer, feeAccount, user1, user2]) => {
  let token
  let exchange
  const feePercent = 10
  const etherAddress = '0x0000000000000000000000000000000000000000'

  beforeEach(async () => {
    token = await Token.new()
    exchange = await Exchange.new(feeAccount, feePercent)
    await token.transfer(user1, tokens(100), { from: deployer })
  })

  describe('deployment', () => {
    it('tracks the fee account', async () => {
      ;(await exchange.feeAccount()).should.equal(feeAccount)
    })

    it('tracks the fee percent', async () => {
      ;(await exchange.feePercent()).toString().should.equal(feePercent.toString())
    })
  })

  describe('fee account management', () => {
    it('owner can set fee account', async () => {
      const receipt = await exchange.setFeeAccount(user2, { from: deployer })
      const event = receipt.logs[0].args
      event.oldFeeAccount.should.equal(feeAccount)
      event.newFeeAccount.should.equal(user2)
      ;(await exchange.feeAccount()).should.equal(user2)
    })

    it('rejects non-owner', async () => {
      await exchange.setFeeAccount(user2, { from: user1 }).should.be.rejectedWith(EVM_REVERT)
    })
  })

  describe('ether balance management', () => {
    it('deposits ether', async () => {
      const amount = tokens(1)
      const receipt = await exchange.depositEther({ from: user1, value: amount })
      const event = receipt.logs[0].args
      event.token.should.equal(etherAddress)
      event.user.should.equal(user1)
      event.amount.toString().should.equal(amount.toString())
      ;(await exchange.tokens(etherAddress, user1)).toString().should.equal(amount.toString())
    })

    it('withdraws ether', async () => {
      const amount = tokens(1)
      await exchange.depositEther({ from: user1, value: amount })
      await exchange.withdrawEther(amount, { from: user1 })
      ;(await exchange.tokens(etherAddress, user1)).toString().should.equal('0')
    })
  })

  describe('token balance management', () => {
    it('deposits tokens', async () => {
      const amount = tokens(10)
      await token.approve(exchange.address, amount, { from: user1 })
      const receipt = await exchange.depositToken(token.address, amount, { from: user1 })
      const event = receipt.logs[0].args
      event.token.should.equal(token.address)
      event.user.should.equal(user1)
      event.amount.toString().should.equal(amount.toString())
      ;(await exchange.tokens(token.address, user1)).toString().should.equal(amount.toString())
    })

    it('withdraws tokens', async () => {
      const amount = tokens(10)
      await token.approve(exchange.address, amount, { from: user1 })
      await exchange.depositToken(token.address, amount, { from: user1 })
      await exchange.withdrawToken(token.address, amount, { from: user1 })
      ;(await exchange.tokens(token.address, user1)).toString().should.equal('0')
    })
  })

  describe('orders', () => {
    it('makes order', async () => {
      const amountGive = tokens(5)
      const amountGet = tokens(1)
      await token.approve(exchange.address, amountGive, { from: user1 })
      await exchange.depositToken(token.address, amountGive, { from: user1 })

      const receipt = await exchange.makeOrder(etherAddress, amountGet, token.address, amountGive, { from: user1 })
      const event = receipt.logs[0].args
      event.id.toString().should.equal('1')
      event.user.should.equal(user1)
      event.tokenGet.should.equal(etherAddress)
      event.amountGet.toString().should.equal(amountGet.toString())
      event.tokenGive.should.equal(token.address)
      event.amountGive.toString().should.equal(amountGive.toString())
    })

    it('cancels order', async () => {
      const amountGive = tokens(5)
      const amountGet = tokens(1)
      await token.approve(exchange.address, amountGive, { from: user1 })
      await exchange.depositToken(token.address, amountGive, { from: user1 })
      await exchange.makeOrder(etherAddress, amountGet, token.address, amountGive, { from: user1 })

      const receipt = await exchange.cancelOrder(1, { from: user1 })
      const event = receipt.logs[0].args
      event.id.toString().should.equal('1')
      ;(await exchange.orderCancelled(1)).should.equal(true)
    })

    it('fills order and charges fee', async () => {
      const amountGive = tokens(10) // maker gives 10 tokens
      const amountGet = tokens(1) // maker gets 1 ether
      const feeAmount = web3.utils.toBN(amountGet).mul(web3.utils.toBN(feePercent)).div(web3.utils.toBN('100'))

      // maker(user1) deposits tokens and creates order
      await token.approve(exchange.address, amountGive, { from: user1 })
      await exchange.depositToken(token.address, amountGive, { from: user1 })
      await exchange.makeOrder(etherAddress, amountGet, token.address, amountGive, { from: user1 })

      // filler(user2) deposits ether then fills
      await exchange.depositEther({ from: user2, value: tokens(2) })
      await exchange.fillOrder(1, { from: user2 })

      // maker balances
      ;(await exchange.tokens(etherAddress, user1)).toString().should.equal(amountGet.toString())
      ;(await exchange.tokens(token.address, user1)).toString().should.equal('0')

      // filler balances
      ;(await exchange.tokens(etherAddress, user2))
        .toString()
        .should.equal(web3.utils.toBN(tokens(2)).sub(web3.utils.toBN(amountGet)).sub(feeAmount).toString())
      ;(await exchange.tokens(token.address, user2)).toString().should.equal(amountGive.toString())

      // fee account received fee in tokenGet (ether)
      ;(await exchange.tokens(etherAddress, feeAccount)).toString().should.equal(feeAmount.toString())
    })
  })
})