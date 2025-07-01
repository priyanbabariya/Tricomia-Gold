const { ethers } = require("hardhat");

async function main() {

    const Escrow = await ethers.getContractFactory("Escrow");
    const escrow = await Escrow.deploy(ethers.ZeroAddress , ethers.ZeroAddress);

    await escrow.waitForDeployment();

    console.log("escrow contrect address = " ,  escrow.target);
}

main();