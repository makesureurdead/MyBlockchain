require("dotenv").config();
const path = require("path");

const local = {
  host: "127.0.0.1",
  port: 7545,
  network_id: "5777",
};

module.exports = {
  contracts_directory: path.join(__dirname, "src", "contracts"),
  contracts_build_directory: path.join(__dirname, "src", "abis"),

  networks: {
    development: { ...local },
    ganache: { ...local },
  },

  mocha: {
    // timeout: 100000
  },

  compilers: {
    solc: {
      version: "0.8.21",
      settings: {
        evmVersion: "paris",
        optimizer: {
          enabled: true,
          runs: 200,
        },
      },
    },
  },
};
