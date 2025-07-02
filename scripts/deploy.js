const { ethers , upgrades } = require("hardhat");

async function main() {

    const Escrow = await ethers.getContractFactory("Escrow");
    const escrow = await upgrades.deployProxy(Escrow , [ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress] , {initializer: "initialize"});
    // const escrow = await Escrow.deploy(ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress , ethers.ZeroAddress);

    const FactoryContrect = await ethers.getContractFactory("FactoryContrect");
    const factoryContrect = await FactoryContrect.deploy(escrow.target);

    await escrow.waitForDeployment();
    await factoryContrect.waitForDeployment();

    const address = await factoryContrect.createContrect();

    console.log(address);

    console.log("escrow contrect address = " ,  escrow.target);
}

main();