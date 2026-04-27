const tokens = (n) => {
  return web3.utils.toWei(n.toString(), "ether");
};

const EVM_REVERT = "VM Exception while processing transaction: revert";

module.exports = {
  tokens,
  EVM_REVERT,
};
