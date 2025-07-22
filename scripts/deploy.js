const { ethers , upgrades } = require("hardhat");

async function main() {

    const Escrow = await ethers.getContractFactory("Escrow");
    const escrow = await upgrades.deployProxy(Escrow , ["0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , 100 , 1 , 3 , 10] , {initializer: "initialize"});
    await escrow.waitForDeployment();
    console.log("escrow contrect address = " ,  escrow.target);

    const EscrowFactory = await ethers.getContractFactory("EscrowFactory");
    const escrowFactory = await upgrades.deployProxy(EscrowFactory , [escrow.target , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230" , "0xBFa14fbcF947fdD830067EEF7Ab18C00c4B6E230"] , {initializer: "initialize"});

    await escrowFactory.waitForDeployment();

    console.log(escrowFactory.target);

}

main();