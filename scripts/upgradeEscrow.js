const { ethers, upgrades } = require("hardhat");

require("dotenv").config();

async function main() {
    const proxyContrectAddress = process.env.ESCROW_ADDRESS;

    const Escrow = await ethers.getContractFactory("Escrow");
    const escrow = await upgrades.upgradeProxy(proxyContrectAddress , Escrow);

    await escrow.waitForDeployment();

    console.log(escrow.target)
}

main();